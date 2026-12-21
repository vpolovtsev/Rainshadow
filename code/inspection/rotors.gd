extends "res://code/inspection/carriers.gd"
# [FICTIONAL] Compare rotary-wing artwork at the same starting course,
# time, orbit, camera range and focal length as the earlier player.

func _pairs():
	for side in 4:
		await rig.key(KEY_1+side)
		var key=80+side
		rig.check(v.playback==0 and v.shell==8 and v.faction==side and v.model.rotary,"Flight study %d"%key)
		var reach=[32.76,31.136,37.038,31.702][side]
		await _show("%d-nose"%key,.666,reach*.928,.105)
		await _show("%d-profile"%key,-.504,reach,.034)
		await _show("%d-aft"%key,-2.814,reach,.177)
		await _show("%d-plan"%key,-.771,reach*1.135,.782)
		await _show("%d-low"%key,1.613,reach*.896,-.166)

func _seats():
	for side in 4:
		await rig.key(KEY_1+side)
		var key=80+side
		rig.check(v.playback==0 and v.model.pilots.size()==2,"Occupants %d"%key)
		for i in 8:
			var input=KEY_W if i==0 else (KEY_L if i==2 else (KEY_Y if i==6 else KEY_R))
			await rig.key(input)
			await rig.draw(11)
			rig.check(v.aviation==i+1 and rig.game.camera.near<.04,"Lens %d-%d"%[key,i])
			await rig.shot("%d-seat%d"%[key,i+1])
		await rig.key(KEY_Y)
		await rig.draw(5)
		rig.check(v.aviation==0 and v.model.pilots.size()==2,"Leave aircraft detail %d"%key)

func _lift():
	if v.clean: await rig.key(KEY_F3)
	await rig.key(KEY_V)
	for side in 4:
		await rig.key(KEY_1+side)
		var key=80+side
		var air=v.model
		rig.check(v.lifting and v.playback==0 and air.rehearsal and air.spool<.001 and air.main.arc==.0,"Park %d"%key)
		var range_m=[29.6,27.97,32.14,29.26][side]
		if not side:
			await _show("80-lift-menu",.712,range_m,.116)
			await rig.key(KEY_F3)
		await _show("%d-park"%key,-.367,range_m,.068)
		await _show("%d-idle"%key,1.206,range_m*1.14,.416)
		await rig.key(KEY_C)
		rig.check(v.aviation==9 and v.faction==side,"Low tripod %d"%key)
		await rig.draw(11)
		await rig.shot("%d-ground"%key)
		await rig.key(KEY_R)
		rig.check(v.aviation==10,"Raised tripod %d"%key)
		await rig.draw(11)
		await rig.shot("%d-high"%key)
		await rig.key(KEY_C)
		await rig.key(KEY_Y)
		await rig.draw(12)
		await rig.shot("%d-hub"%key)
		await rig.key(KEY_R)
		await rig.draw(12)
		await rig.shot("%d-fin"%key)
		await rig.key(KEY_Y)
		var sod=rig.game.atmos.effects.press
		rig.check(sod.wake[0].w==.0,"Cold grass %d"%key)
		await rig.key(KEY_SPACE)
		await rig.draw(14)
		rig.check(v.playback==2 and v.stream>.21,"Cold clock advances %d"%key)
		# Seek on the same lift curve and let the sprung body and camera
		# settle on their ordinary frame updates after each cut.
		v.stream=3.83
		await rig.draw(21)
		rig.check(air.spool>.31 and air.spool<.89 and air.main.flex.x<.0,"Weight on wheels %d"%key)
		await rig.shot("%d-rolling"%key)
		v.stream=8.784
		v.theta=.711
		v.zoom=range_m*.946/v._framing_range()
		rig.game.camera.elevation=.018
		rig.game.camera.cut()
		await rig.draw(34)
		rig.check(air.spool>.97 and air.main.flex.x>.0 and air.rehearsal.rise>1.,"Lifting %d"%key)
		await rig.key(KEY_SPACE)
		await rig.draw(12)
		rig.check(sod.wake[0].w>.215 and sod.wake[0].z>6.,"Rotor wash below rising cabin %d"%key)
		await rig.shot("%d-lift"%key)
		await rig.key(KEY_C)
		var eye=rig.game.camera.global_position
		await rig.draw(12)
		await rig.shot("%d-eye"%key)
		await rig.key(KEY_C)
		await rig.key(KEY_L)
		for i in 3: await rig.key(KEY_R)
		await rig.draw(14)
		await rig.shot("%d-hands"%key)
		await rig.key(KEY_L)
		await rig.key(KEY_SPACE)
		v.stream=32.531
		await rig.draw(71)
		await rig.key(KEY_SPACE)
		await rig.draw(8)
		rig.check(air.rehearsal.rise<.001 and air.spool>.65,"Return to pad %d"%key)
		await rig.shot("%d-down"%key)
		await rig.key(KEY_C)
		rig.check(rig.game.camera.global_position.distance_to(eye)<.001,"Fixed tripod through round trip %d"%key)
		await rig.key(KEY_C)
	await rig.key(KEY_V)
	rig.check(not v.lifting and not v.model.rehearsal and v.model.spool>.79,"Leave startup")

