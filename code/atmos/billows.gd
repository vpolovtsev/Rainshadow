extends RefCounted
# [FICTIONAL] Dust and smoke on the presentation clock. The shapes, timing,
# drift and color are authored game effects. No state feeds back into play.
const Styles=preload("res://code/atmos/signatures.gd")
const Burn=preload("res://code/atmos/fire.gd")
const Film=preload("res://code/atmos/billows.gdshader")
const Proxies=preload("res://code/rays/falling.gd")
const PATH="res://assets/sky/billows.bin"
const SIZE=192
const STEPS=24
const LAYERS=STEPS*4
const STRIDE=SIZE*SIZE*4
const LIMIT=192
const SOOT=2
const FIRE=3
const WIND=Vector3(1.,0.,.32)
static var atlas:Texture2DArray

class Cloud:
	var bank:int
	var start:float
	var span:float
	var origin:Vector3
	var flow:Vector3
	var width:float
	var alpha:float
	var turn:float
	var shape:float
	var color:float
	var position:Vector3
	var size:Vector2
	var packet:Color
	var distance:float
	var key:int
	var released=false
	var pulse   # Only assigned to dislodged material.
	var trail=false
	var source

var volume=preload("res://code/atmos/plume.gd").new()
var drift=preload("res://code/atmos/drift.gd").new()
var ash=preload("res://code/atmos/ash.gd").new()
var sift=preload("res://code/atmos/sift.gd").new()
var plumes:Array[Cloud]=[]
var visible:Array[Cloud]=[]
var columns=[]
var shapes=Proxies.new()
var ground
var mesh:MultiMesh
var quality=1
var eye=Vector3.INF
var serial=0
var rng=RandomNumberGenerator.new()
var touch={}
var climate=0

static func load_atlas():
	if atlas!=null: return
	var raw=FileAccess.get_file_as_bytes(PATH).decompress(STRIDE*LAYERS,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=STRIDE*LAYERS:
		push_error("Missing cloud sequence. Run pipeline/atmos/roll.py")
		return
	var pages:Array[Image]=[]
	for k in LAYERS:
		var page=Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RGBA8,raw.slice(k*STRIDE,(k+1)*STRIDE))
		page.generate_mipmaps()
		pages.append(page)
	var film=Texture2DArray.new()
	var result=film.create_from_images(pages)
	if result!=OK:
		push_error("Could not load cloud sequence "+error_string(result))
		return
	atlas=film

func bind(parent,field,weather):
	if shapes.shapes.is_empty(): shapes.open()
	sift.bind(parent)
	ash.bind(parent)
	volume.bind(parent)
	ground=field
	climate=weather
	mesh=sheet(parent,"DriftingDust",2,LIMIT)

# Share the original flipbook and sorting convention. Keep separate
# vertex buffers so a convoy cannot displace smoke from a fire.
static func sheet(parent,label:String,priority:int,capacity:int) -> MultiMesh:
	load_atlas()
	var mat=ShaderMaterial.new()
	mat.shader=Film
	mat.set_shader_parameter(&"rolls",atlas)
	mat.render_priority=priority
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=QuadMesh.new()
	batch.instance_count=capacity
	batch.visible_instance_count=0
	batch.custom_aabb=AABB(Vector3(-760.,-65.,-760.),Vector3(1520.,210.,1520.))
	var layer=MultiMeshInstance3D.new()
	layer.multimesh=batch
	layer.material_override=mat
	layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.name=label
	parent.add_child(layer)
	return batch

func clear():
	sift.clear()
	ash.clear()
	drift.clear()
	volume.clear()
	plumes.clear()
	columns.clear()
	visible.clear()
	eye=Vector3.INF
	serial=0
	if mesh: mesh.visible_instance_count=0

func level(tier:int):
	quality=tier
	if quality==0: clear()

func _cloud(bank:int,at:Vector3,start:float,span:float,size:float,alpha:float,velocity:Vector3,source=null):
	if plumes.size()>=LIMIT: plumes.pop_front()
	var c=Cloud.new()
	c.bank=bank
	c.source=source
	c.start=start
	c.span=span
	c.origin=at
	c.flow=velocity
	c.width=size
	c.alpha=alpha
	c.key=serial
	serial+=1
	c.color=rng.randf_range(1.,1.999)*(-1. if rng.randf()<.5 else 1.)
	c.turn=rng.randf_range(-.19,.19) if bank==FIRE else rng.randf_range(-.46,.46)
	c.shape=rng.randf_range(1.04,1.29) if bank==FIRE else rng.randf_range(.86,1.06)
	plumes.append(c)

