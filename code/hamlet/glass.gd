extends RefCounted
# [FICTIONAL] Visible shards from the facade artwork. There are no game
# objects, hits, obstruction or path updates associated with a glass chip.
const Film=preload("res://code/hamlet/chip.gdshader")
const TABLE="res://assets/structures/glass.bin"
const LIMIT=20
const MAX_CHIPS=88
const STEPS=20
const DISTANCE=83.
const HOLD=4.5
const FLAGS=(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
var material=ShaderMaterial.new()
var frames={}
var facets=[]
var tops={}
var active=[]
signal heard(point:Vector3,time:float,count:int,landed:bool,raised:bool)

func prepare():
	if not frames.is_empty(): return
	var file=FileAccess.open(TABLE,FileAccess.READ)
	var data=file.get_var()
	file.close()
	frames=data.frames
	facets=data.facets
	tops=data.tops
	material.shader=Film

# Match the integer address and divided lights in glass.gdshaderinc.
static func address(p:Vector3) -> int:
	var location=Vector2(p.x,p.z)+Vector2(.127,.53)
	return (floori(location.x)*17+floori(location.y)*37)&255

static func pane_seed(house:int,id:int,row:int,column:int) -> int:
	return (house+id*43+row*71+column*103)&255

static func sheet(seed_id:int) -> int:
	return (seed_id+(seed_id>>4)*11)&15

static func degree(seed_id:int, damage:float) -> float:
	var onset=.044+.41*float((seed_id*73+13)&255)/255.
	var span=.45+.25*float((seed_id*139+3)&255)/255.
	return smoothstep(onset,onset+span,damage)

static func cell(tag:Vector4i,row:int,column:int) -> Rect2:
	var split=tag.y/255.
	var tail=tag.w%16
	var h=1./tail if not tag.y else (split if row==0 else 1.-split)
	var y=row*h if not tag.y else (0. if row==0 else split)
	var cols=tag.z if row==0 or not tag.y else tail
	var w=1./cols
	var x=column*w
	if cols==4 and tag.w<16:
		w=.262 if column in [0,3] else .238
		x=.0 if column==0 else .262+.238*(column-1)
	return Rect2(x,y,w,h)

class Fragments:
	var verts=PackedVector3Array()
	var normals=PackedVector3Array()
	var uvs=PackedVector2Array()
	var offsets=PackedVector2Array()
	var corners=PackedColorArray()
	var pivot=PackedFloat32Array()
	var motion=PackedFloat32Array()
	var count=0
	# One representative polygon supplies both positions for this batch.
	var listener=null
	var nearest=INF
	var departure:Vector3
	var arrival:Vector3
	var contact_time=.0
	var raised=false
	var platform_count=0
	var local:Transform3D
	var top:PackedByteArray
	var levels:PackedByteArray

	func bind(source,data):
		local=source.global_transform.affine_inverse()
		top=data.pixels
		levels=data.levels

	func landing(origin:Vector3,v:Vector3,ground_time:float) -> float:
		if top.is_empty(): return ground_time
		var at=local*origin
		var speed=local.basis*v
		for level in levels:
			var gap=at.y-level*.01-.009
			var root=speed.y*speed.y+21.2*gap
			if root<.0: continue
			var t=(speed.y+sqrt(root))/10.6
			if t>=ground_time: break
			if t<=.0: continue
			var x=floori((at.x+t*speed.x)*12.5+128.)
			var z=floori((at.z+t*speed.z)*12.5+128.)
			if x>=0 and x<256 and z>=0 and z<256 and top[x+256*z]==level:
				platform_count+=1
				return t
		return ground_time

	static func retained(frame,q:Vector2) -> bool:
		var tri=frame.kept
		for i in range(0,tri.size(),3):
			var a=tri[i]-q
			var b=tri[i+1]-q
			var c=tri[i+2]-q
			var d=a.cross(b)
			var e=b.cross(c)
			var f=c.cross(a)
			if absf(d+e+f)<1.e-9: continue
			if minf(d,minf(e,f))>=-.000001 or maxf(d,maxf(e,f))<=.000001: return true
		return false

	func add(ground,pose:Transform3D,layout:Rect2,art,part:int,delay:float,clipped):
		var center=Vector2.ZERO
		for p in art.points: center+=p
		center/=art.points.size()
		var at=layout.position+center*layout.size
		if clipped and not retained(clipped,at): return
		var n=pose.basis.z.normalized()
		var origin=pose*Vector3(at.x,at.y,.0)+n*.008
		var u=pose.basis.x*layout.size.x
		var v=pose.basis.y*layout.size.y
		var r=float((part*173+13)&255)/255.
		var amount=float((part*47+87)&255)/255.
		var velocity=n*(1.17+2.11*r)+u.normalized()*(amount-.5)*1.948
		velocity.y+=.31+.89*float((part*121+13)&255)/255.
		var floor_y=origin.y-.2
		var flight=.62
		for j in 3:
			var end=origin+velocity*flight
			floor_y=ground.height(Vector2(end.x,end.z))+.009
			if floor_y>=origin.y: return
			flight=(velocity.y+sqrt(velocity.y*velocity.y+21.2*(origin.y-floor_y)))/10.6
		var flat_time=flight
		flight=landing(origin,velocity,flight)
		if flight>2.29: return
		var audible=origin.distance_squared_to(listener) if listener!=null else delay+flight
		if audible<nearest:
			nearest=audible
			departure=origin
			arrival=origin+velocity*flight-Vector3.UP*5.3*flight*flight
			contact_time=delay+flight
			raised=flight<flat_time
		var spin=(12.64+27.18*amount)*(1. if part%2 else -1.)
		var a=art.points
		var ids=art.indices
		for t in range(0,ids.size(),3):
			var bits=0
			for j in 3:
				var gap=absi(ids[t+(j+1)%3]-ids[t+(j+2)%3])
				if gap==1 or gap==a.size()-1: bits|=1<<j
			for j in 3:
				var delta=a[ids[t+j]]-center
				verts.append(origin+u*delta.x+v*delta.y)
				normals.append(n)
				uvs.append(Vector2(u.length()*delta.x,v.length()*delta.y))
				offsets.append(Vector2(delay,.46*r))
				corners.append(Color(float(j==0),float(j==1),float(j==2),bits/7.))
				pivot.append_array(PackedFloat32Array([origin.x,origin.y,origin.z,flight]))
				motion.append_array(PackedFloat32Array([velocity.x,velocity.y,velocity.z,spin]))
		count+=1

	func bake() -> ArrayMesh:
		var arrays=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=verts
		arrays[Mesh.ARRAY_NORMAL]=normals
		arrays[Mesh.ARRAY_TEX_UV]=uvs
		arrays[Mesh.ARRAY_TEX_UV2]=offsets
		arrays[Mesh.ARRAY_COLOR]=corners
		arrays[Mesh.ARRAY_CUSTOM0]=pivot
		arrays[Mesh.ARRAY_CUSTOM1]=motion
		var mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},FLAGS)
		return mesh

