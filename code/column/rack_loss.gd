extends RefCounted
# [FICTIONAL] One constrained joint on the visible wreck. The authored
# pivot, scored length of the slide, grade and last paint point determine
# how far this particular bed settles. No balance or projectile inputs.
const STEP=1./120.
const LIMIT=480
var rack
var pile
var hit_speed=.0
var initial:Vector2
var kick:Vector2
var drag=.0
var heavy=Vector3.ZERO
var stop=.0
var seat=.0
var length_at_stop=.0
var angle=.0
var yaw=.0
var spin=.0
var speed=.0
var stamp=.0
var tick=0
var contact=0
var finished=false
var up=Vector3.UP

func _span(a:float) -> float:
	var tip=rack.hinge+Basis(Vector3.RIGHT,a)*(rack.tip_eye-rack.hinge)
	return tip.distance_to(rack.base_eye)

func capture(unit):
	rack=unit.mount
	pile=unit.scatter
	initial=Vector2(rack.yaw,rack.pitch)
	var hit=unit.get_meta(&"surface_wear",{})
	var point:Vector3=hit.get("local",rack.ring)
	var section:int=hit.get("group",-1)
	var seed_id=unit.unit_id
	var sign_x=signf(point.x)
	var jolt=clampf(absf(point.x)*.61+absf(point.z-rack.ring.z)*.068,.0,1.)
	var strike=section in [rack.JACK,rack.ROD]
	var high=section==rack.TUBE
	var stress=fposmod(seed_id*.627139+point.dot(Vector3(1.717,.541,-.631)),1.)
	# Only the rotating mass has angular travel. A direct blow on the
	# slider leaves a longer trapped section. A stowed rack stays seated.
	heavy=rack.tube.mesh.get_aabb().get_center()-rack.hinge
	var drifting=clampf(unit.tyres.drift*.013,-.091,.091)
	var bump=.013+.078*jolt+.084*float(high)
	kick=Vector2(rack.speed*.656-bump*sign_x,rack.lift*.51+drifting+bump)
	var bound=absf(initial.x)+absf(kick.x)*.218
	seat=minf(initial.y,.119*smoothstep(.014,.22,bound))
	if initial.y<.018:
		kick=Vector2.ZERO
		seat=initial.y
	var open=_span(initial.y)
	var shut=_span(seat)
	var pinch=.04+.36*stress
	if strike: pinch=.56+.257*stress
	elif high: pinch=.016+.079*stress
	# Solve in slide space rather than interpolating angular endpoints.
	length_at_stop=lerpf(shut,open,pinch)
	var a=seat
	var b=initial.y
	for i in 19:
		var m=(a+b)*.5
		if _span(m)<length_at_stop: a=m
		else: b=m
	stop=(a+b)*.5
	drag=1.36+stress*3.29+pinch*4.48
	reset()

func reset():
	angle=initial.y
	yaw=initial.x
	speed=kick.y
	spin=kick.x if initial.y>.101 else .0
	tick=0
	stamp=.0
	contact=0
	hit_speed=.0
	finished=initial.y<.018
	_pose()

func _pose():
	rack.pitch=angle
	rack.yaw=yaw
	rack.apply_pose()

func _step():
	tick+=1
	# Residual turn winds down independently of the folding joint.
	spin*=exp(-STEP*(6.1+drag*.59))
	if absf(spin)<.0006: spin=.0
	yaw+=STEP*spin
	if angle==stop and speed==.0:
		finished=spin==.0
		return
	var weight=Basis(Vector3.UP,-yaw)*(-up)
	var lever=Basis(Vector3.RIGHT,angle)*heavy
	var torque=lever.cross(weight).x
	var friction=drag*speed*(1.+.39*absf(speed))
	speed+=STEP*(torque*6.42/maxf(1.07,lever.length_squared())-friction)
	angle+=STEP*speed
	if angle>.503:
		angle=.503
		speed=minf(.0,-.14*speed)
	if angle<=stop:
		# Inelastic contact against the trapped length. The first
		# impact rattles the load, later taps shed most of what remains.
		if not contact: hit_speed=absf(speed)
		contact+=1
		angle=stop
		speed=absf(speed)*clampf(.318-drag*.014-.053*contact,.056,.26)
		if speed<.041 or contact==4: speed=.0
	if tick==LIMIT:
		angle=stop
		finished=true

func _contact_point():
	return rack.tube.to_global(rack.tip_eye)

func advance(delta:float):
	if delta<=.0 or finished: return
	stamp=minf(stamp+delta,LIMIT*STEP)
	var last=mini(LIMIT,floori(stamp/STEP+.0001))
	var was=tick
	var count=contact
	while tick<last and not finished: _step()
	_pose()
	if delta>.5: return
	if was<4 and tick>=4: pile.shifted.emit(rack.tube.to_global(heavy+rack.hinge),0)
	if not count and contact and hit_speed>.041:
		pile.jammed.emit(_contact_point(),clampf(hit_speed,.0,1.))