# [FICTIONAL] Keep at most a quarter of the atlas budget for track wakes.
# Even a column crossing a dry plain leaves headroom for impact and rubble.
func tracks(at:Vector3,roll:Vector3,start:float,lift:float):
	if lift<.115 or quality==0 or plumes.size()>=LIMIT-22: return
	var allowance=LIMIT/4
	for p in plumes:
		if p.trail:
			allowance-=1
			if allowance<1: return
	var push=roll*1.42+WIND*.64
	push.y*=.42+.49*lift
	_cloud(1,at,start,2.74+1.91*lift,3.77+2.92*lift,lift*.59,push)
	var roll_cloud=plumes.back()
	roll_cloud.trail=true
	roll_cloud.shape=rng.randf_range(.53,.82)
	roll_cloud.turn*=.43
	roll_cloud.color=rng.randf_range(3.57,3.93) if climate==3 else rng.randf_range(2.11,2.39)

# [FICTIONAL] Leave a few wind-blown curls after the near volumes have
# dispersed. They also carry the complete shape for distant formations.
func liftoff(at:Vector3,bearing:Vector3,tail:Vector3,start:float,region:int,close:bool,end:Vector3):
	if not quality: return
	var side=bearing.cross(Vector3.UP).normalized()
	var flat=side.cross(Vector3.UP)
	rng.seed=roundi(tail.x*655.43+tail.z*31.93+start*382.97)
	for i in (4 if close else 7):
		var k=i*.391
		var puff=tail+flat*(.31+k*2.22)+side*rng.randf_range(-1.6,1.6)
		var floor_y=ground.height(Vector2(puff.x,puff.z))
		puff.y=maxf(floor_y+.39,puff.y-k*.62)
		var out=flat*(2.72+k)+side*rng.randf_range(-3.3,3.3)
		out.y=rng.randf_range(1.21,3.913)
		_cloud(i%2,puff,start+k*.127+(.713 if close else .0),6.24,10.81,.228 if close else .91,out)
		plumes.back().color=rng.randf_range(4.05,4.92)*(-1. if i%2 else 1.)
	# [FICTIONAL] Schedule these at the passing head, never beyond a
	# close mark. Only the wind separates the wisps from the trail.
	var chord=Styles.course(at,bearing,end)
	var length=chord.length()
	var bend=Styles.arc(bearing,chord)
	var reach=minf(30. if close else 43.,length)
	var count=mini(5 if close else 12,ceili(reach/3.5))
	for i in count:
		var fraction=float(i)/count
		var along=lerpf(minf(1.05,.26*length),reach,fraction)
		var f=along/length
		var position=at+chord*f+bend*f*(1.-f)
		var v=bearing*(.43+fraction*.73)+side*rng.randf_range(-.76,.76)+Vector3.UP*1.27
		var delay=Styles.release(along)+(.263 if close else .0)
		_cloud(i%2,position,start+delay,5.74,6.751-fraction*2.55,
			(.146 if close else .84)*(1.-fraction*.51),v)
		plumes.back().color=rng.randf_range(4.06,4.95)
	if close: return
	for i in 5:
		var off=flat*3.+side*(i-2)*1.43
		var p=tail+off
		var cell=Vector2(p.x,p.z)
		p.y=ground.height(cell)+.23
		var amount=[.73,.61,.47,1.,.53][region]*(1.-.76*ground.road(cell))
		if climate==2: amount*=.21
		_cloud(i%2,p,start+.05,3.97,9.81,amount,off*1.71+Vector3.UP*.67)
		plumes.back().shape=.543
		plumes.back().color=rng.randf_range(3.42,3.93) if climate==3 else rng.randf_range(2.08,2.59)

