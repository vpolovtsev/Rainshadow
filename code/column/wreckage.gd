extends Node3D
# [FICTIONAL] Loose trim and stowage come from the original hull. All paths
# and resting angles are for presentation. They never affect match results.
signal jammed(at:Vector3,weight:float)
signal clatter(at:Vector2,slide:Vector2,count:int)
signal shifted(at:Vector3,mode:int)
signal dropped(at:Vector2,slide:Vector2,size:float,soft:bool,offset:float)
signal landed(at:Vector2,slide:Vector2,size:float,soft:bool,offset:float)
var attached:Array=[]
var paint={}
var last_veil=INF
const OMIT=preload("res://code/column/stripped.gdshader")
const AXES=[Vector3.RIGHT,Vector3.UP,Vector3.BACK]
var pieces=[]
var retained={}
var elapsed=0.
var duration=0.
var finished=false
var home:Vector2
var right:Vector2
var back:Vector2
var width:float
var length_rear:float
var length_front:float
var seed_id:int
static var empty:ShaderMaterial
static var scorched:ShaderMaterial

class Loose:
	var node:MeshInstance3D
	var start:Transform3D
	var pivot:Vector3
	var end:Vector2
	var first_hit:Vector2
	var rest:Basis
	var contact_points:PackedVector3Array
	var stop:Transform3D
	var touch:Transform3D
	var radius:float
	var delay:float
	var flight:float
	var tumble:Vector3
	var throw_angle:float
	var rise:float
	var bounce:float
	var hop:float
	var soft:bool
	var flattened=Vector3.ONE
	var phase=-1.
	var drag=1.
	var glide=.0
	var rock=.0
	var torn=false
	var toe:Vector2

func _part(target,source,unit,pivot:Vector3,loose:bool):
	var node=MeshInstance3D.new()
	node.mesh=source
	var slots=source.get_meta(&"slots",[])
	if slots.is_empty(): node.material_override=scorched
	var soft=false
	for i in slots.size():
		var mat=unit.body.get_active_material(slots[i])
		node.set_surface_override_material(i,mat)
		soft=soft or mat.get_shader_parameter(&"textile")==true
	target.add_child(node)
	node.set_instance_shader_parameter(&"loss",1.)
	for key in paint:
		if slots.is_empty() and key in [&"patina",&"arches",&"pickup"]: continue
		node.set_instance_shader_parameter(key,paint[key])
	if loose:
		node.set_instance_shader_parameter(&"loose",Vector4(pivot.x,pivot.y,pivot.z,1.))
		node.visibility_range_end=155.
		node.set_meta(&"fabric",soft)
	return node

