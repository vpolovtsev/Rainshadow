extends RefCounted
# [FICTIONAL] Lightweight rigid-body motion for a visible wreck only.
# Positions use the vehicle's XZ axes with absolute height. No action
# here changes the simulation, damage, movement or collision orders.
const Shapes=preload("res://code/column/sockets.gd")
const Bed=preload("res://assets/units/column/socket.glb")
const Finish=preload("res://code/column/scrap.gdshader")
const Retained=0
const Wedged=1
const Free=2
const STEP=1./90.
const LIMIT=522
const RADIUS=.863
static var castings=[]
static var material:ShaderMaterial

var rig
var pile
var field
var well:MeshInstance3D
var crown:MeshInstance3D
var lining:MeshInstance3D
var anchor=Vector3.ZERO
var centre=Vector3.ZERO
var cloud=PackedVector3Array()
var radii=PackedFloat32Array()
var deck=Transform3D.IDENTITY
var inverse=Transform3D.IDENTITY
var launch=Transform3D.IDENTITY
var seat=Transform3D.IDENTITY
var orientation=Basis.IDENTITY
var place=Vector3.ZERO
var velocity=Vector3.ZERO
var spin=Vector3.ZERO
var left_edge=1.
var direction=Vector3.RIGHT
var seed_value=0
var mode=Retained
var ticks=0
var time=.0
var finished=false
var angle=.0
var rate=.0
var limit=.0
var contacts=0
var touched=false
var quiet=0
var support=Vector3.UP

static func _prepare():
	if not castings.is_empty(): return
	var scene=Bed.instantiate()
	var node=scene if scene is MeshInstance3D else scene.find_children("*","MeshInstance3D",true,false)[0]
	var mesh=node.mesh
	var raw=mesh.get("_surfaces")
	for i in 6:
		var shape=ArrayMesh.new()
		shape.set("_surfaces",[raw[i]])
		castings.append(shape)
	material=ShaderMaterial.new()
	material.shader=Finish
	material.set_shader_parameter(&"scale_map",preload("res://assets/units/column/tempered.png"))
	scene.free()

func _fitting(parent:Node3D,part:int):
	var node=MeshInstance3D.new()
	node.name=["RingSeat","Underside","BentLiner"][mini(2,part)]
	node.mesh=castings[part]
	node.material_override=material
	parent.add_child(node)
	node.position=anchor
	node.set_instance_shader_parameter(&"tint",fposmod(seed_value*.713,7.))
	node.visible=false
	return node

func _probe(p:Vector3,radius:float):
	cloud.append(p-centre)
	radii.append(radius)

func capture(unit,key:int,prior):
	rig=unit.mount
	pile=unit.scatter
	seed_value=unit.unit_id*2917+key*173
	var shape=Shapes.SHAPES[key]
	anchor=Vector3(.0,shape[0],rig.ring.z)
	centre=anchor+shape[1]
	for point in shape[2]: _probe(anchor+point,.012)
	for i in 6:
		var a=TAU*i/6.
		_probe(anchor+Vector3(.584*cos(a),-.113,.584*sin(a)),.019)
	# The long overhang can be the first thing to meet the ground. Keep
	# the elevation and recoil at the moment the live rig stopped moving.
	for i in 7:
		var p=rig.hinge.lerp(rig.end,(i+1)/7.)
		_probe(rig.tube.transform*p,.109 if i>2 else .214)
	seat=rig.upper.transform
	launch=unit.carriage.transform*(rig.frame.transform if prior==null else prior)*seat
	launch.origin.y+=unit.position.y
	var wear=unit.get_meta(&"surface_wear",{})
	var hit:Vector3=wear.get("local",anchor+Vector3(.6,.5,-.8))
	var group=wear.get("group",-1)
	if group>=0: hit=rig.local_pose(group)*hit
	seed_value+=roundi(hit.x*173.+hit.y*91.+hit.z*267.)
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	# Vary the lateral push with the marked panel, including forces off
	# the centreline. The three outcomes share a single released pose.
	left_edge=signf(hit.x) if absf(hit.x)>.23 else (-1. if rng.randf()<.5 else 1.)
	direction=Vector3(left_edge,.0,clampf((hit.z-anchor.z)*.19,-.51,.51)+rng.randf_range(-.36,.36)).normalized()
	var roll=rng.randf()
	mode=Retained if roll<.448 else (Wedged if roll<.796 else Free)
	_prepare()
	well=_fitting(rig.parts[0],0)
	crown=_fitting(rig.upper,1)
	lining=_fitting(rig.parts[0],2+posmod(seed_value+key,4))
	well.rotate_y(rng.randf_range(-PI,PI))
	lining.rotate_y(atan2(-direction.z,direction.x)+rng.randf_range(-.5,.5))
	reset(mode)

