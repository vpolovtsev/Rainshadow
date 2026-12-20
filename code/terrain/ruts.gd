extends RefCounted
# [FICTIONAL] Local compaction on soft ground. Each press records a floor,
# raised shoulder, tread detail and scuff. The sparse page table is indexed
# by world position so marks survive changes of camera, patch and direction.
const Sole=preload("res://code/terrain/sole.gd")
const CELL=6
const RATE=24
const PAD=4
const TILE=CELL*RATE
const SIZE=TILE+2*PAD
const LIMIT=192
const MID=Vector2i(128,128)
const ZERO=Color(0.,0.,0.,0.)
const OFFSET=Vector2(.5,.5)
const PUSH=.062
const LIFT=.024

static var _grain:ImageTexture
static func grain() -> ImageTexture:
	if not _grain:
		var pixels=FileAccess.get_file_as_bytes("res://assets/terrain/rut_grain.bin")
		assert(pixels.size()==1024*1024*4)
		var image=Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,pixels)
		image.generate_mipmaps()
		_grain=ImageTexture.create_from_image(image)
	return _grain

var pages={}
var address=Image.create(256,256,false,Image.FORMAT_R8)
var surface:ShaderMaterial
var companions=[]
var table:ImageTexture
var bank:Texture2DArray
var dirty={}
var changed=false
var used=0
var last=0
var updates=0
var focus=Vector2.ZERO
var _batch=[]
var _queue={}
var _job=-1
var revision=0
var neighborhoods={}

# Stationary running gear can reuse its last fit until a page within
# reach changes. The smallest page is wider than the longest overhang.
func _touch(key:Vector2i):
	for z in range(key.y-1,key.y+2):
		for x in range(key.x-1,key.x+2):
			neighborhoods[Vector2i(x,z)]=revision

func surface_version(p:Vector2) -> int:
	return neighborhoods.get(Vector2i((p/CELL).floor()),0)

func bind(target:ShaderMaterial):
	surface=target
	if bank:
		activate()
		return
	table=ImageTexture.create_from_image(address)
	bank=Texture2DArray.new()
	var blank=Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	var src:Array[Image]=[]
	src.resize(LIMIT)
	src.fill(blank)
	bank.create_from_images(src)
	activate()

func attach(material:ShaderMaterial):
	if not companions.has(material): companions.append(material)
	_link(material)

func activate():
	_link(surface)
	for material in companions: _link(material)

func _link(surface:ShaderMaterial):
	surface.set_shader_parameter(&"rut_active",not pages.is_empty())
	surface.set_shader_parameter(&"rut_index",table)
	surface.set_shader_parameter(&"rut_pages",bank)

func clear():
	_queue.clear()
	_collect(true)
	if pages.is_empty(): return
	address.fill(Color.BLACK)
	pages.clear()
	neighborhoods.clear()
	dirty.clear()
	used=0
	last=0
	changed=true
	publish()

func _lease(key:Vector2i):
	last+=1
	if pages.has(key):
		var old=pages[key]
		old.visit=last
		return old
	var item
	if used<LIMIT:
		item={slot=used}
		used+=1
	else:
		# Prefer old pages outside the detailed view. A convoy passing
		# in the distance must not silently flatten the foreground.
		var age=1<<60
		var choice:Vector2i
		for other:Vector2i in pages:
			var rank:int=pages[other].visit
			if focus.distance_squared_to((Vector2(other)+OFFSET)*CELL)<48.*48.: rank+=1000000000
			if rank<age:
				age=rank
				choice=other
		item=pages[choice]
		revision+=1
		_touch(choice)
		pages.erase(choice)
		address.set_pixelv(choice+MID,Color.BLACK)
	item.visit=last
	item.cell=key
	pages[key]=item
	address.set_pixelv(key+MID,Color((item.slot+1.)/255.,0.,0.))
	changed=true
	return item