func report(at:Vector3,bearing:Vector3,start:float,region:int,volume_shot=false,long_gun=false):
	if quality==0: return
	var side=bearing.cross(Vector3.UP).normalized()
	# The pale column leaves the muzzle first. Keep a much thinner strand
	# close to its origin as the front rolls, rises and drifts away.
	var near=quality>1 and (not eye.is_finite() or eye.distance_squared_to(at)<64.*64.)
	rng.seed=roundi(at.x*371.7+at.z*457.34+start*4727.)
	if long_gun and not volume_shot:
		for direction in [-side,side]:
			var jet=direction*5.57-bearing*.69+Vector3.UP*.82
			_cloud(0,at+direction*1.55,start,3.51,6.97,.78,jet)
			plumes.back().color=rng.randf_range(4.08,4.94)
	var rolls=3 if volume_shot else (5 if near else 3)
	for i in rolls:
		var across=rng.randf_range(-1.06,1.06)
		var edge=i!=0 and i!=rolls-1
		var leading=i==0
		var root=at+bearing*(1.47 if leading else (.71 if edge else .24))
		var flow=bearing*(4.13 if leading else rng.randf_range(.83,2.55))+side*across*(1.56 if edge else .46)
		flow.y+=rng.randf_range(.77,1.86)
		var width=7.76 if leading else (5.6 if edge else 2.42)
		var span=rng.randf_range(2.42,3.62) if leading or edge else 1.7
		_cloud(i%2,root,start+i*.018,span,width,.97 if leading else (.61 if edge else .48),flow)
		if volume_shot: plumes.back().alpha*=.112
		plumes.back().color=rng.randf_range(4.08,4.94)*(-1. if i%2 else 1.)
	# A low wave picks up different amounts of dust off the two shoulders.
	# Measure the actual surface at each origin, including previous craters.
	var dry=[.71,.54,.48,1.,.59][region]
	if volume_shot: dry*=.384
	if climate==2: dry*=.19
	for sign_value in [-1.,1.]:
		for i in (4 if near else 2):
			var shoulder=side*sign_value
			var p=at+shoulder*(.49+.56*i)+bearing*rng.randf_range(-2.48,1.98)
			var flat=Vector2(p.x,p.z)
			p.y=ground.height(flat)+.09
			var falloff=smoothstep(5.1,10.7,at.y-p.y) if long_gun else smoothstep(3.76,6.,at.y-p.y)
			var amount=dry*(1.-.71*ground.road(flat))*(1.-falloff)
			if amount<=.072: continue
			var lift=shoulder*rng.randf_range(3.17,6.23)+bearing*rng.randf_range(-1.89,1.17)
			lift.y=rng.randf_range(.37,1.08)
			_cloud(i%2,p,start+(.118 if long_gun else .014)+i*.032,rng.randf_range(2.94,4.23),
					rng.randf_range(5.95,8.43),amount*rng.randf_range(.71,.98),lift)
			var c=plumes.back()
			c.shape=rng.randf_range(.39,.57)
			c.turn*=.4
			c.color=rng.randf_range(3.46,3.95) if climate==3 else rng.randf_range(2.09,2.54)

# The second row of the same 50 Hz clip drawn by the falling panel carries
# the shift and a fade. The first fade key follows its first ground contact.
func _landing(film:Image,row:int):
	if not touch.has(row):
		var y=2*row+1
		var a=0
		var b=film.get_width()-1
		while b-a>1:
			var m=(a+b)>>1
			if film.get_pixel(m,y).a<.9995: b=m
			else: a=m
		var p=film.get_pixel(a,y)
		touch[row]=Vector3(p.r,float(a)*.02,p.b)
	return touch[row]

