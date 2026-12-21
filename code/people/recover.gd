extends "res://code/people/startle.gd"
# [FICTIONAL] DeCIMo, 15 measured balance recoveries. Preserve the
# current shift, held object, order, contact delay and actual ground.
const EXERCISES=preload("res://assets/units/people/recover.tres")
const WIDTH=7
const SECONDS=1.5
var take=0
var reflected=false
var toe=Vector4.ZERO
var off=false
var footprint=Vector2.ZERO
var turn=.0
var scale=Vector2.ONE
var boot_weight=1.


static func react(actor,clock:float,incoming:Vector3,power:float,salt:int,trial=-1):
	if actor.waiting or not actor.visible or actor.gear.variant<0: return null
	if actor.startle and (clock-actor.startle.start)*actor.startle.rate<SECONDS: return null
	var v=actor.global_basis.orthonormalized().transposed()*incoming
	var lane=posmod(salt,5)
	if v.is_finite() and Vector2(v.x,v.z).length_squared()>.0001:
		lane=clampi(roundi(atan2(absf(v.z),-v.x)*4./PI),0,4)
	var band=2 if power>.84 else (1 if power>.52 else 0)
	var value=new()
	value.take=lane+band*5 if trial<0 else trial%15
	value.reflected=v.z>.0 if trial<0 else trial>=15
	var label=EXERCISES.get_meta(&"motions")[value.take]
	value.data=EXERCISES.get_meta(label)
	value.rate=1.013+.091*sin(1.652*salt)
	value.strength=clampf(.653+.396*power,.0,1.)
	value.start=clock
	value.side=signf(v.x)
	# Allow exactly one planted boot to react. A runner has an
	# existing support schedule, and a turning actor needs both feet.
	if not actor.stepping and actor.turning<.073 and actor.left.bearing and actor.right.bearing:
		var foot=actor.right if EXERCISES.get_meta(&"boots")[value.take] else actor.left
		value.recovery_boot=foot
		value.footprint=foot.foot
		value.turn=actor.heading
		value.scale=Vector2(actor.build.x,actor.build.z)*value.strength
		value.boot_weight=1.
	else: value.boot_weight=.48
	actor.startle=value
	actor.body.set_instance_shader_parameter(&"startle_time",Vector3(value.start,value.rate,value.strength))
	return value


func _frame(j:int,t:float):
	return data[j].lerp(data[j+WIDTH],t)


func _angle(j:int,t:float,weight:float):
	var p=data[j]
	var q=data[j+WIDTH]
	var a=Quaternion(p.x,p.y,p.z,p.w).normalized()
	var b=Quaternion(q.x,q.y,q.z,q.w).normalized()
	var result=a.slerp(b,t)
	if reflected: result=Quaternion(-result.x,-result.y,result.z,result.w)
	return Quaternion.IDENTITY.slerp(result,weight)


func sample(t:float,stride:float,run:float):
	var age=(t-start)*rate
	if age>=SECONDS: return false
	var moment=maxf(.0,age)*60.
	var frame=mini(data.size()/WIDTH-2,floori(moment))
	var k=frame*WIDTH
	var f=moment-frame
	var root=_frame(k,f)
	var forward=-1. if reflected else 1.
	var weight=strength*(1.-.186*stride-.182*run)
	shift=Vector3(root.x*boot_weight,root.y,root.z*forward*boot_weight)*weight
	hunch=clampf(-shift.y*6.,.0,.81)
	pelvis=_angle(k+1,f,weight)
	spine=_angle(k+2,f,weight)
	glance=_angle(k+3,f,weight)
	for i in 2:
		var arm=_frame(k+4+i,f)
		raised[i]=Vector3(arm.x,arm.y,arm.z*forward)*weight
	toe=_frame(k+6,f)
	toe.z*=forward
	toe.w*=forward
	off=root.w>.45
	return true


# Called between the usual ankle planner and its terrain/leg IK.
func plant(leg):
	var down=not off
	var strike=down and not leg.bearing
	leg.foot=footprint+(Vector2(toe.x,toe.z)*scale).rotated(-turn)
	leg.clearance=toe.y*strength if off else .0
	leg.pitch=toe.w*strength if off else .0
	leg.bearing=down
	leg.travelling=false
	leg.arriving=false
	leg.progress=1.
	return strike
