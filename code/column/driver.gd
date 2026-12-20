extends Node3D
# [FICTIONAL] An articulated driver for a nearby cab. The wheel, body
# pivots, gestures and contact poses describe only the game artwork.
const People=preload("res://code/people.gd")
const Trim=preload("res://code/column/dashboard.gd")
const ENTER=29.
const LEAVE=36.
# Offsets in the moulded palm space of each glove. A rim can touch
# the fingers while leaving the thumb on the other side of the wheel.
const CONTACT=[
	[Vector3(.0669,.006,.0469),Vector3(.0739,.008,.0412)],
	[Vector3(.0699,.0051,.0406),Vector3(.0739,.0067,.0403)],
	[Vector3(.0739,.006,.0406),Vector3(.0743,.0059,.040)],
	[Vector3(.0682,.0016,.0516),Vector3(.0704,.0024,.046)]
]
# The first wardrobe has more cloth on the left glove. Two carriers
# reuse a larger wheel with that wardrobe, so its thumb sits farther out.
const THICK_GLOVE={92:Vector3(.0676,.0056,.0439),93:Vector3(.0618,.0016,.0586)}
static var tailor=People.new()
var body:MeshInstance3D
var person:Node3D
var rig:Skeleton3D
var controls:MeshInstance3D
var instruments:MeshInstance3D
var profile:Dictionary
var face:int
var size:float
var phase:float
var angle=.0
var head_frame=Quaternion.IDENTITY
var sockets:PackedVector3Array
var bones={}
var grips=[Vector3.ZERO,Vector3.ZERO]
var misses=Vector2.ZERO
var previous_clock=-1.
var look=.0

func _init():
	name="CabDriver"

func _add_mesh(geometry:ArrayMesh,title:String):
	var item=MeshInstance3D.new()
	item.name=title
	item.mesh=geometry
	item.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	item.visibility_range_end=34.
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return item

func seat(car,plan:Dictionary):
	profile=plan
	var number=car.unit_id
	face=People.identity(number+plan.faction*5,2)
	phase=fposmod(.869*number+plan.donor*.311,7.19)
	size=plan.size_m*(.981+.033*fposmod(.719*number,1.))
	var source=tailor.sources.get(plan.faction)
	if not source:
		source=load(People.DIRECTORY+"crew_%d.glb"%plan.faction)
		tailor.sources[plan.faction]=source
	person=source.instantiate()
	add_child(person)
	for piece in person.find_children("*","MeshInstance3D",true,false):
		if piece.name==&"Walker":
			body=piece
		else:
			piece.free()
	rig=person.find_child("Skeleton3D",true,false)
	for i in rig.get_bone_count():
		bones[rig.get_bone_name(i)]=i
		sockets.append(rig.get_bone_global_rest(i).origin)
	person.scale=Vector3.ONE*size
	person.position=plan.hips-sockets[bones[&"Hips"]]*size
	body.material_override=tailor.cloth(plan.faction,face)
	body.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.extra_cull_margin=.78
	body.visibility_range_end=34.
	body.set_instance_shader_parameter(&"cadence",Vector3(phase,.108,-1. if number%2 else 1.))
	body.set_instance_shader_parameter(&"sheltered",1.)
	instruments=_add_mesh(Trim.cabin(plan),"SeatAndDashboard")
	controls=_add_mesh(Trim.rim(plan),"Handwheel")
	for i in 2:
		var side=-1. if i==0 else 1.
		var key="L" if i==0 else "R"
		var boot=Vector3(side*.158,-.352,-.526)
		var foot=Quaternion(Vector3.RIGHT,-.271)
		var j=bones[key+"Hip"]
		_chain(j,sockets[bones[&"Hips"]]+boot,Vector3(.13*side,.37,-1.),Quaternion.IDENTITY,foot)
	car.body.set_surface_override_material(plan.slot,plan.near_glass)
	if car.mount: car.mount.sync_materials()

# Axis-preserving two-link solve. Each limb keeps its imported length.
# Set local bone twists from the parent orientation after leaning.
func _chain(first:int,target:Vector3,pole:Vector3,parent:Quaternion,tip:Quaternion):
	var root=rig.get_bone_global_pose(first).origin
	var u=sockets[first+1]-sockets[first]
	var v=sockets[first+2]-sockets[first+1]
	var reach=target-root
	var d=clampf(reach.length(),absf(u.length()-v.length())+.0001,u.length()+v.length()-.0001)
	var axis=reach.normalized()
	var x=(u.length_squared()-v.length_squared()+d*d)/maxf(.0001,2.*d)
	var arm=axis*x+pole.slide(axis).normalized()*sqrt(maxf(.0,u.length_squared()-x*x))
	var qa=Quaternion(u.normalized(),arm.normalized())
	var qb=Quaternion(v.normalized(),(axis*d-arm).normalized())
	rig.set_bone_pose_rotation(first,(parent.inverse()*qa).normalized())
	rig.set_bone_pose_rotation(first+1,(qa.inverse()*qb).normalized())
	rig.set_bone_pose_rotation(first+2,(qb.inverse()*tip).normalized())
	return maxf(.0,reach.length()-d)