# Collect only facets whose own threshold was crossed. Quantise the
# preview ramp so a slow camera never creates one draw per tiny fragment.
func gather(source,ground,key:String,low:float,high:float,stage:float,eye=null,support=true,prior=PackedByteArray(),next=PackedByteArray()):
	var house=address(source.global_position)
	var result=Fragments.new()
	result.listener=eye
	if support and high<1. and stage>=1.:
		var data=tops[key][1 if high>=.65 else 0]
		if not data.has("pixels"):
			data.pixels=data.shelf.decompress(256*256,FileAccess.COMPRESSION_ZSTD)
		result.bind(source,data)
	var all=frames[key]
	var partial=low>=.65
	for index in all.size():
		var frame=all[(index+house)%all.size()]
		if stage+.002<frame.stage or (partial and frame.kept.is_empty()): continue
		var tag=frame.tag
		var first=low if prior.is_empty() else maxf(low,prior[tag.x-1]/255.)
		var last=high if next.is_empty() else next[tag.x-1]/255.
		if last<=first: continue
		var pose=source.global_transform*frame.pose
		if eye!=null and pose.basis.z.dot(eye-pose.origin)<-.7: continue
		for row in (2 if tag.y else tag.w%16):
			for col in (tag.z if tag.y==0 or row==0 else tag.w%16):
				var pick=pane_seed(house,tag.x,row,col)
				var before=degree(pick,first)
				var after=degree(pick,last)
				if after<=before: continue
				var card=facets[sheet(pick)]
				var region=cell(tag,row,col)
				var start=(pick*5+tag.x)%7
				# Four of the actual polygons per pane, spread over the
				# release curve. Cap the draw on a full building collapse.
				for j in range(start,card.size(),7):
					var art=card[j]
					if art.release<=before or art.release>after: continue
					var part=pick+131*j
					var delay=.008+float((part*83+117)&255)/255.*minf(.138,(high-low)*.45)
					result.add(ground,pose,region,art,part,delay,frame if partial else null)
					if result.count>=MAX_CHIPS: return result
	return result