# [FICTIONAL] Record continuous action between cuts. A negative start
# selects the fast fly-past route in place of the cold-start circuit.
func _point(p:Vector3,point:int):
	if point in [3,4,5,6]:
		v.seat_turn=Vector2(p.x,p.z)
		v.seat_zoom=p.y
	else:
		v.theta=p.x
		v.zoom=p.y
		rig.game.camera.elevation=p.z


func _flight(tag:String,n:int,side:int,hour:float,point:int,start:float,a:Vector3,b:Vector3):
	await rig.key(KEY_1+side)
	if v.lifting!=(start>=.0): await rig.key(KEY_V)
	if point:
		var station=v.Tandem.GROUP[point]
		await rig.key({1:KEY_W,3:KEY_L,7:KEY_Y,9:KEY_C}[station])
		for i in point-station: await rig.key(KEY_R)
	rig.game.set_hour(hour)
	_point(a,point)
	v.stream=absf(start)-16./30.
	if start<.0: v.actor.travel=v.stream*v.actor.pace
	rig.game.camera.cut()
	v._reframe=true
	v._rate(2)
	await rig.draw(16)
	var sheet="--montage" in rig.args
	var dir=rig.base.path_join(tag)
	if not (rig.logic_only or sheet): DirAccess.make_dir_recursive_absolute(dir)
	var ok=true
	var first=Engine.get_frames_drawn()
	var t=v.stream
	for i in n:
		var f=float(i)/(n-1)
		_point(a.lerp(b,lerpf(f,smoothstep(.0,1.,f),.637)),point)
		await rig.draw()
		if sheet:
			if i in [0,n/2,n-1]: await rig.shot("%s-%d"%[tag,i])
		elif not rig.logic_only:
			var frame=rig.viewport.get_texture().get_image()
			ok=ok and frame.save_jpg(dir.path_join("%04d.jpg"%i),.973)==OK
	v._rate(0)
	var age=v.stream-t
	var mix=rig.game.atmos.mix
	rig.record("TAKE %s engine frames %d..%d / clock %.4f"%[tag,first,Engine.get_frames_drawn(),age])
	rig.check(ok and v.aviation==point and v.faction==side and (sheet or absf(age-n/30.)<.001),
		"Captured unbroken take "+tag)
	rig.check(mix.engines.any(func(o): return o.id==v.actor.id and o.motor.stream==mix.clips[("blade%d" if v.shell==8 else "reheat%d")%side]),
		"Aircraft layer "+tag)
	await rig.draw(3)


func _motion():
	await _flight("clutch",96,0,9.27,7,1.12,Vector3(-0.456,1.123,0.182),Vector3(0.091,1.012,0.098))
	await _flight("power",68,0,9.27,6,4.321,Vector3(0.036,0.962,0.003),Vector3(-0.047,1.05,0.063))
	await _flight("lift",142,0,9.27,9,6.591,Vector3(-0.343,1.096,-0.068),Vector3(-0.343,1.096,-0.068))
	await _flight("chin",70,0,9.27,2,11.277,Vector3(-0.317,1.207,0.037),Vector3(0.277,0.978,-0.056))
	await _flight("sweep",103,1,14.71,0,15.25,Vector3(1.312,1.03,0.089),Vector3(0.117,0.717,0.313))
	await _flight("watch",66,1,14.71,3,18.681,Vector3(-0.044,1.018,-0.033),Vector3(0.047,1.049,0.013))
	await _flight("turn",101,1,14.71,10,20.881,Vector3(0.234,0.861,0.148),Vector3(0.234,0.891,0.148))
	await _flight("wing",110,2,11.23,0,12.29,Vector3(-0.533,0.793,-0.046),Vector3(-1.307,1.035,0.192))
	await _flight("observer",67,2,11.23,4,15.956,Vector3(-0.023,0.998,-0.01),Vector3(0.072,1.018,0.02))
	await _flight("pass",131,2,11.23,9,-16.54,Vector3(-0.073,1.075,0.018),Vector3(-0.073,1.15,0.018))
	await _flight("skid",96,3,17.11,0,27.982,Vector3(0.521,0.81,0.424),Vector3(1.142,0.762,0.164))
	await _flight("earth",111,3,17.11,9,31.183,Vector3(0.088,1.041,-0.043),Vector3(0.088,1.059,-0.043))
	await _flight("stop",106,3,17.11,10,41.598,Vector3(-1.224,1.023,0.184),Vector3(-1.224,1.09,0.184))


func run(test):
	rig=test
	await rig.choose("Unit viewer")
	await rig.draw(9)
	v=rig.game.studies
	if not v:
		rig.check(false,"Enter aircraft viewer")
		return
	for i in 8: await rig.key(KEY_RIGHT)
	if not v.clean: await rig.key(KEY_F3)
	await rig.key(KEY_SPACE)
	if rig.game.gfx.night_vision: await rig.key(KEY_F7)
	if "--motion" in rig.args: await _motion()
	elif "--lift" in rig.args: await _lift()
	elif "--pair" in rig.args: await _pairs()
	else: await _seats()
	await rig.key(KEY_ESCAPE)
	await rig.draw(5)