func _destination(item:Loose,rng:RandomNumberGenerator):
	# [FICTIONAL] Keep genuine large panels low. A packed bag travels a
	# short distance and turns over once at most. Torn cloth loses speed
	# as it unfolds. The reserved footprints still include clearance.
	var p=Vector2(item.pivot.x,item.pivot.z)
	var side=signf(p.x) if absf(p.x)>.25 else (1. if rng.randf()>.5 else -1.)
	var rear=p.y>length_rear-.49
	var front=p.y< -length_front+.49
	var wide=smoothstep(.27,.97,item.radius)
	var score=-INF
	var tread=get_parent().tyres
	var chain=get_parent().broken
	for i in (36 if tread or chain else 18):
		var run=item.radius+rng.randf_range(.18,lerpf(1.97,1.12,wide))
		var cross=rng.randf_range(-1.82,1.82)
		# On a crowded shoulder the panel can slide beyond the other
		# debris or pass the nearer end of the chassis.
		if i>=18:
			run+=rng.randf_range(1.24,2.33)
			cross*=1.54
		var next:Vector2
		if (front or rear) and i%3!=1 and not item.torn:
			next=Vector2(p.x+cross,length_rear+run if rear else -length_front-run)
		else:
			next=Vector2((width+run)*side,p.y+cross)
		var clearance=1.2
		if tread:
			if next.length()>7.84: continue
			clearance=minf(clearance,tread.clearance(next,item.radius))
			# The outermost run must clear the parked band even if
			# the remaining panels leave no gap in the first row.
			if clearance<.0: continue
		if chain:
			clearance=minf(clearance,chain.clearance(next,item.radius))
			if clearance<.0 and i<18: continue
		for neighbor in pieces:
			clearance=minf(clearance,next.distance_to(neighbor.end)-item.radius-neighbor.radius)
		var value=clearance-.097*next.distance_to(p)
		if value>score:
			score=value
			item.end=next
		if clearance>.24: break
	if score==-INF:
		var offset=width+item.radius
		for zone in tread.lanes:
			offset=maxf(offset,absf(zone.x)+zone.z+item.radius*1.22+.238)
		item.end=Vector2(offset*side,p.y)
	var delta=item.end-p
	var skid=rng.randf_range(.15,.39) if item.soft else rng.randf_range(.33,.59)
	item.first_hit=item.end-delta.normalized()*minf(delta.length()*.19,skid)
	item.delay=rng.randf_range(.005,.117 if item.soft else .076)
	var lift=rng.randf_range(.12,.56)*lerpf(1.,.47,wide)
	if item.soft: lift*=.65
	# Height is the sum of a sloping chord and a parabolic lift. Account
	# for the original elevation once so changing the ground later cannot
	# reset the clock or launch a second cloud.
	var rise=sqrt(lift)
	var fall=sqrt(lift+maxf(.17,item.pivot.y-.14))
	item.rise=.25*(rise+fall)*(rise+fall)
	item.flight=clampf(.451*(rise+fall)*(.996 if not item.torn else 1.21),.46,1.15)
	item.tumble=Vector3(delta.y,rng.randf_range(-.43,.43),-delta.x).normalized()
	item.throw_angle=TAU if item.radius<.385 and not item.soft and rng.randf()<.43 else .0
	item.rock=rng.randf_range(-.52,.91)*lerpf(1.,.46,wide)
	item.glide=rng.randf_range(-.22,.22) if item.torn else .0
	item.drag=1.77 if item.torn else (1.34 if item.soft else 1.084)
	item.hop=rng.randf_range(.063,.168)*lerpf(1.,.56,wide)
	if item.soft: item.hop*=.24 if item.torn else .47
	item.bounce=.171+item.hop*1.16+rng.randf_range(.02,.076)
	duration=maxf(duration,item.delay+item.flight+item.bounce)

# [FICTIONAL] Choose failures in chassis space before the body pitches
# onto its rims. A hit forward reaches the mirror and front step before
# the rear mudflap. Hits on a turning roof use that joint's actual pose.
func _brackets(unit,pack:ArrayMesh):
	var mark=unit.get_meta(&"surface_wear",{})
	var p:Vector3=mark.get("local",Vector3(.0,1.,.0))
	var group=mark.get("group",-1)
	if group>=0: p=unit.mount.local_pose(group)*p
	var load_at={}
	for mesh in pack.get_meta(&"pieces"):
		if not mesh.has_meta(&"bracket"): continue
		var pivot:Vector3=mesh.get_meta(&"pivot")
		var lever=mesh.get_aabb().size.length()
		var receiver=Vector3(pivot.x*.86,pivot.y,pivot.z)
		var span=(receiver-p)*Vector3(1.09,.61,.841)
		var flex=.836+.23*lever+.15*sin(seed_id*2.71+mesh.get_meta(&"bracket")*3.64)
		load_at[mesh]=flex/(.65+span.length_squared())
	var ordered=load_at.keys()
	ordered.sort_custom(func(a,b): return load_at[a]>load_at[b])
	# Retain the least stressed bracket. Let the nearest pair break off
	# even when a roof strike lies between two widely separated feet.
	for i in range(2,ordered.size()):
		var mesh=ordered[i]
		if i==ordered.size()-1 or load_at[mesh]<.267:
			retained[mesh]=mesh.get_meta(&"mounted")