func _arm(i:int,wheel:Basis,chest:Quaternion):
	var side=-1. if i==0 else 1.
	var grip=profile.grasp
	var landing=wheel*Vector3(side*cos(grip),sin(grip),.0)
	var swept=wheel*Vector3(-side*sin(grip),cos(grip),.0)
	var hub:Vector3=profile.hub
	var contact:Vector3=hub+landing*profile.radius
	grips[i]=contact
	# Palm follows the circular rim. Knuckles sit just in front of it
	# and the thumb rises along the tangent. Both hands use the same
	# curled glove mesh and grip centre as the walking rig.
	var finger=Vector3(side*.8033,-.4642,-.3731).normalized()
	var across=Vector3(-side*.4213,.0,-.9069)
	var inside=Vector3(-side*.421,-.886,.196)
	var fan=(.88*across-.48*inside).slide(finger).normalized()
	var rest=Basis(finger,fan,finger.cross(fan))
	var path=(-wheel.z*.88-landing*.37+wheel.y*.92).normalized()
	var line=swept.slide(path).normalized()
	var basis=Basis(line,-.33*side)*Basis(path,line,path.cross(line))*rest.transposed()
	var palm=Vector3(side*-.421,.0,-.907)*.48+inside*.88
	var at=CONTACT[profile.donor-90][i]
	if i==0 and profile.faction==0: at=THICK_GLOVE.get(profile.donor,at)
	var offset=(finger*at.x+fan*at.y+palm*at.z)*size
	var wrist=person.transform.affine_inverse()*(contact-basis*offset)
	var bend=Vector3(side*.305,-.97,.217)
	var first=bones["LArm" if i==0 else "RArm"]
	misses[i]=_chain(first,wrist,bend,chest,basis.get_rotation_quaternion())*size

func advance(car,clock:float):
	if clock==previous_clock: return
	previous_clock=clock
	var steer=clampf(car.steer,-.514,.514)
	angle=steer*profile.travel
	var wheel=Basis(Vector3.RIGHT,profile.tilt)*Basis(Vector3.BACK,angle)
	controls.transform=Transform3D(wheel,profile.hub)
	if profile.donor==93: car.body.set_instance_shader_parameter(&"handwheel",Vector2(angle,1.))
	var road=car.sway
	var t=phase+clock
	var dial=.079+.832*(1.-exp(-car.velocity.length()*.124))
	instruments.set_instance_shader_parameter(&"motion",Vector2(dial,sin(t*2.43)*.3+cos(t*4.52)*.122))
	var breathing=sin(t*2.037+.21*sin(t*.453))
	var light=clampf(-.83*road.x,-.043,.043)
	var shoulder=Quaternion(Vector3.RIGHT,-.088+light+.0073*breathing)
	shoulder*=Quaternion(Vector3.BACK,clampf(.079*steer-.37*road.z,-.069,.069))
	var back=Quaternion.IDENTITY.slerp(shoulder,.57)
	rig.set_bone_pose_rotation(bones[&"Belt"],back)
	rig.set_bone_pose_rotation(bones[&"Chest"],(back.inverse()*shoulder).normalized())
	var scan=fposmod(t,6.94)
	var glance=smoothstep(.38,.93,scan)*(1.-smoothstep(1.33,1.82,scan))
	look=clampf(steer*.57+.303*glance+.019*sin(t*.809),-.41,.41)
	var pitch=.014*breathing-.041*sin(t*.97)-.024*glance
	var neck=Quaternion(Vector3.UP,look*.31)*Quaternion(Vector3.RIGHT,pitch*.33)
	head_frame=(Quaternion(Vector3.UP,look)*Quaternion(Vector3.RIGHT,pitch)*Quaternion(Vector3.BACK,-road.z*.59)).normalized()
	rig.set_bone_pose_rotation(bones[&"Neck"],(shoulder.inverse()*neck).normalized())
	rig.set_bone_pose_rotation(bones[&"Head"],(neck.inverse()*head_frame).normalized())
	body.set_instance_shader_parameter(&"head_frame",Vector4(head_frame.x,head_frame.y,head_frame.z,head_frame.w))
	for i in 2: _arm(i,wheel,shoulder)

func eye_point():
	var head=bones[&"Head"]
	var local=rig.get_bone_global_pose(head)*(People.Walker.EYE_LINE-sockets[head])
	return person.transform*local

# [FICTIONAL] Width controls the lens without moving through the window.
func passenger(turn:Vector2,zoom:float,clean:bool):
	var closed=profile.donor==91
	var az=(.724 if closed else 1.136)+turn.x
	var el=(.708 if closed else (.392 if profile.donor==90 else .449))+turn.y
	var back=Vector3(sin(az)*cos(el),sin(el),cos(az)*cos(el))
	var at=profile.hub+(Vector3(.018,.085,-.012) if closed else Vector3(.08,.068,-.012))
	if not clean: at-=Vector3(cos(az),.0,-sin(az))*(.060 if closed else .068)
	return {at=at,eye=at+back*(.595 if closed else .894),width=(.638 if closed else .816)*zoom}

func vacate(car):
	car.body.set_surface_override_material(profile.slot,profile.far_glass)
	if car.mount: car.mount.sync_materials()
	if profile.donor==93: car.body.set_instance_shader_parameter(&"handwheel",Vector2.ZERO)
	hide()
	queue_free()