# Use the compact moving shadow boxes as representative pieces. Large faces
# get first choice of a cell. No sweep of the high-detail mesh at runtime.
func collapse(batch,film:Image):
	if quality==0 or batch.progress<.045: return
	var pose:Transform3D=batch.node.global_transform
	var distance=eye.distance_to(pose.origin) if eye.is_finite() else 0.
	if distance>280.: return
	if shapes.shapes.is_empty(): shapes.open()
	if not shapes.shapes.has(batch.key): return
	var t:PackedFloat32Array=shapes.shapes[batch.key]
	var physical=batch.has("cut")
	if physical: touch.clear()
	var rnd=roundi(pose.origin.x*71.+pose.origin.z*31.)+batch.variant*103
	rng.seed=batch.cut.seed if physical else rnd+batch.part*37+409
	var spacing=1.73 if quality==1 else 1.28
	var cap=15 if quality==1 else 23
	if distance>95.: cap=7
	if physical: cap=mini(cap,2+roundi(sqrt(batch.cut.travel.size())))
	var cells={}
	var first_key=serial
	var dry=.54 if climate==2 else 1.
	# [FICTIONAL] Reserve a separate tint range for fine wall dust.
	# A wetter or mostly timber building emits a shorter, thinner veil.
	var timber=batch.key in ["birch","pine","timber","lodge","station1"]
	var earth=batch.key in ["adobe","sand","plaza"]
	var metal=batch.key in ["tin","works","station2","station3"]
	var life=(.83 if timber or metal else 1.)*(.82 if climate==2 else 1.)
	if timber or metal: dry*=.716
	for i in range(0,t.size(),Proxies.STRIDE):
		if batch.progress+.002<t[i+7]: continue
		var front=t[i+17]>.5
		if (batch.part==1 and not front) or (batch.part==2 and front): continue
		var pivot=Vector3(t[i],t[i+1],t[i+2])
		if pivot.y<.33: continue
		var row=int(t[i+3])
		if physical:
			row=batch.graph.location.get(pivot,-1)
			if row<0 or batch.cut.delay[row]<.0 or film.get_pixel(0,row*2+1).a<.001: continue
		else: row=(row & ~31)+((row+batch.variant)&31)
		var hit:Vector3=_landing(film,row)
		var local=pivot+Vector3(hit.x,0.,hit.z)
		var cell=Vector2i(roundi(local.x/spacing),roundi(local.z/spacing))
		if cells.has(cell): continue
		cells[cell]=true
		var outward=Vector3(local.x,0.,local.z)
		if physical: outward-=Vector3(batch.cut.hit.x,.0,batch.cut.hit.z)
		if batch.part==1: outward.z-=1.2
		outward=(pose.basis*outward).normalized().rotated(Vector3.UP,rng.randf_range(-.45,.45))
		var center=pose*local
		center.y=ground.height(Vector2(center.x,center.z))+.29
		if physical:
			var offset=film.get_pixel(clampi(roundi(hit.y*50.)+1,0,film.get_width()-1),2*row+1)
			center.y=maxf(center.y,pose.origin.y+pivot.y+offset.g+.071)
		var strength=clampf(.53+pivot.y*.1,.61,1.29)
		if physical: strength*=clampf(sqrt(batch.cut.travel.size())*.061,.39,1.04)
		var lift=rng.randf_range(.59,1.83)*(.51+.642*strength)
		var at=batch.started+hit.y
		var flow=outward*rng.randf_range(.86,2.29)+Vector3.UP*lift
		var spread=rng.randf_range(6.48,9.36)*strength
		var duration=(rng.randf_range(3.71,5.53)+.39*strength)*life
		_cloud(rng.randi()&1,center,at,duration,spread,.947*dry,flow)
		if cells.size()%3==0 and pivot.y>2. and distance<110.:
			# A thin shedding layer follows the loose faces on the way down.
			var p=pose*pivot
			var drift=outward*.67+Vector3.DOWN*minf(4.48,pivot.y*.63)
			_cloud(1,p,batch.started+maxf(hit.y*.198,batch.cut.delay[row] if physical else .0),1.34+.414*hit.y,spread*.618,.61*dry,drift)
		if batch.part==2 and cells.size()%3==2 and distance<110.:
			# The second fall joins the two piles, displacing dust back over
			# the former opening and into the gaps between the loose panels.
			var p=center.lerp(pose.origin,.49)
			p.y=ground.height(Vector2(p.x,p.z))+.82
			var inward=pose.basis*Vector3(rng.randf_range(-.82,.82),.66,rng.randf_range(-5.61,-2.87))
			_cloud(0,p,at+.084,3.71*life,1.24*spread,.81*dry,inward)
		if cells.size()%3==1 and distance<110.:
			# A faster skirt rolls out below the slower curls.
			_cloud(0,center,at+.045,3.37*life,8.7*strength,.735*dry,outward*3.85+Vector3.UP*.46)
			plumes.back().shape=.54
		if cells.size()>=cap: break
	if not physical and batch.part!=2 and distance<110. and not cells.is_empty():
		# [FICTIONAL] Thin curtains at the front of the break. The first
		# loose lower courses disturb the floor before the upper slabs
		# reach the ground. The floor and outside skirts meet here.
		var span=batch.node.mesh.get_aabb().size
		var strips=clampi(roundi(span.x*.39),2,6)
		for j in strips:
			var lateral=(float(j)+rng.randf_range(.24,.76))/strips-.5
			var face=pose*Vector3(lateral*span.x,0.,-span.z*.43)
			face.y=ground.height(Vector2(face.x,face.z))+.45
			var draft=pose.basis*Vector3(lateral*1.61,rng.randf_range(.58,1.13),rng.randf_range(-1.88,-.84))
			var at=batch.started+rng.randf_range(.284,.681)+absf(lateral)*.169
			_cloud(j%2,face,at,3.32*life,rng.randf_range(6.17,8.87),.831*dry,draft)
			plumes.back().shape=.715
	if batch.part==2 and distance<110.:
		# A shallow veil grows between late arrivals and the solid pile.
		var spots=plumes.slice(plumes.size()-(serial-first_key))
		for i in range(0,spots.size(),4):
			var s=spots[i]
			if s.start<batch.started or s.span<1. or s.bank>1: continue
			var p=pose.origin.lerp(s.origin,.98)
			p.y=ground.height(Vector2(p.x,p.z))+.47
			var low=pose.basis*Vector3(rng.randf_range(-1.9,1.8),.41,rng.randf_range(-2.,1.41))
			_cloud(0,p,s.start+.127,4.43*life,s.width*1.16,.501*dry,low)
			plumes.back().shape=.74
	for i in range(plumes.size()-(serial-first_key),plumes.size()):
		var dust=plumes[i]
		var tone=absf(dust.color)-1.
		var tint=.33+.669*tone
		if earth: tint=.071+.36*tone
		elif timber: tint=.128+.572*tone
		dust.color=signf(dust.color)*(2.+tint)
	if distance<125. and batch.node.get_parent():
		var sheet=batch.node.get_parent().get_node_or_null("SnowCap")
		if sheet: _shed(sheet,batch,film,distance)
	if physical: touch.clear()

