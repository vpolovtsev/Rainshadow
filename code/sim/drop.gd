extends RefCounted
# [FICTIONAL] Descent of an empty aircraft in the game. XZ travel and the
# ground event use the same curve. No visual hull or camera affects play.
const TICK=1./30.
const ALTITUDE=[82.,19.5]
const GRAVITY=[14.871,11.69]
const DRAG=[.23,.317]
var rotor:bool
var start:Vector2
var stop:Vector2
var velocity:Vector2
var drift:Vector2
var height:float
var duration:float
var heading:float
var turn:float
var bias:float
var seed_value:int
var steps:int
var index=0
var abandoned=null
var half_size:float
var radius:float
var incoming=Vector2.INF


func launch(e:Dictionary,half:float,level=-1.,variant=0):
	rotor=e.kind==8
	var k=int(rotor)
	start=e.pos
	heading=e.yaw
	height=ALTITUDE[k] if level<.0 else level
	half_size=maxf(1.,half-2.)
	radius=3.
	var strike=e.get("last_air_contact",Vector3.INF)
	var direction=e.get("last_air_direction",Vector3.ZERO)
	seed_value=hash([int(e.id),e.faction,e.get("strikes",0),variant,
		roundi(start.x*10.),roundi(start.y*10.),roundi(heading*91.)])
	var dice=RandomNumberGenerator.new()
	dice.seed=seed_value
	var right=Vector2(cos(heading),-sin(heading))
	var push=Vector2(direction.x,direction.z).limit_length()
	var lever=.0
	if strike.is_finite():
		lever=clampf((Vector2(strike.x,strike.z)-start).dot(right)*.72,-1.,1.)
	bias=clampf(dice.randf_range(-.319,.319)+.828*lever+.29*push.dot(right),-1.,1.)
	if absf(bias)<.224: bias=.224 if (seed_value&1) else -.224
	turn=bias*dice.randf_range(.283,1.127)
	var drop=sqrt(2.*maxf(.0,height-1.178)/GRAVITY[k])
	steps=maxi(1,ceili(drop/TICK*dice.randf_range(.972,1.061)))
	duration=steps*TICK
	velocity=e.get("vel",Vector2.ZERO)
	drift=(right*bias*dice.randf_range(.71,2.079)+push*.918)*minf(1.,height*.27)
	stop=point(duration)
	return self


# [FICTIONAL] Only the arriving velocity, attitude and art seed survive
# a hidden loss. Never keep the approach, target, orders or live actor.
func ending()->Dictionary:
	return {speed=speed(duration),turn=turn,bias=bias,seed=seed_value,steps=steps}


func discovered(e,half):
	launch(e,half)
	var impact=e.landing
	stop=e.pos
	incoming=impact.speed
	seed_value=impact.seed
	turn=impact.turn
	bias=impact.bias
	steps=impact.steps
	duration=steps*TICK
	index=steps
	return self


func point(t:float)->Vector2:
	if incoming.is_finite(): return stop
	t=clampf(t,.0,duration)
	var drag=DRAG[int(rotor)]
	var travel=(1.-exp(-drag*t))/drag
	var p=start+velocity*travel+drift*(t-travel)/drag
	var border=Vector2.ONE*half_size
	return p.clamp(-border,border)


func speed(t:float)->Vector2:
	if incoming.is_finite(): return incoming
	t=clampf(t,.0,duration)
	var drag=DRAG[int(rotor)]
	var decay=exp(-drag*t)
	var v=velocity*decay+drift*((1.-decay)/drag)
	var p=point(t)
	if absf(p.x)>=half_size-.001 and p.x*v.x>.0: v.x=.0
	if absf(p.y)>=half_size-.001 and p.y*v.y>.0: v.y=.0
	return v


func step()->bool:
	index=mini(steps,index+1)
	return index>=steps