func _upload():
	updates=dirty.size()
	if updates:
		revision+=1
		for page in dirty.values(): _touch(page.cell)
	if bank:
		for page in dirty.values(): bank.update_layer(page.image,page.slot)
		if changed:
			table.update(address)
			var active=not pages.is_empty()
			if surface.get_shader_parameter(&"rut_active")!=active:
				surface.set_shader_parameter(&"rut_active",active)
				for material in companions:
					material.set_shader_parameter(&"rut_active",active)
	changed=false
	dirty.clear()

# [FICTIONAL] A single observed landing shares the vehicle page queue.
func impress(foot:Sole):
	var reach=foot.scale*.5*(foot.across.abs()*Sole.WIDTH+foot.along.abs()*Sole.LENGTH)
	foot.first=Vector2i(((foot.center-reach)*RATE).floor())
	foot.limit=Vector2i(((foot.center+reach)*RATE).ceil())
	var lo=Vector2i(((Vector2(foot.first)-Vector2.ONE*PAD)/TILE).floor())
	var hi=Vector2i(((Vector2(foot.limit)+Vector2.ONE*PAD)/TILE).floor())
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key=Vector2i(x,z)
			if absi(x)>=128 or absi(z)>=128: continue
			if not _queue.has(key): _queue[key]=[]
			_queue[key].append(foot)

# Stamp a swept contact in centimetre-scale samples, including a small
# gutter in each touched neighbor. Evaluate from integer world texel centers
# to keep both copies of a seam equal, even in the negative quadrants.
func lay(a:Vector2,b:Vector2,width:float,phase:float,strength:float,tracked:bool):
	var delta=b-a
	var length=delta.length()
	if length<.022 or length>5. or strength<=.006 or width<=.05: return
	var direction=delta/length
	var half=width*.5
	var radius=half*1.69
	var bound=Vector2.ONE*radius
	var lo=Vector2i(((a.min(b)-bound)*RATE).floor())
	var hi=Vector2i(((a.max(b)+bound)*RATE).ceil())
	var first=Vector2i(((Vector2(lo)-Vector2.ONE*PAD)/TILE).floor())
	var end=Vector2i(((Vector2(hi)+Vector2.ONE*PAD)/TILE).floor())
	var run=TAU/(.177 if tracked else .183)
	var gain=clampf(strength,0.,1.)
	for z in range(first.y,end.y+1):
		for x in range(first.x,end.x+1):
			var key=Vector2i(x,z)
			if absi(x)>=128 or absi(z)>=128: continue
			var offset=key*TILE-Vector2i.ONE*PAD
			var low=lo.max(offset)
			var high=hi.min(offset+Vector2i.ONE*SIZE)
			if not _queue.has(key): _queue[key]=[]
			_queue[key].append([a,direction,half,radius*radius,length,phase,gain,run,tracked,low,high])

# [FICTIONAL] Each worker draws a single tile on a private image. No live
# page or rendering object crosses into a worker. Consecutive paths on the
# same tile are always drawn in the order in which they were observed.
static func _draw(sheet:Image,offset:Vector2i,line:Array):
	var a:Vector2=line[0]
	var direction:Vector2=line[1]
	var half:float=line[2]
	var radius2:float=line[3]
	var length:float=line[4]
	var phase:float=line[5]
	var gain:float=line[6]
	var run:float=line[7]
	var tracked:bool=line[8]
	var low:Vector2i=line[9]
	var high:Vector2i=line[10]
	for j in range(low.y,high.y):
		var dy=(j+.5)/RATE-a.y
		for i in range(low.x,high.x):
			var dx=(i+.5)/RATE-a.x
			var t=dx*direction.x+dy*direction.y
			var d=dx*direction.y-dy*direction.x
			var tail=maxf(0.,maxf(-t,t-length))
			var r2=d*d+tail*tail
			if r2>=radius2: continue
			# Spoil accumulates along the sides, never as a bump across
			# the end of every strip. Carry the profile through the join.
			var end_weight=1.-smoothstep(.004,half*.44,tail)
			if end_weight<=0.: continue
			var q=absf(d)/half
			var center=1.-smoothstep(.68,1.13,q)
			var ridge=smoothstep(.87,1.17,q)*(1.-smoothstep(1.17,1.68,q))
			# Along-path distance keeps the rib spacing independent of
			# speed and avoids restarting the tread on each sample.
			var k=(phase+t)*run
			var slant=absf(d)/half*(.68 if tracked else 2.53)
			var contact=.5+.5*cos(k+slant)
			if not tracked: contact*=.65+.35*cos(d*100.)
			var floor_load=center*gain*end_weight
			var sink=floor_load*(.717+.283*contact)
			var bank_load=ridge*gain*end_weight*(.75+.25*contact)
			var u=i-offset.x
			var v=j-offset.y
			var old=sheet.get_pixel(u,v)
			# A later shoulder cannot fill a crossing rut. Repeated
			# passes deepen up to a fixed floor without ratcheting.
			var compression=maxf(sink,old.r)
			var hummock=maxf(old.g,bank_load)*(1.-smoothstep(.028,.32,compression))
			sheet.set_pixel(u,v,Color(compression,hummock,maxf(old.b,contact*floor_load),maxf(old.a,floor_load)))