func reset(choice:int):
	mode=choice
	well.visible=mode!=Retained
	crown.visible=mode!=Retained
	lining.visible=mode!=Retained
	time=.0
	ticks=0
	finished=false
	touched=false
	contacts=0
	angle=.0
	quiet=0
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	limit=rng.randf_range(.209,.423) if mode==Wedged else .0
	rate=rng.randf_range(2.55,4.17) if mode==Wedged else rng.randf_range(.55,.87)
	orientation=launch.basis
	place=launch*centre
	velocity=direction*rng.randf_range(3.65,5.14)+Vector3.UP*rng.randf_range(5.4,7.14)
	# Torque varies with the marked sector. A glancing release mostly
	# yaws, a stronger off-axis one rolls through its first contact.
	var tilt=rng.randf_range(.07,1.99)
	var pitch=rng.randf_range(-.62,.52)
	spin=Vector3(pitch+.47*direction.z,rng.randf_range(-1.93,1.79),-left_edge*tilt)
	rig.upper.transform=seat
	if field: settle(field)

func settle(ground):
	field=ground
	var unit=pile.get_parent()
	deck=unit.carriage.transform*rig.frame.transform
	deck.origin.y+=unit.position.y
	inverse=deck.affine_inverse()
	if mode==Free and finished:
		# When an old crater changes keep the same horizontal resting
		# point and orientation. Only the required support height changes.
		place.y+=_underfoot()
	display()

func _floor(at:Vector3):
	return field.height(pile.home+pile.right*at.x+pile.back*at.z)

func _surface(p:Vector3,thickness:float):
	var local=inverse*p
	if absf(local.x)<pile.width-.062 and local.z> -pile.length_front+.086 and local.z<pile.length_rear-.056:
		# Fold in the ends of the block toward the nose and tail.
		var top=anchor.y-.123-.143*smoothstep(1.67,2.93,absf(local.z))
		support=deck.basis.y
		var rise=top+thickness-local.y
		var dx=pile.width-.062-absf(local.x)
		var dz=(pile.length_rear-.056-local.z) if local.z>.0 else (pile.length_front-.086+local.z)
		if rise>minf(dx,dz) and p.y>_floor(p)+thickness:
			support=(deck.basis.x*signf(local.x)) if dx<dz else (deck.basis.z*signf(local.z))
			return minf(dx,dz)+thickness
		return rise/maxf(support.y,.67)
	support=Vector3.UP
	return _floor(p)+thickness-p.y

func _underfoot():
	var depth=-INF
	for i in cloud.size():
		var penetration=_surface(place+orientation*cloud[i],radii[i])
		if support.y>.52: depth=maxf(depth,penetration)
	return .0 if depth== -INF else depth

func _normal(p:Vector3,face:Vector3):
	if face!=Vector3.UP: return face
	var d=.174
	var x=_floor(p-Vector3.RIGHT*d)-_floor(p+Vector3.RIGHT*d)
	var z=_floor(p-Vector3.BACK*d)-_floor(p+Vector3.BACK*d)
	var grad=Vector2(x,z).limit_length(.46)
	return Vector3(grad.x,d*2.,grad.y).normalized()

func _strike(arm:Vector3,n:Vector3):
	var v=velocity+spin.cross(arm)
	var speed=-v.dot(n)
	if speed<.0: return
	var normal=arm.cross(n)
	var push=(1.+(.216 if speed>1.61 else .0))*speed/(1.+.69*normal.length_squared())
	var slide=v+n*speed
	var friction=-slide/(1.+.69*arm.length_squared())
	var impulse=n*push+friction.limit_length(.73*push)
	velocity+=impulse
	spin+=.69*arm.cross(impulse)
	contacts+=1

# Distance from the projected centre of mass to the nearest load-bearing
# edge. A long tube touching the ground can hold the body at a steep angle.
func _span(points:PackedVector2Array):
	if points.is_empty(): return Vector2.INF
	if points.size()==1: return points[0]
	var outline=Geometry2D.convex_hull(points)
	var shortest=outline[0]
	if outline.size()>=4 and Geometry2D.is_point_in_polygon(Vector2.ZERO,outline): return Vector2.ZERO
	for i in range(1,outline.size()):
		var gap=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,outline[i-1],outline[i])
		if gap.length_squared()<shortest.length_squared(): shortest=gap
	return shortest