# [FICTIONAL] The advancing edge sheds a short, cool veil as it turns.
# Let the heavier fragments displace powder again at ground contact.
func _shed(sheet,batch,film:Image,distance:float):
	var points=sheet.mesh.get_meta(&"snow_sites",[])
	if points.is_empty(): return
	var wind=Vector3(.74,.0,.283)
	var pose=sheet.global_transform
	var state=rng.state
	rng.seed=125201+batch.variant*427+batch.part*53
	var limit=(5 if quality==1 else 8) if distance<70. else 3
	var emitted=0
	var bank
	var first=rng.randi_range(0,points.size()-1)
	var packed=sheet.material_override.get_shader_parameter(&"fall")
	for i in points.size():
		var site=points[(first+i)%points.size()]
		if (batch.part==1 and not site[3]) or (batch.part==2 and site[3]): continue
		if batch.progress+.002<site[4]: continue
		var row=int(site[2])
		if batch.has("cut"):
			row=batch.graph.location.get(site[1],-1)
			if row<0 or batch.cut.delay[row]<.0 or film.get_pixel(0,row*2+1).a<.001: continue
		else: row=(row & ~31)+((row+batch.variant)&31)
		var hit=_landing(film,row)
		var key=clampi(roundi(50.*hit.y*rng.randf_range(.13,.45)),0,film.get_width()-1)
		if batch.has("cut"): key=maxi(key,ceili(batch.cut.delay[row]*50.)+1)
		if distance<drift.REACH:
			if not bank: bank=drift.begin(pose,batch.started,batch.part*57+batch.variant*133)
			drift.shed(bank,pose,site,film,row,key,packed,18 if distance<63. else 8)
		var turn=film.get_pixel(key,row*2)
		var q=Quaternion(turn.r,turn.g,turn.b,turn.a).normalized()
		var delta=film.get_pixel(key,row*2+1)
		var at=pose*(site[1]+q*(site[0]-site[1])+Vector3(delta.r,delta.g,delta.b))
		var side=pose.basis*Vector3(site[0].x,.0,site[0].z).normalized()
		var flow=side*rng.randf_range(.68,1.98)+wind+Vector3.DOWN*rng.randf_range(1.16,2.83)
		_cloud(0,at,batch.started+key*.02,1.91,rng.randf_range(2.62,4.8),.83*packed,flow)
		plumes.back().color=rng.randf_range(3.07,3.89)
		if emitted%2==0:
			var landing=pose*(site[1]+Vector3(hit.x,.0,hit.z))
			landing.y=ground.height(Vector2(landing.x,landing.z))+.42
			if batch.has("cut"):
				var fall=film.get_pixel(clampi(roundi(hit.y*50.)+1,0,film.get_width()-1),2*row+1)
				landing.y=maxf(landing.y,pose.origin.y+site[1].y+fall.g+.083)
			_cloud(1,landing,batch.started+hit.y,2.8,5.57,.82*packed,side*1.74+wind+Vector3.UP*1.11)
			plumes.back().color=rng.randf_range(3.13,3.69)
			plumes.back().shape=.64
		emitted+=1
		if emitted>=limit: break
	rng.state=state

# [FICTIONAL] Local, intermittent tongues stay near the body. The older
# smoke moves with the same prevailing direction as the swaying vegetation.
func ignition(at:Vector3,start:float,life:float,preview=false):
	if quality==0: return
	if columns.size()>=volume.CAPACITY:
		var previous=columns.pop_front()
		previous.blend=.0
	var source=Burn.source(at,start,life,preview)
	columns.append(source)
	ash.release(source)

