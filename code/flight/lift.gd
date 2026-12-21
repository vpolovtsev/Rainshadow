extends RefCounted
# [FICTIONAL] F4 presentation only. One cold start, a climbing orbit and
# a return to the same patch of hardstand. The match never reads this path.
const LENGTH=46.
const RADIUS=32.71
# Contact strips sampled on the four actual imported models. The centre
# of the load-bearing wheels and the third support define the resting angle.
const AXLE=[Vector2(-2.514,-1.823),Vector2(-2.43,-2.161),Vector2(-.112,-2.062),Vector2(-3.264,-2.029)]
const END=[Vector2(8.22,-1.02),Vector2(6.239,-1.443),Vector2(-4.371,-2.201),Vector2(-.717,-2.021)]
var time=.0
var power=.0
var free=.0
var load_factor=.0
var vibration=.0
var pitch=.0
var rest=.0
var pad:Vector2
var phase=.0
var initial=Vector2.ZERO
var climb=.0
var lift=.0
var rise=.0


func park(style:int,origin:Vector2,seed_angle:Vector2):
	pad=origin
	initial=seed_angle
	var line=END[style]-AXLE[style]
	pitch=atan(line.y/line.x)
	rest=height(AXLE[style])-.008
	lift=rest


func height(contact:Vector2):
	return sin(pitch)*contact.x-cos(pitch)*contact.y


# Integral and value of the same smooth curve. Even on a long frame the
# angle arrives exactly where a series of short frames would have ended.
static func motion(t:float,a:float,b:float) -> Vector2:
	var u=clampf((t-a)/(b-a),.0,1.)
	var integral=(b-a)*u*u*u*(1.-u*.5)+maxf(t-b,.0)
	return Vector2(u*u*(3.-2.*u),integral)


func sample(elapsed:float,actor:Dictionary,yaw:float):
	var cycle=floorf(elapsed/LENGTH)
	time=elapsed-cycle*LENGTH
	var speed=motion(time,1.24,8.37)-motion(time,34.931,45.08)
	var base=motion(LENGTH,1.24,8.37)-motion(LENGTH,34.931,45.08)
	power=clampf(speed.x,.0,1.)
	phase=(speed.y+base.y*cycle)*TAU
	vibration=sin(time*46.73)*.0032*power
	# Fade out the contact constraint only after the shoes are clear.
	var settle=smoothstep(7.93,13.62,time)-smoothstep(27.591,34.052,time)
	free=smoothstep(.009,.281,settle)
	load_factor=clampf(.786*(smoothstep(6.44,9.231,time)-smoothstep(33.074,35.26,time))
			+.148*sin(PI*settle)+.065*(smoothstep(14.,18.,time)-smoothstep(24.,30.,time)),.0,1.)
	var flight=motion(time,11.41,17.25)-motion(time,23.796,29.636)
	var scale=TAU/(23.796-11.41)
	var bend=clampf(flight.y*scale,.0,TAU)
	var facing=yaw-bend
	var pace=RADIUS*scale*maxf(.0,flight.x)
	var advance=Vector2(-sin(yaw),-cos(yaw))
	var right=Vector2(cos(yaw),-sin(yaw))
	actor.pos=pad+(advance*sin(bend)+right*(1.-cos(bend)))*RADIUS if pace>.0 else pad
	actor.yaw=facing
	actor.vel=Vector2(-sin(facing),-cos(facing))*pace
	actor.travel=(cycle*TAU+bend)*RADIUS
	climb=smoothstep(11.02,17.69,time)-smoothstep(23.031,29.356,time)
	rise=settle*7.84+climb*17.446
	lift=rest+rise
	return lift


func adjust(a):
	var fly=smoothstep(.0,1.,free)
	var parked=Vector3(pitch+vibration*.177,.0,vibration*.32)
	# Blend the existing airborne suspension through touchdown. Clamp the
	# last few centimetres to prevent a lagging cabin from sinking into soil.
	var flight=a.attitude
	flight.x+=.073*(1.-climb)
	flight.z-=.181*climb
	a.body.rotation=parked.lerp(flight,fly)
	a.body.position*=fly
	a.body.position.y=maxf(a.body.position.y,-.33*rise)+absf(vibration)*(1.-fly)
	a.tilt*=fly