func overhang():
	var points=PackedVector2Array()
	for i in cloud.size():
		var arm=orientation*cloud[i]
		if _surface(place+arm,radii[i])>=-.054 and support.y>.52:
			points.append(Vector2(arm.x,arm.z))
	return _span(points)

func _free(offset:float):
	velocity.y-=10.8*STEP
	velocity*=.9982
	spin*=.9979
	place+=velocity*STEP
	var pace=spin.length()
	if pace>.00001:
		orientation=(Basis(spin/pace,pace*STEP)*orientation).orthonormalized()
	# Resolve the deepest contacts first. Several impulses may counter
	# each other when the tube and a corner rest at different heights.
	var floor_y=-INF
	var side=Vector3.ZERO
	var ids=[]
	var normals=[]
	var depths=[]
	var feet=PackedVector2Array()
	for i in cloud.size():
		var arm=orientation*cloud[i]
		var p=place+arm
		var hit=_surface(p,radii[i])
		if ticks>116 and hit>=-.049 and support.y>.52: feet.append(Vector2(arm.x,arm.z))
		if hit<-.009: continue
		if support.y<.52:
			if hit>side.length(): side=hit*support
		else: floor_y=maxf(floor_y,hit)
		ids.append(arm)
		normals.append(support)
		depths.append(hit)
	if ids.is_empty():
		quiet=0
		return
	if floor_y>.0: place.y+=floor_y
	place+=side.limit_length(.076)
	for j in ids.size():
		if normals[j].y>.52 and depths[j]<floor_y-.021: continue
		var p=place+ids[j]
		var n=_normal(p,normals[j])
		if not touched and p.y<=_floor(p)+.24 and velocity.y<-.94:
			touched=true
			var slide=Vector2(velocity.x,velocity.z)
			var at=pile.home+pile.right*p.x+pile.back*p.z
			if offset>=.0:
				pile.dropped.emit(at,pile.right*slide.x+pile.back*slide.y,1.53,false,offset)
		_strike(ids[j],n)
	# When the instantaneous contacts do not straddle the centre,
	# resistance to rolling cannot hold the weight. Follow the
	# shortest edge of the contact polygon until another side touches.
	var damping=.0
	var supported=false
	if ticks>116 and not feet.is_empty():
		var gap=_span(feet)
		supported=gap.length_squared()<.0077
		if supported:
			damping=smoothstep(144.,276.,float(ticks))
		elif velocity.length_squared()+spin.length_squared()<.734:
			var tilt=Vector3(-gap.y,.0,gap.x).limit_length(.64)*STEP*5.31
			spin+=tilt
			velocity+=tilt.cross(Vector3.UP*.63)
	velocity*=.982-.53*damping
	spin*=.975-.589*damping
	quiet=quiet+1 if supported and velocity.length_squared()+spin.length_squared()<.0101 else 0

func _hinged():
	# The weight fights the initial angular impulse until the seat catches.
	# A displaced lip holds one edge open. Retained mounts settle flat.
	var speed=31. if mode==Retained else 15.
	rate+=STEP*((limit-angle)*speed*speed-rate*(1.18*speed))
	angle+=rate*STEP
	if angle<.0:
		angle=.0
		rate=absf(rate)*.229

func display():
	if mode==Free:
		rig.upper.transform=inverse*Transform3D(orientation,place-orientation*centre)
	else:
		var p=anchor+direction*RADIUS
		var axis=Vector3.UP.cross(direction)
		var turn=Basis(axis,angle)
		# Fold around one side of the lip, carrying the still-pitched
		# tube, the remaining trim and every damage patch together.
		var final=Transform3D(turn,p-turn*p)*seat
		rig.upper.transform=(inverse*launch).interpolate_with(final,smoothstep(.0,.124,time))

func advance(delta:float):
	if finished or not field or delta<=.0: return
	var before=time
	time=minf(6.,time+delta)
	var target=mini(floori((time+.0000001)/STEP),LIMIT)
	while ticks<target:
		ticks+=1
		if ticks==4 and delta<=.5: pile.shifted.emit(pile.to_global(launch*anchor),mode)
		if mode==Free: _free(clampf(ticks*STEP-before,.0,delta) if delta<=.5 else -1.)
		else: _hinged()
		if (mode==Free and quiet>15) or (mode!=Free and ticks>=117) or ticks>=LIMIT:
			finished=true
			if mode==Free: place.y+=_underfoot()
			else: angle=limit
			break
	display()