func smoulder(p:Vector3,t:float,amount:float):
	if quality==0: return
	rng.seed=812+roundi(t*813.+p.z*341.)
	var side=Vector3(rng.randf_range(-.22,.22),0.,rng.randf_range(-.21,.21))
	_cloud(SOOT,p+side,t,3.75,2.25+amount*1.92,.38+.46*amount,side*1.5+Vector3.UP*3.17)
	if amount>.48:
		_cloud(FIRE,p+side,t,.53,.88,.87,Vector3.UP*.42)

func _burn(s,now:float):
	var each=.181 if quality==1 else .132
	if now-s.next>1.: s.tick=floori((now-s.started)/each)
	s.next=s.started+each*s.tick
	while s.next<=now:
		var age=(s.next-s.started)/s.span
		var hot=1.-smoothstep(.08,.74,age)
		var weight=1.-smoothstep(.14,1.,age)
		rng.seed=s.seed+s.tick*10537
		var pulse=.88+.12*sin(s.tick*.51)
		var offset=Vector3(rng.randf_range(-.52,.52),rng.randf_range(-.15,.14),rng.randf_range(-.39,.39))
		var p=s.point+offset
		if hot>.055:
			var width=rng.randf_range(1.3,2.99)*hot*pulse
			_cloud(FIRE,p,s.next,rng.randf_range(.53,.85),width,.96*hot,Vector3.UP*.92,s)
			if s.tick%2==0:
				_cloud(FIRE,s.point-offset*.74,s.next+.046,.47,width*.67,.91*hot,Vector3.UP*.57,s)
		if weight>.035:
			var lift=rng.randf_range(3.41,5.7)
			var flow=offset*1.72+Vector3.UP*lift
			_cloud(SOOT,p+Vector3.UP*(.42+.37*hot),s.next,3.1 if s.preview else rng.randf_range(5.2,7.5),
					rng.randf_range(4.5,7.69)*pulse,.83*weight,flow,s)
		s.tick+=1
		s.next=s.started+each*s.tick

static func _place(c:Cloud,t:float):
	c.released=true
	var age=clampf(t/c.span,0.,1.)
	var fire=c.bank==FIRE
	var soot=c.bank==SOOT
	var exhaust=absf(c.color)>=4.
	var rise=1.-exp(-t*(.48 if soot else (3.59 if exhaust else 1.56)))
	var wall=not exhaust and absf(c.color)>=2.
	var breeze=1. if soot else (.21 if fire else (.644 if wall else .52))
	var wind=WIND*(breeze*t*(.44+.35*rise))
	c.position=c.origin+c.flow*rise+wind
	if wall:
		# A strong initial push slows to a wind-borne drift. Retain the
		# vertical lift while near-ground dust moves downwind.
		c.position+=Vector3.UP*maxf(c.flow.y,0.)*age*.48
	var spread=.38+.87*sqrt(age) if not fire else (.77+.53*age)
	if soot: spread=.26+.89*sqrt(age)
	c.size=Vector2(1.,c.shape)*c.width*spread
	var base=.22 if soot or wall else .34
	var gain=smoothstep(0.,.042 if fire or exhaust else .097,t)*(1.-smoothstep(base,1.,age))
	var degree=c.turn*(.34+age)
	var phase=float(c.bank*STEPS)+minf(22.999,age*23.)
	if c.pulse:
		var growth=c.pulse.expansion(c.start+t)
		c.position+=c.pulse.offset(c.start+t)
		c.size*=growth
		gain/=growth*growth
	c.packet=Color(phase,gain*c.alpha,degree,c.color)

# [FICTIONAL] Clouds are gathered from newest to oldest. For a large
# draw, sort packed keys on the native path instead of crossing the
# script boundary for each comparison. Preserve the older puff first
# when projections coincide. Fractions are much finer than a pixel.
static func depth_sort(items:Array):
	var n=items.size()
	if n<24 or n>=65536:
		if n>1: items.sort_custom(_order)
		return
	var indices=PackedInt64Array()
	indices.resize(n)
	for i in n:
		var c:Cloud=items[i]
		indices[i]=(roundi(-c.distance*1000000000.)<<16)|(65535-i)
	indices.sort()
	var source=items.duplicate()
	for i in n: items[i]=source[65535-(indices[i]&65535)]


static func _order(a:Cloud,b:Cloud):
	return a.distance>b.distance if a.distance!=b.distance else a.key<b.key