func open(unit,pack:ArrayMesh,id:int,prior=null):
	seed_id=id
	home=Vector2(unit.position.x,unit.position.z)
	right=Vector2(cos(unit.rotation.y),-sin(unit.rotation.y))
	back=Vector2(-right.y,right.x)
	width=unit.half_width+unit.tyre_width*.68
	length_front=absf(unit.front_station)+.95
	length_rear=absf(unit.back_station)+.95
	position.y=-unit.position.y
	var rng=RandomNumberGenerator.new()
	rng.seed=id*60509+pack.get_meta(&"pieces").size()*7231
	if not empty:
		empty=ShaderMaterial.new()
		empty.shader=OMIT
	for key in [&"cab_axis",&"fire_seed",&"strike0",&"strike1",&"strike2",&"strike3",&"patina",&"arches",&"pickup"]:
		var param=unit.body.get_instance_shader_parameter(key)
		if param!=null: paint[key]=param
	attached=[unit.body]
	if unit.mount:
		attached.append_array(unit.mount.parts)
		for group in unit.mount.design.remains:
			var support=unit.mount.parts[group[0]]
			var detail=_part(support,group[1],unit,Vector3.ZERO,false)
			detail.name="RemainingTrim"
			attached.append(detail)
	else:
		var frame=_part(unit.body,pack,unit,Vector3.ZERO,false)
		frame.name="RemainingTrim"
		attached.append(frame)
	if unit.sheet:
		var skin=_part(unit.body,unit.sheet,unit,Vector3.ZERO,false)
		skin.name="FoldedPanels"
		attached.append(skin)
		for slot in unit.sheet.get_meta(&"slots"):
			unit.body.set_surface_override_material(slot,empty)
	if pack.has_meta(&"interior"):
		if not scorched:
			scorched=ShaderMaterial.new()
			scorched.shader=preload("res://code/column/inside.gdshader")
			preload("res://code/aftermath.gd").bind_wear(scorched)
			scorched.set_shader_parameter(&"creases",preload("res://assets/units/column/shaped/creases.dds"))
		var cab=_part(unit.body,pack.get_meta(&"interior"),unit,Vector3.ZERO,false)
		cab.name="Cabin"
	if unit.mount and unit.mount.patrol: _brackets(unit,pack)
	for mesh in pack.get_meta(&"pieces"):
		if retained.has(mesh):
			var hardware=_part(unit.body,retained[mesh],unit,Vector3.ZERO,false)
			hardware.name="Held%d"%mesh.get_meta(&"bracket")
			attached.append(hardware)
			continue
		var item=Loose.new()
		item.pivot=mesh.get_meta(&"pivot")
		item.node=_part(self,mesh,unit,item.pivot,true)
		item.node.name="Loose%d"%pieces.size()
		item.soft=item.node.get_meta(&"fabric")
		item.radius=clampf(mesh.get_aabb().size.length()*.395,.15,1.13)
		if mesh.has_meta(&"bracket"): item.radius=mesh.get_aabb().size.length()*.5+.037
		var basis=unit.carriage.transform
		if unit.mount:
			# Use the pose just before the body settles. Stitch photos,
			# retained rails and detached luggage agree on the release frame.
			var slot=mesh.get_meta(&"slots")[0]
			var pose=unit.mount.local_pose(unit.mount.design.slot[slot])
			if prior!=null: pose=prior*pose
			item.start=basis*pose.translated_local(item.pivot)
			item.pivot=pose*item.pivot
		else: item.start=basis.translated_local(item.pivot)
		item.start.origin.y+=unit.position.y
		item.node.transform=item.start
		var flip=rng.randf()>.5
		var axis:Vector3=mesh.get_meta(&"bedding",AXES[mesh.get_meta(&"short_axis")])
		if flip: axis=-axis
		item.contact_points=mesh.get_meta(&"above" if flip else &"below")
		item.torn=mesh.has_meta(&"torn")
		if item.torn:
			# Compress the sides as the sheet buckles in on itself.
			var thin:int=mesh.get_meta(&"short_axis")
			item.flattened=Vector3(.78,.83,.76)
			item.flattened[thin]=.74
			item.node.extra_cull_margin=.35
		item.rest=Basis(Vector3.UP,rng.randf_range(-PI,PI))*Basis(Quaternion(axis,Vector3.UP))
		_destination(item,rng)
		pieces.append(item)
	for slot in pack.get_meta(&"stripped"):
		unit.body.set_surface_override_material(slot,empty)
	paint.clear()
	unit.set_meta(&"changed_geometry",true)

func _height(ground,p:Vector2) -> float:
	return ground.height(home+right*p.x+back*p.y)