static func _paint(index:int,batch:Array):
	var item=batch[index]
	for line in item.lines:
		if line is Sole: line.press(item.image,item.offset,RATE,SIZE)
		else: _draw(item.image,item.offset,line)

func _start():
	for key in _queue:
		var copy=Image.new()
		if pages.has(key):
			copy.copy_from(pages[key].image)
		else:
			copy=Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
		_batch.append({cell=key,offset=key*TILE-Vector2i.ONE*PAD,image=copy,lines=_queue[key]})
	_queue.clear()
	_job=WorkerThreadPool.add_group_task(_paint.bind(_batch),_batch.size(),mini(8,_batch.size()),false,"Field surface")

func _collect(wait:bool) -> bool:
	if _job<0: return true
	if not wait and not WorkerThreadPool.is_group_task_completed(_job): return false
	WorkerThreadPool.wait_for_group_task_completion(_job)
	_job=-1
	for item in _batch:
		var page=_lease(item.cell)
		page.image=item.image
		dirty[page.slot]=page
	_batch=[]
	return true

func pump():
	if not _collect(false): return
	_upload()
	if not _queue.is_empty(): _start()

# Used on a subsequent terrain edit or in the controlled field studies.
func publish():
	_collect(true)
	if not _queue.is_empty():
		_start()
		_collect(true)
	_upload()

# Freshly overturned ground erases the old tread. Clear scanlines of a
# disk on existing pages only, including overlapping filter margins.
func erase(p:Vector2,radius:float):
	if radius<=0.: return
	publish()
	if pages.is_empty(): return
	var mid=p*RATE-OFFSET
	var r=radius*RATE
	var pad=Vector2.ONE*(r+PAD+1.)
	var lo=Vector2i(((mid-pad)/TILE).floor())
	var hi=Vector2i(((mid+pad)/TILE).floor())
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key=Vector2i(x,z)
			if not pages.has(key): continue
			var page=pages[key]
			var rel=mid-Vector2(key*TILE)+Vector2.ONE*PAD
			for row in range(maxi(0,ceili(rel.y-r)),mini(SIZE,1+floori(rel.y+r))):
				var w=sqrt(maxf(0.,r*r-(row-rel.y)*(row-rel.y)))
				var left=maxi(0,ceili(rel.x-w))
				var right=mini(SIZE,1+floori(rel.x+w))
				if right>left:
					page.image.fill_rect(Rect2i(left,row,right-left,1),ZERO)
					dirty[page.slot]=page

	_upload()

func sample(p:Vector2) -> Color:
	var key=Vector2i((p/CELL).floor())
	if not pages.has(key): return ZERO
	var sheet:Image=pages[key].image
	var q=(p-Vector2(key*CELL))*RATE+Vector2.ONE*(PAD-.5)
	var x=floori(q.x)
	var z=floori(q.y)
	var a=sheet.get_pixel(x,z).lerp(sheet.get_pixel(x+1,z),q.x-x)
	var b=sheet.get_pixel(x,z+1).lerp(sheet.get_pixel(x+1,z+1),q.x-x)
	return a.lerp(b,q.y-z)

func offset(p:Vector2) -> float:
	var v=sample(p)
	return LIFT*v.g-PUSH*v.r

