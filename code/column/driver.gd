extends "res://code/column/occupant.gd"
# [FICTIONAL] An articulated driver for a nearby cab. The wheel, body
# pivots, gestures and contact poses describe only the game artwork.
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
var controls:MeshInstance3D
var instruments:MeshInstance3D
var angle=.0
var look=.0
var elbow=Vector2.ZERO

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
	var number=car.unit_id
	suit(number,plan,false,plan.hips)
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
	# Exclude the real transparent panes from opaque rigid queries.
	car.set_meta(&"changed_geometry",true)
	if car.mount: car.mount.sync_materials()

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
	var bend=Vector3(side*(.305+elbow[i]*.142),-.97,.217+elbow[i]*.109)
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
	# The seat fixes the pelvis. The two recorded shoulder and neck
	# curves still have room to shift above the turning wheel.
	sample(t)
	elbow=Vector2(waist.w,spine.w) if handed>0. else Vector2(spine.w,waist.w)
	var light=clampf(-.83*road.x,-.043,.043)
	var bank=clampf(.079*steer-.37*road.z,-.069,.069)
	var back=Quaternion.from_euler(Vector3(-.05+light*.57+waist.y,waist.x*handed,bank*.57+waist.z*handed))
	var shoulder=Quaternion.from_euler(Vector3(-.088+light+spine.y,spine.x*handed,bank+spine.z*handed))
	look=clampf(steer*.566+gaze.x*handed,-.594,.594)
	var head=Quaternion.from_euler(Vector3(gaze.y-.018,look,gaze.z*handed-road.z*.59))
	pose_spine(back,shoulder,head)
	for i in 2: _arm(i,wheel,shoulder)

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
	car.set_meta(&"changed_geometry",true)
	if car.mount: car.mount.sync_materials()
	if profile.donor==93: car.body.set_instance_shader_parameter(&"handwheel",Vector2.ZERO)
	hide()
	queue_free()