func draw(now:float,camera):
	sift.retire(now)
	eye=camera.global_position
	if quality==0: return
	ash.draw(ground,now,eye,climate)
	drift.draw(now,eye)
	volume.begin()
	for i in range(columns.size()-1,-1,-1):
		var s=columns[i]
		if s.has("anchor"): s.point=s.anchor.point
		if now>=s.started+s.span:
			s.blend=.0
			columns.remove_at(i)
			continue
		if now>=s.next: _burn(s,now)
		volume.paint(s,now,eye,quality,climate)
	volume.finish()
	if plumes.is_empty() and visible.is_empty(): return
	visible.clear()
	var axis=-camera.global_basis.z
	for i in range(plumes.size()-1,-1,-1):
		var c=plumes[i]
		var t=now-c.start
		if t>=c.span:
			plumes.remove_at(i)
		elif t>0.:
			_place(c,t)
			c.distance=axis.dot(c.position-eye)
			if c.distance>.12 and c.packet.g>.003: visible.append(c)
	depth_sort(visible)
	# Keep a single back-to-front transparent draw. Paused orbits can sort
	# without advancing time, scheduling new sources or aging the clouds.
	# [FICTIONAL] Only the fire and soot from the same wreck trade
	# opacity with its volume. Ground dust keeps a separate timeline.
	submit(mesh,visible)


static func submit(batch:MultiMesh,sorted:Array):
	var index=0
	for c in sorted:
		var packet=c.packet
		if c.source!=null:
			packet.g*=1.-c.source.blend
			if packet.g<.003: continue
		var basis=Basis.from_scale(Vector3(c.size.x,c.size.y,1.))
		batch.set_instance_transform(index,Transform3D(basis,c.position))
		batch.set_instance_custom_data(index,packet)
		index+=1
	if batch.visible_instance_count!=index: batch.visible_instance_count=index


# [FICTIONAL] The parent mesh supplies the original release delay and
# flight time. Do not start the faint puff with the main plume.
func loosen(at:Vector3,cue:Color,when:float,phase:float,surface:float,width:float,puff:bool):
	var start=when+.093*phase
	var ticket=sift.release(at,cue,start,phase,surface)
	var result={ticket=ticket}
	if not puff: return result
	var frost=surface<-.9
	var dry=[.64,.73,.168,.45][clampi(climate,0,3)]
	if surface<-.1 and not frost: dry*=1.18
	var axis=Vector3(-cue.r,0.,-cue.b).normalized()
	var along=axis*(.117+.224*phase)
	var flow=along+Vector3.UP*(.176+.17*phase)
	var size=clampf(width*4.27,.412,1.271)
	# Isolate the landing variation from long-lived smoke and weather.
	var old=rng.state
	rng.state=hash(Vector4(phase,at.x,at.z,63863.))
	_cloud(0,at+Vector3.UP*.036,start+cue.a,.61+.421*phase,size,
		dry*(.51+.274*phase),flow)
	rng.state=old
	var cloud=plumes.back()
	cloud.shape=.514+.229*phase
	cloud.color=1.996 if frost else (1.63+.21*phase if surface>.6 else 1.+.24*phase)
	result.cloud=weakref(cloud)
	return result

# A fresh deformation can move the resting point before contact. Keep
# already airborne clouds at their original positions.
func refit(contact,at:Vector3):
	if not sift.follow(contact.ticket,at) or not contact.has("cloud"): return
	var cloud=contact.cloud.get_ref()
	if cloud and not cloud.released: cloud.origin=at+Vector3.UP*.036

# [FICTIONAL] Short discontinuous curls on the exposed lip. Sample each
# origin against the caller's field, including an isolated F4 terrain patch.
func loft(field,point:Vector2,radius:float,start:float):
	if quality==0 or radius<1.4: return
	if eye.is_finite() and point.distance_squared_to(Vector2(eye.x,eye.z))>165.*165.: return
	rng.seed=873101+roundi(point.x*159.2+point.y*320.2+radius*121.)
	var n=6 if quality==1 else 10
	var dry=.64 if climate==2 else 1.
	for j in n:
		var out=Vector2.from_angle(rng.randf_range(-PI,PI))
		var p=point+out*radius*rng.randf_range(.54,1.05)
		var center=Vector3(p.x,field.height(p)+.16,p.y)
		var flow=Vector3(out.x,rng.randf_range(.14,.97),out.y)*rng.randf_range(.33,.91)*radius
		_cloud(0,center,start+rng.randf_range(.081,.24),rng.randf_range(1.33,2.71),
				radius*rng.randf_range(.89,1.57),.71*dry,flow)
		plumes.back().color=rng.randf_range(2.129,2.56) if climate!=3 else 3.745