func burst(parent,source,ground,clock:float,previous:float,damage:float,stage=1.,prior=PackedByteArray(),next=PackedByteArray()):
	var low=floori(previous*STEPS+.00001)
	var high=floori(damage*STEPS+.00001)
	if low>=high or not source.is_inside_tree() or not source.is_visible_in_tree(): return 0
	var key=source.mesh.resource_path.get_file().get_basename()
	var camera=source.get_viewport().get_camera_3d()
	var eye=null
	if camera:
		var delta=source.global_position-camera.global_position
		if delta.length_squared()>DISTANCE*DISTANCE or delta.dot(camera.global_basis.z)>14.: return 0
		eye=camera.global_position
	prepare()
	if not frames.has(key): return 0
	var batch=gather(source,ground,key,float(low)/STEPS,float(high)/STEPS,stage,eye,true,prior,next)
	return _launch(parent,batch,clock)

# [FICTIONAL] A road vehicle has independently authored curved panes.
# Use the same facet threshold and local UV group as auto_glass.gdshader.
# Chips start on the original surface, then fall into the edited terrain.
func break_vehicle(parent,source,ground,clock:float,dent:Vector4,pressure=null,freed=null,quiet=false):
	if not source.is_inside_tree() or not source.is_visible_in_tree(): return 0
	var camera=source.get_viewport().get_camera_3d()
	var batch=Fragments.new()
	if camera:
		var delta=source.global_position-camera.global_position
		if delta.length_squared()>DISTANCE*DISTANCE or delta.dot(camera.global_basis.z)>10.:
			if not pressure: return 0
			quiet=true
		batch.listener=camera.global_position
	prepare()
	var house=address(source.global_position)
	if pressure: house=address(Vector3(pressure.center.x,.0,pressure.center.y))
	for panel in source.mesh.get_meta(&"car_panes"):
		var loc=panel.pose*Vector3(.5,.5,.0)
		var offset=Vector2(loc.x-dent.x,(loc.z-dent.y)*.92)
		var close=1.-smoothstep(.171,2.65,offset.length())
		var id=house+int(37.*panel.tag)
		var seed_id=pane_seed(id,1,0,0)
		var stress=minf(1.,dent.w)*(.79+.49*close+.18*fposmod(id*.0961,1.))
		var before=-1.
		var pose=source.global_transform*panel.pose
		if pressure:
			var state=pressure.sample(Vector2(loc.x,loc.z))
			var loss=smoothstep(.0,.711,state.y)
			close=state.y
			stress=minf(1.46,loss*(.79+.49*close+.18*fposmod(id*.0961,1.))*1.49)
			before=freed.get(panel.tag,.0)
			pose.origin+=source.global_basis*Vector3(state.z,-loc.y*state.y,state.w)
		var after=degree(seed_id,stress)
		if pressure:
			if after<=before: continue
			freed[panel.tag]=after
			if quiet: continue
		var card=facets[sheet(seed_id)]
		for j in range(seed_id%4,card.size(),4):
			var art=card[j]
			if art.release<=before or art.release>after: continue
			var delay=.016+.037*art.release+.041*(1.-close)
			batch.add(ground,pose,Rect2(0.,0.,1.,1.),art,seed_id+131*j,delay,null)
			if batch.count>=MAX_CHIPS: break
		if batch.count>=MAX_CHIPS: break
	return _launch(parent,batch,clock)

