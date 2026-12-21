extends Node3D
# [FICTIONAL] Shared optical gestures for seated and roof-mounted crew.
# Each column of three vectors carries waist, shoulders and gaze in
# vehicle space. The fourth channel records separate arm / weight shifts.
const People=preload("res://code/people.gd")
const MOTION=preload("res://assets/units/people/motorists.tres")
static var tailor=People.new()
var profile:Dictionary
var body:MeshInstance3D
var person:Node3D
var rig:Skeleton3D
var face:int
var size:float
var phase:float
var head_frame=Quaternion.IDENTITY
var sockets:PackedVector3Array
var bones={}
var grips=[Vector3.ZERO,Vector3.ZERO]
var misses=Vector2.ZERO
var previous_clock=-1.
var tape:PackedVector4Array
var waist:Vector4
var spine:Vector4
var gaze:Vector4
var handed=1.
var tempo=1.

func suit(number:int,plan:Dictionary,lookout:bool,hips:Vector3):
	profile=plan
	face=People.identity(number+plan.faction*5,1 if lookout else 2)
	phase=fposmod(.869*number+plan.donor*.311,7.19)
	var variant=posmod(number*3+plan.faction+(1 if lookout else 0),7)
	tape=MOTION.get_meta(&"lookout" if lookout else &"driver")
	handed=-1. if variant%2 else 1.
	tempo=.967+.011*variant
	if lookout:
		phase+=2.14
		tempo*=.869
	size=(.969 if lookout else plan.size_m)*(.981+.033*fposmod(.719*number,1.))
	# Aircrew use the same unhelmeted cut as the construction crew.
	# Their helmet and harness live on the Head and Chest sockets.
	var flight=plan.get("aviator",false)
	var cache=tailor.builders if flight else tailor.sources
	var source=cache.get(plan.faction)
	if not source:
		var file="builder_%d.glb" if flight else "crew_%d.glb"
		source=load(People.DIRECTORY+file%plan.faction)
		cache[plan.faction]=source
	if flight: size=plan.size_m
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
	person.position=hips-sockets[bones[&"Hips"]]*size
	body.material_override=tailor.cloth(plan.faction,face)
	body.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lookout else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.extra_cull_margin=.78
	body.visibility_range_end=86. if lookout else 34.
	body.set_instance_shader_parameter(&"cadence",Vector3(phase,.108,-1. if number%2 else 1.))
	body.set_instance_shader_parameter(&"sheltered",.087 if lookout else 1.)

func sample(t:float):
	var frames=tape.size()/3
	var frame=fposmod(t*60.*tempo,float(frames))
	var i=floori(frame)
	var blend=frame-i
	var next=((i+1)%frames)*3
	i*=3
	waist=tape[i].lerp(tape[next],blend)
	spine=tape[i+1].lerp(tape[next+1],blend)
	gaze=tape[i+2].lerp(tape[next+2],blend)

func pose_spine(back:Quaternion,shoulder:Quaternion,head:Quaternion):
	var neck=shoulder.slerp(head,.397)
	rig.set_bone_pose_rotation(bones[&"Belt"],back)
	rig.set_bone_pose_rotation(bones[&"Chest"],(back.inverse()*shoulder).normalized())
	rig.set_bone_pose_rotation(bones[&"Neck"],(shoulder.inverse()*neck).normalized())
	rig.set_bone_pose_rotation(bones[&"Head"],(neck.inverse()*head).normalized())
	head_frame=head
	body.set_instance_shader_parameter(&"head_frame",Vector4(head.x,head.y,head.z,head.w))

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

func eye_point():
	var head=bones[&"Head"]
	var local=rig.get_bone_global_pose(head)*(People.Walker.EYE_LINE-sockets[head])
	return person.transform*local
