extends "res://code/column/rack_loss.gd"
# [FICTIONAL] Gravity at a patrol roof pivot. Preserve the last rotation,
# carry the free motion into the stop and let the loaded arm rattle once
# against the hull. Inherit the fixed clock and sound gate of the truck.
var rest=.0
var setback=.0
var return_time=.074
var spring=.0
var braking=.0
var last_floor=.0

func capture(unit):
	rack=unit.mount
	pile=unit.scatter
	initial=Vector2(rack.yaw,rack.pitch)
	setback=rack.recoil
	var paint=unit.get_meta(&"surface_wear",{})
	var hit:Vector3=paint.get("local",rack.hinge)
	var group=paint.get("group",0)
	if group>0: hit=rack.local_pose(group)*hit
	var arm=(rack.end-rack.hinge)
	heavy=.483*arm
	var local=Basis(Vector3.UP,-rack.yaw)*(hit-rack.ring)
	var exposed=group in [rack.UPPER,rack.TUBE]
	var bias=.5+.5*sin(.831*unit.unit_id+hit.dot(Vector3(4.77,.711,-2.391)))
	var twist=clampf(local.x,-1.,1.)*(.52 if exposed else .211)
	var surge=clampf(.053*unit.tyres.drift,-.276,.286)
	kick.x=rack.speed*.793+twist
	kick.y=rack.lift*.82+surge+.184*bias+3.71*setback
	var house=rack.design.subject%10
	braking=[4.06,5.319,3.043,3.551][house]+.833*bias
	drag=[2.107,2.834,1.336,1.735][house]+.472*bias
	spring=.139+.161*bias
	return_time=.056+setback*.89
	rest=[-.358,-.294,-.324,-.366][house]+.082*bias
	if exposed: rest-=.041
	reset()

func reset():
	super.reset()
	finished=false
	spin=kick.x
	last_floor=_limit()
	stop=last_floor
	_pose()

func _limit() -> float:
	# The straps are just giving way in the first frames. Once the
	# packs tumble clear the barrel can settle onto the actual deck.
	var roof=rack.clearance(yaw)
	var until_clear=1.-smoothstep(.041,.231,tick*STEP)
	return maxf(rest,lerpf(roof.x,roof.y,until_clear))

func _pose():
	rack.recoil=setback*(1.-smoothstep(.0,return_time,STEP*tick))
	super._pose()

func _step():
	tick+=1
	spin*=exp(-STEP*braking)
	if absf(spin)<.00085: spin=.0
	yaw+=STEP*spin
	stop=_limit()
	if angle==last_floor and speed==.0 and stop==last_floor:
		finished=spin==.0 and tick>30
		return
	var weight=Basis(Vector3.UP,-yaw)*(-up)
	var lever=Basis(Vector3.RIGHT,angle)*heavy
	var torque=lever.cross(weight).x
	var tip=torque*7.734/maxf(.264,lever.length_squared())
	speed+=STEP*(tip-drag*speed*(1.+.18*absf(speed)))
	angle+=STEP*speed
	if angle>.365:
		angle=.365
		speed=-.1*absf(speed)
	if angle<=stop:
		var closing=maxf(.0,(stop-last_floor)/STEP-speed)
		if not contact: hit_speed=closing
		contact+=1
		angle=stop
		speed=minf(1.16,closing*spring)
		if speed<.073 or contact>3: speed=.0
	last_floor=stop
	if tick>=LIMIT:
		angle=stop
		finished=true

func _contact_point():
	return rack.tube.to_global(rack.end if stop>rest else rack.hinge)
