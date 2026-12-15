extends Node3D
# [FICTIONAL] Loose trim and stowage come from the original hull. All paths
# and resting angles are for presentation. They never affect match results.
const OMIT=preload("res://code/column/stripped.gdshader")
const AXES=[Vector3.RIGHT,Vector3.UP,Vector3.BACK]
var pieces=[]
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
	for key in [&"cab_axis",&"fire_seed",&"strike0",&"strike1",&"strike2",&"strike3",&"patina",&"arches",&"pickup"]:
		if slots.is_empty() and key in [&"patina",&"arches",&"pickup"]: continue
		var param=unit.body.get_instance_shader_parameter(key)
		if param!=null: node.set_instance_shader_parameter(key,param)
	if loose:
		node.set_instance_shader_parameter(&"loose",Vector4(pivot.x,pivot.y,pivot.z,1.))
		node.visibility_range_end=155.
		node.set_meta(&"fabric",soft)
	return node

func _destination(item:Loose,rng:RandomNumberGenerator):
	# Keep broad pieces apart. The same seed gives the same scatter when
	# a former wreck comes back into view after a change of visibility.
	var p=Vector2(item.pivot.x,item.pivot.z)
	var side=signf(p.x) if absf(p.x)>.25 else (1. if rng.randf()>.5 else -1.)
	var rear=p.y>length_rear-.49
	var front=p.y< -length_front+.49
	var score=-INF
	for i in 18:
		var run=item.radius+rng.randf_range(.28,1.96)
		var cross=rng.randf_range(-1.93,1.93)
		var next:Vector2
		if (front or rear) and i%3!=1:
			next=Vector2(p.x+cross,length_rear+run if rear else -length_front-run)
		else:
			next=Vector2((width+run)*side,p.y+cross)
		var clearance=1.2
		for neighbor in pieces:
			clearance=minf(clearance,next.distance_to(neighbor.end)-item.radius-neighbor.radius)
		var value=clearance-.075*next.distance_to(p)
		if value>score:
			score=value
			item.end=next
		if clearance>.24: break
	var delta=item.end-p
	item.first_hit=item.end-delta.normalized()*minf(delta.length()*.23,.43+item.radius*.18)
	item.delay=rng.randf_range(.0,.068)
	item.flight=clampf(sqrt(maxf(.24,item.pivot.y)*.212)+.118*sqrt(delta.length()),.47,1.03)
	item.tumble=Vector3(-delta.y,rng.randf_range(-.66,.66),delta.x).normalized()
	item.throw_angle=TAU*(1. if rng.randf()>.5 else -1.)*(2. if item.radius<.33 else 1.)
	item.rise=rng.randf_range(.62,1.67)+.124*delta.length()
	item.hop=rng.randf_range(.13,.27)*(.43 if item.soft else 1.)
	item.bounce=.23+item.hop*.92
	duration=maxf(duration,item.delay+item.flight+item.bounce)

func open(unit,pack:ArrayMesh,id:int):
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
	var frame=_part(unit.body,pack,unit,Vector3.ZERO,false)
	frame.name="RemainingTrim"
	if unit.sheet:
		var skin=_part(unit.body,unit.sheet,unit,Vector3.ZERO,false)
		skin.name="FoldedPanels"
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
	for mesh in pack.get_meta(&"pieces"):
		var item=Loose.new()
		item.pivot=mesh.get_meta(&"pivot")
		item.node=_part(self,mesh,unit,item.pivot,true)
		item.node.name="Loose%d"%pieces.size()
		item.soft=item.node.get_meta(&"fabric")
		item.radius=clampf(mesh.get_aabb().size.length()*.395,.15,1.13)
		item.start=unit.carriage.transform.translated_local(item.pivot)
		item.start.origin.y+=unit.position.y
		item.node.transform=item.start
		var flip=rng.randf()>.5
		var axis=AXES[mesh.get_meta(&"short_axis")] * (-1. if flip else 1.)
		item.contact_points=mesh.get_meta(&"above" if flip else &"below")
		if mesh.has_meta(&"torn"):
			var thin:int=mesh.get_meta(&"short_axis")
			item.flattened[thin]=clampf(.155/maxf(mesh.get_aabb().size[thin],.02),.12,.78)
		item.rest=Basis(Vector3.UP,rng.randf_range(-PI,PI))*Basis(Quaternion(axis,Vector3.UP))
		_destination(item,rng)
		pieces.append(item)
	for slot in pack.get_meta(&"stripped"):
		unit.body.set_surface_override_material(slot,empty)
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
		height=maxf(height,_height(ground,at+Vector2(offset.x,offset.z))-offset.y)
	return Transform3D(pose,Vector3(at.x,height-.006,at.y))

func settle(ground):
	# Cancel carriage height. Each detached piece follows its own ground,
	# including when a later cut affects just the far end of the debris.
	position.y=-get_parent().position.y
	for item in pieces:
		item.stop=_sit(ground,item,item.end,item.rest)
		if not finished:
			var turn=item.throw_angle*.028
			item.touch=_sit(ground,item,item.first_hit,Basis(Vector3.UP,turn)*item.rest)
	advance(0.)

func replay(ground):
	elapsed=0.
	finished=false
	settle(ground)

func advance(dt:float):
	elapsed=minf(duration,elapsed+maxf(0.,dt))
	finished=elapsed>=duration
	for item in pieces:
		var time=elapsed-item.delay
		if finished or time>=item.flight+item.bounce:
			item.node.transform=item.stop
		elif time<=0.:
			item.node.transform=item.start
		elif time<item.flight:
			var t:float=time/item.flight
			var path=item.start.origin.lerp(item.touch.origin,t)
			path.y+=item.rise*4.*t*(1.-t)
			item.node.transform=Transform3D(Basis(item.tumble,t*item.throw_angle)*item.start.basis.slerp(item.touch.basis,t),path)
		else:
			var t:float=(time-item.flight)/item.bounce
			var frame=item.touch.interpolate_with(item.stop,1.-pow(1.-t,1.67))
			var arch=4.*t*(1.-t)
			frame.origin.y+=arch*item.hop
			frame.basis=Basis(item.tumble,arch*.146)*frame.basis
			item.node.transform=frame
		if item.flattened!=Vector3.ONE:
			var crush=smoothstep(.67,1.,time/item.flight)
			item.node.basis=item.node.basis.scaled_local(Vector3.ONE.lerp(item.flattened,crush))