# [FICTIONAL] Thin opal panes on the lantern and oval undersides on the
# taller lights. Shards start at the actual contact pose, independently
# of the small rebound that follows the mesh change.
func shatter_light(parent,source:MeshInstance3D,key:String,ground,clock:float,rest:Transform3D):
	var camera=source.get_viewport().get_camera_3d()
	var batch=Fragments.new()
	if camera:
		var distance=camera.global_position.distance_squared_to(rest.origin)
		if distance>DISTANCE*DISTANCE: return 0
		batch.listener=camera.global_position
	prepare()
	var poses:Array[Transform3D]=[]
	if key=="lantern":
		for j in 6:
			var angle=TAU*(j+.5)/6.
			var out=Vector3(sin(angle),-.161,cos(angle)).normalized()
			var x=Vector3(cos(angle),0.,-sin(angle))*.196
			var y=out.cross(x).normalized()*.447
			var middle=Vector3(sin(angle)*.203,3.736,cos(angle)*.203)
			poses.append(Transform3D(Basis(x,y,out),middle-(x+y)*.5))
	else:
		for j in (2 if key=="dual" else 1):
			var middle=Vector3(0.,6.507,-1.942 if j==0 else 1.942)
			var x=Vector3.RIGHT*.187
			var z=Vector3.BACK*.349
			poses.append(Transform3D(Basis(x,z,Vector3.DOWN),middle-(x+z)*.5))
	for j in poses.size():
		var pose=rest*poses[j]
		if pose.basis.z.y<-.44: continue
		var seed_id=pane_seed(address(pose.origin),j,0,0)
		var card=facets[sheet(seed_id)]
		var stride=7 if key=="lantern" else 4
		for i in range(seed_id%stride,card.size(),stride):
			var art=card[i]
			batch.add(ground,pose,Rect2(.0,.0,1.,1.),art,seed_id+117*i,.042*art.release,null)
			if batch.count>=MAX_CHIPS: break
		if batch.count>=MAX_CHIPS: break
	return _launch(parent,batch,clock)

func _launch(parent,batch,clock:float):
	if not batch.count: return 0
	update(clock)
	while active.size()>=LIMIT:
		var oldest=active.pop_front()
		oldest.node.hide()
		oldest.node.queue_free()
	var item=MeshInstance3D.new()
	item.name="WindowChips"
	# The vertex shader animates these temporary shards away from the pane.
	item.set_meta(&"shader_debris",true)
	item.top_level=true
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	item.mesh=batch.bake()
	item.extra_cull_margin=15.
	item.visibility_range_end=DISTANCE+11.
	item.material_override=material
	item.set_instance_shader_parameter(&"released",clock)
	parent.add_child(item)
	active.append({node=item,until=clock+HOLD,count=batch.count,landing=clock+batch.contact_time,
		where=batch.arrival,raised=batch.raised})
	heard.emit(batch.departure,clock,batch.count,false,false)
	return batch.count

func update(clock:float):
	for i in range(active.size()-1,-1,-1):
		var live=active[i]
		if not is_instance_valid(live.node):
			active.remove_at(i)
		elif clock>=live.until:
			live.node.queue_free()
			active.remove_at(i)
		elif clock>=live.landing:
			if live.node.is_visible_in_tree() and clock-live.landing<.22:
				heard.emit(live.where,clock,live.count,true,live.raised)
			live.landing=INF
