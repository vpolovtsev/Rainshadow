extends RefCounted
# [FICTIONAL] Three perspectives on a jet. Pitch follows relative motion
# of the active lens so tracking the pilot does not sound like a flyby.
var previous_range=-1.
var inside=.0
var shift=.0
var style:int


func start(mix,v,side:int,p:Vector3):
	style=side
	v.phase=lerpf(1.,v.phase,.267)
	mix._place(v.motor,mix.clips["reheat%d"%side],p,57.,-60.,v.phase,true)
	mix._place(v.ground,mix.clips.bypass1 if side==3 else mix.clips.bypass0,p,47.,-60.,v.phase,true)
	return self


func cockpit(craft,eye:Vector3):
	var near=10.
	for pilot in craft.pilots:
		var visor=pilot.hips+Vector3(.0,.628,-.137)*pilot.size
		near=minf(near,craft.body.to_global(visor).distance_to(eye))
	return 1.-smoothstep(.53,1.43,near)


func update(mix,v,craft,eye:Vector3,dt:float):
	var body=craft.body
	var engine:Vector4=craft.jet.engine
	var p=body.global_position
	var distance=p.distance_to(eye)
	var closing=.0
	if previous_range>=.0 and dt>.00001:
		closing=(previous_range-distance)/dt
		# Ignore cuts between lenses and large jumps in replay time.
		if absf(closing)>124.: closing=.0
	previous_range=distance
	var ease=1.-exp(-dt*15.3)
	var power=clampf(craft.spool,.0,1.)
	shift=lerpf(shift,clampf(closing/343.,-.163,.174),ease)
	var aft=body.global_basis.z
	var aspect=smoothstep(-.913,.717,aft.dot(p.direction_to(eye)))
	v.motor.global_position=body.to_global(Vector3(.0,engine.y,engine.w-.326))
	v.ground.global_position=p-aft*[2.449,3.04,2.378,3.831][style]
	v.motor.pitch_scale=lerpf(v.motor.pitch_scale,v.phase*(.823+.234*power+shift),ease)
	var note=[1.074,.924,.849,1.][style]
	v.ground.pitch_scale=lerpf(v.ground.pitch_scale,v.phase*note*(.743+.299*power+shift),ease)
	var target=cockpit(craft,eye) if distance<12. else .0
	inside=lerpf(inside,target,1.-exp(-dt*28.76))
	# The cabin recording is only decoded for close views. In ordinary
	# play the eight pooled slots never need a third jet sound.
	if inside>.001:
		if not v.intake: v.intake=mix._local("Motion")
		if not v.intake.playing:
			var loop=mix.clips.canopy0 if style in [0,3] else mix.clips.canopy1
			mix._place(v.intake,loop,eye,8.,-60.,1.,true)
			v.intake.panning_strength=.0
		v.intake.global_position=eye
		v.intake.pitch_scale=[.974,1.103,.966,.86][style]+.063*power
		mix._volume(v.intake,-3.22+linear_to_db(maxf(.00001,v.gain*inside)))
	elif v.intake and v.intake.playing:
		v.intake.stop()
	var near=1.-smoothstep(32.,146.,distance)
	mix.nearest=maxf(mix.nearest,v.gain*near)
	var db=linear_to_db(maxf(.00001,v.gain))
	var roar=db-8.28+power*7.86+near*1.38+4.3*aspect-19.6*inside
	var hiss=db-6.89+power*3.14+near*1.07-8.39*aspect-17.8*inside
	mix._volume(v.motor,roar)
	mix._volume(v.ground,hiss)