# [FICTIONAL] A low local scuff starts at the point that supports the
# first landing. Quiet reveals never replay the trip or raise this dust.
func panel_contact(field,at:Vector2,slide:Vector2,radius:float,soft:bool,start:float):
	if quality==0 or radius<.28: return
	var distance=eye.distance_squared_to(Vector3(at.x,field.height(at),at.y)) if eye.is_finite() else .0
	if distance>84.*84.: return
	var dry=[.83,1.,.18,.57][clampi(climate,0,3)]
	var opacity=(.23 if soft else .41)*dry
	var size=clampf(radius,.25,1.12)
	var count=2 if quality>1 and radius>.57 and distance<41.*41. else 1
	rng.seed=roundi(at.x*23.47+at.y*739.+radius*44917.)
	for j in count:
		var p=at+slide*float(j)*.73
		var force=slide*(1.24 if soft else 2.16)+slide.orthogonal()*rng.randf_range(-.38,.38)
		var flow=Vector3(force.x,rng.randf_range(.09,.29),force.y)
		var origin=Vector3(p.x,field.height(p)+.027,p.y)
		_cloud(0,origin,start+j*.045,rng.randf_range(.45,.76),size*(1.66-j*.37),opacity,flow)
		if climate==3: plumes.back().color=1.997

# [FICTIONAL] A second, lower front starts only when the crown touches
# down. It follows the outer branches across the slope. No ignition.
func touchdown(field,at:Vector2,stature:float,start:float,path:Vector3,phase:float):
	if quality==0 or stature<1. or (eye.is_finite() and at.distance_squared_to(Vector2(eye.x,eye.z))>159.*159.): return
	var along=Vector2(path.x,path.z).normalized()
	var width=clampf(stature*.142,.5,2.56)
	var opacity=[.51,.57,.19,.31][clampi(climate,0,3)]
	rng.seed=roundi(phase*77631.+at.x*271.+at.y*613.)
	var count=4 if quality==1 else 7
	for j in count:
		var side=-1. if j%2 else 1.
		var position=at+along*(float(j)/count-.46)*width*2.2
		position+=along.orthogonal()*side*rng.randf_range(.23,.86)*width
		var v=along.orthogonal()*side*rng.randf_range(.11,.53)+along*.16
		var flow=Vector3(v.x,rng.randf_range(.23,.51),v.y)*width
		var center=Vector3(position.x,field.height(position)+.055,position.y)
		_cloud(0,center,start+.024*j,rng.randf_range(1.17,2.35),
			width*rng.randf_range(1.12,1.92),opacity,flow)
		if climate==3: plumes.back().color=1.997

# [FICTIONAL] Release fine powder from the break, then separate short
# puffs where the larger pieces make contact. The wall supplies both
# the original frame and the landing points on this presentation clock.
func flake(pose:Transform3D,kind:int,start:float,hits:PackedVector4Array):
	if quality==0: return
	var at=pose.origin
	var distance=eye.distance_squared_to(at) if eye.is_finite() else .0
	if distance>84.*84.: return
	var r=pose.basis.y.length()
	var dry=[.672,.774,.321,.519][clampi(climate,0,3)]
	var opacity=dry*[.856,1.04,.938,.246,.472][kind]
	var side=pose.basis.x.normalized()
	var out=pose.basis.z.normalized()
	rng.seed=roundi(at.x*622.3+at.z*131.8+at.y*317.6)+kind*347
	var count=3 if quality==1 else 5
	if distance>39.*39.: count=2
	for i in count:
		var offset=(float(i)/(count-1)-.5)*.768
		var center=at+r*(out*rng.randf_range(.12,.294)+side*offset+Vector3.UP*rng.randf_range(-.246,.172))
		var drift=side*offset*.487+out*rng.randf_range(.324,.571)+Vector3.UP*rng.randf_range(-.246,.314)
		_cloud(i%2,center,start+.015*i,rng.randf_range(.631,1.249),r*rng.randf_range(1.03,1.412),opacity,drift)
		plumes.back().shape=rng.randf_range(.731,1.127)
		plumes.back().color=(1.737+.245*rng.randf())*(-1. if i%2 else 1.)
	if distance>39.*39.: return
	for hit in hits:
		if hit.w<=.0: continue
		var contact=Vector3(hit.x,hit.y+.049,hit.z)
		_cloud(0,contact,start+hit.w,.933,r*.839,opacity*.702,out*.145+Vector3.UP*.147)
		plumes.back().shape=.623