func _sit(ground,item:Loose,at:Vector2,face:Basis) -> Transform3D:
	var h=maxf(.225,item.radius*.76)
	var dx=Vector2(h,0.)
	var dz=Vector2(0.,h)
	var rise_x=_height(ground,at-dx)-_height(ground,at+dx)
	var rise_z=_height(ground,at-dz)-_height(ground,at+dz)
	var slope=Vector2(rise_x,rise_z).limit_length(h*1.77)
	var normal=Vector3(slope.x,h*2.,slope.y).normalized()
	var pose=Basis(Quaternion(Vector3.UP,normal))*face
	var height=-INF
	for vertex in item.contact_points:
		var offset=pose*(vertex*item.flattened)
		var sample_at=at+Vector2(offset.x,offset.z)
		var support=_height(ground,sample_at)-offset.y
		if support>height:
			height=support
			if at==item.first_hit: item.toe=sample_at
	return Transform3D(pose,Vector3(at.x,height-.006,at.y))

func settle(ground):
	# Cancel carriage height. Each detached piece follows its own ground,
	# including when a later cut affects just the far end of the debris.
	position.y=-get_parent().position.y
	for item in pieces:
		item.stop=_sit(ground,item,item.end,item.rest)
		if not finished:
			var turn=item.throw_angle*.023+item.rock*.124
			item.touch=_sit(ground,item,item.first_hit,Basis(Vector3.UP,turn)*item.rest)
	advance(0.)

func replay(ground):
	elapsed=0.
	finished=false
	settle(ground)

func advance(dt:float):
	var before=elapsed
	elapsed=minf(duration,elapsed+maxf(0.,dt))
	finished=elapsed>=duration
	# The negative interval carries the initial soot transition on the
	# attached shell. Only detached pieces use positive values.
	var veil=smoothstep(.0,minf(1.1,duration),elapsed)-1.
	if veil!=last_veil:
		for frame in attached: frame.set_instance_shader_parameter(&"loose",Vector4(.0,.0,.0,veil))
		last_veil=veil
	for item in pieces:
		var time=elapsed-item.delay
		var rate=clampf(time/item.flight,.0,1.)
		if finished or time>=item.flight+item.bounce:
			item.node.transform=item.stop
		elif time<=0.:
			item.node.transform=item.start
		elif time<item.flight:
			var t=rate
			var path=item.start.origin.lerp(item.touch.origin,1.-pow(1.-t,item.drag))
			var arch=4.*t*(1.-t)
			path.y=lerpf(item.start.origin.y,item.touch.origin.y,t)+item.rise*arch
			path+=Vector3(item.tumble.x,.0,item.tumble.z)*item.glide*arch
			var sway=item.rock*arch+item.throw_angle*t*(1.19-.19*t)
			var turn=item.start.basis.slerp(item.touch.basis,smoothstep(.0,1.,t))
			item.node.transform=Transform3D(Basis(item.tumble,sway)*turn,path)
		else:
			var t:float=(time-item.flight)/item.bounce
			var frame=item.touch.interpolate_with(item.stop,1.-pow(1.-t,1.67))
			var arch=4.*t*(1.-t)
			frame.origin.y+=arch*item.hop
			frame.basis=Basis(item.tumble,arch*minf(.148,item.hop*1.7))*frame.basis
			item.node.transform=frame
		if item.torn:
			var crush=smoothstep(.39,1.,rate)
			item.node.basis=item.node.basis.scaled_local(Vector3.ONE.lerp(item.flattened,crush))
			# A ray follows the carried surface until the folded bundle
			# occupies most of its footprint. Rewind restores the open sheet.
			if (rate>.756)!=item.node.has_meta(&"rest_mesh"):
				if rate>.756: item.node.set_meta(&"rest_mesh",item.node.mesh.get_meta(&"gathered"))
				else: item.node.remove_meta(&"rest_mesh")
				get_parent().set_meta(&"changed_geometry",true)
		if item.phase!=rate:
			var v=item.pivot
			item.node.set_instance_shader_parameter(&"loose",Vector4(v.x,v.y,v.z,(3. if item.torn else 1.)+rate))
			item.phase=rate
		var contact=item.flight+item.delay
		if before<contact and elapsed>=contact and dt<=.5:
			var slide=item.end-item.first_hit
			var point=home+right*item.toe.x+back*item.toe.y
			landed.emit(point,right*slide.x+back*slide.y,item.radius,item.soft,contact-before)
