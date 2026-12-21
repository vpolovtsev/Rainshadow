extends RefCounted
# [FICTIONAL] Additive retarget of CMU 77_09 above the existing gait.
# World position, movement orders, damage and cover remain untouched.
const Takes=preload("res://assets/units/people/avoid.tres")
const SPAN=1.61
var data:PackedVector4Array
var start=.0
var rate=1.
var strength=.0
var side=.0
var hunch=.0
var recovery_boot
var shift=Vector3.ZERO
var raised=[Vector3.ZERO,Vector3.ZERO]
var pelvis=Quaternion.IDENTITY
var spine=Quaternion.IDENTITY
var glance=Quaternion.IDENTITY

static func cue(actor,at:Vector2,clock:float,reach:float,power:float):
	if actor.waiting or not actor.visible or actor.gear.variant<0: return false
	var gap=at-actor.location
	var d=gap.length()
	if d>=reach: return false
	var active=actor.startle
	# Do not replay the first few frames on every neighbouring event.
	# A later cue becomes eligible after both feet have taken the weight.
	if active and (clock-active.start)*active.rate<SPAN: return false
	var phase=actor.offset_time*5.41+actor.carriage*3.84
	var variation=.5+.5*sin(1.38*phase)
	var force=power*(.82+.18*variation)*(1.-smoothstep(reach*.21,reach,d))
	if force<.082: return false
	var value=new()
	value.strength=minf(1.,force)
	var facing=gap.rotated(actor.heading)/maxf(.12,d)
	value.side=clampf(facing.x*.966+.197*cos(phase),-1.,1.)
	value.data=Takes.get_meta(&"fold" if sin(phase)>.0 else &"duck")
	value.rate=.89+.20*(.5+.5*cos(phase))
	value.start=clock+.017+.109*(.5+.5*sin(phase+.71))+.034*d/reach
	actor.startle=value
	# The lashes, the two lids and the painted socket have one clock.
	actor.body.set_instance_shader_parameter(&"startle_time",Vector3(value.start,value.rate,value.strength))
	return true

func _v(index:int,t:float):
	var v=data[index].lerp(data[index+4],t)
	return Vector3(v.x,v.y,v.z)

func sample(t:float,stride:float,run:float):
	var age=(t-start)*rate
	if age>=SPAN: return false
	var n=data.size()/4
	var frame=clampf(age/SPAN,.0,1.)*float(n-1)
	var k=mini(n-2,floori(frame))
	var p=frame-float(k)
	var at=k*4
	var away=-1. if side>.0 else 1.
	var weight=strength*(1.-.13*stride-.14*run)
	var face=weight*Vector3(1.,away,away)
	# A runner has less vertical travel left in the loaded knee.
	# Do not rotate the planted sole or replay the captured trajectory.
	shift=_v(at,p)*Vector3(away,1.,1.)*strength*(1.-.32*stride-.29*run)
	pelvis=Quaternion.from_euler(_v(at+1,p)*face)
	spine=Quaternion.from_euler(_v(at+2,p)*face)
	glance=Quaternion.from_euler(_v(at+3,p)*face)
	hunch=clampf(-shift.y*5.2,.0,1.)
	# The capture lacks scapular translation. Raise the shoulder socket
	# and sleeve together, then solve the arm back onto the held object.
	var onset=smoothstep(.015,.122,age)-smoothstep(.196,.624,age)
	var shrug=onset*strength
	for i in 2:
		var sign_x=2.*i-1.
		raised[i]=Vector3(-sign_x*.016,.051,-.037)*shrug*(.87+.13*side*sign_x)
	return true

func shoulders(actor,clear=false):
	for i in 2:
		var bone=actor.bones[6+i*3]
		var rest=actor.gear.sockets[i][0]
		actor.rig.set_bone_pose_position(bone,rest if clear else rest+raised[i])