# [FICTIONAL] Use the finished model for axle positions, including the
# different donors behind the specialist bodies. An interrupted observation
# starts a new strip. No interpolated path joins two distant sightings.
static func trace(field,pose,state,climate:int,active:bool,stride:float=1.) -> Array:
	var l=pose.rear_contact(-1)
	var r=pose.rear_contact(1)
	var axle=(l+r)*.5
	var side=(r-l)*.5
	var point=Vector2(axle.x,axle.z)
	var width=Vector2(side.x,side.z)
	var tracked=pose.belts!=null
	var result=[]
	if state.has("p"):
		var length=point.distance_to(state.p)
		if length<(.72 if tracked else .59)*stride and width.distance_to(state.side)<.38*stride: return result
		if length<=3.4:
			for sign_value in [-1,1]:
				var a=state.p+state.side*sign_value
				var b=point+width*sign_value
				var path=b-a
				var span=path.length()
				if span<.08*stride: continue
				var center=a.lerp(b,.5)
				var road=field.road(center)
				var soil=field.soft_ground(center) if active else 1.-road
				var phase:float=state.get(sign_value,0.)
				if active:
					var frost=climate==3 or field._region==4
					var softness=(.89 if frost else (.78 if climate==2 else (.66 if field._region==3 else .49)))
					var exposed=soil
					if frost: exposed=.34+.66*exposed
					# Reveal the permanent impression just as the rolling patch
					# clears the soil. Never push a shoulder through a moving hub.
					var edge=sign_value*2
					var tail=b-path/span*(pose.imprint_width*.22+.063)
					# With close, frequent samples, several successive steps
					# can be shorter than the axle clearance. Retain the first
					# point until it has cleared the wheel.
					if not state.has(edge): state[edge]=a
					var begin=state[edge]
					var distance=tail.distance_to(begin)
					if distance>.025 and (tail-begin).dot(path)>0.:
						field.ruts.lay(begin,tail,pose.imprint_width,phase-a.distance_to(begin),
							softness*(1. if tracked else .812)*exposed,tracked)
						state[edge]=tail
				else: state.erase(sign_value*2)
				state[sign_value]=fposmod(phase+span,177. if tracked else 183.)
				result.append([a,b,sign_value,road,soil])
		else:
			for stale in [-2,2,-3,3,-4,4,-5,5]: state.erase(stale)
	state.p=point
	state.side=width
	return result

# New foundations clear an oriented rectangle. Intersect each texel row
# with both local axes. A thin diagonal plot does not erase its entire AABB.
func clear_plot(p:Vector2,span:Vector2,yaw:float):
	publish()
	if pages.is_empty(): return
	var ext=span*.5
	var bound=ext*absf(cos(yaw))+Vector2(ext.y,ext.x)*absf(sin(yaw))
	var lo=Vector2i(((p-bound-Vector2.ONE*.22)/CELL).floor())
	var hi=Vector2i(((p+bound+Vector2.ONE*.22)/CELL).floor())
	var axis=Vector2.from_angle(-yaw)
	var side=axis.orthogonal()
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key=Vector2i(x,z)
			if not pages.has(key): continue
			var page=pages[key]
			var mid=p*RATE-OFFSET-Vector2(key*TILE)+Vector2.ONE*PAD
			for row in SIZE:
				var rise=(row-mid.y)/RATE
				var left=-bound.x
				var right=bound.x
				for dir in [axis,side]:
					var h=ext.x if dir==axis else ext.y
					if absf(dir.x)<.00001:
						if absf(rise*dir.y)>h: right=left-1.
					else:
						var a=(-h-rise*dir.y)/dir.x
						var b=(h-rise*dir.y)/dir.x
						left=maxf(left,minf(a,b))
						right=minf(right,maxf(a,b))
				var u=maxi(0,ceili(mid.x+left*RATE))
				var v=mini(SIZE,floori(mid.x+right*RATE)+1)
				if v>u:
					page.image.fill_rect(Rect2i(u,row,v-u,1),ZERO)
					dirty[page.slot]=page
	_upload()
