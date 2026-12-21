extends "res://code/inspection/rotors.gd"
# [FICTIONAL] Compare fixed-wing artwork at the same starting course,
# time, orbit, camera range and focal length as the earlier player.

func _pairs():
	for side in 4:
		await rig.key(KEY_1+side)
		var key=70+side
		rig.check(v.playback==0 and v.shell==7 and v.faction==side and not v.model.rotary,"Flight study %d"%key)
		var reach=[30.25,32.80,40.46,35.28][side]
		await _show("%d-nose"%key,.666,reach*.928,.105)
		await _show("%d-profile"%key,-.504,reach,.034)
		await _show("%d-aft"%key,-2.814,reach,.177)
		await _show("%d-plan"%key,-.771,reach*1.135,.782)
		await _show("%d-low"%key,1.613,reach*.896,-.166)

func _seats():
	if "--bank" in rig.args: await rig.key(KEY_V)
	for side in 4:
		await rig.key(KEY_1+side)
		var key=70+side
		rig.check(v.playback==0 and v.model.pilots.size()==(2 if side==3 else 1),"Occupants %d"%key)
		if "--bank" in rig.args:
			v.stream=[4.131,6.154,11.037,16.614][side]
			v._rate(2)
			await rig.draw(21)
			v._rate(0)
		for i in 10:
			var input=KEY_W if i==0 else (KEY_L if i==2 else (KEY_Y if i==6 else (KEY_C if i==8 else KEY_R)))
			await rig.key(input)
			await rig.draw(11)
			rig.check(v.aviation==i+1 and rig.game.camera.near<.04,"Lens %d-%d"%[key,i])
			await rig.shot("%d-seat%d"%[key,i+1])
		await rig.key(KEY_C)
		await rig.draw(5)
		rig.check(v.aviation==0 and v.model.pilots.size()==(2 if side==3 else 1),"Leave aircraft detail %d"%key)

func _crossing():
	await rig.key(KEY_V)
	for side in 4:
		await rig.key(KEY_1+side)
		var key=70+side
		if side==0:
			await rig.key(KEY_F3)
			await rig.draw(8)
			await rig.shot("70-menu")
			await rig.key(KEY_F3)
		rig.check(v.lifting and v.model.jet.course!=null,"Low pass %d"%key)
		if not v.model.jet.course: return
		rig.game.set_hour([10.24,14.316,16.424,9.136][side])
		v.stream=2.317
		v._rate(2)
		await rig.key(KEY_C)
		await rig.draw(15)
		await rig.shot("%d-arrive"%key)
		await rig.draw(17)
		await rig.shot("%d-overhead"%key)
		await rig.key(KEY_C)
		await rig.key(KEY_Y)
		await rig.draw(28)
		await rig.shot("%d-open"%key)
		await rig.key(KEY_R)
		await rig.draw(19)
		rig.check(v.model.jet.demand.w>.28,"Braking %d"%key)
		await rig.shot("%d-hinge"%key)
		await rig.key(KEY_Y)
		v.stream=5.97
		v.theta=-.689
		v.zoom=[.814,.841,.943,.832][side]
		rig.game.camera.elevation=.18
		rig.game.camera.cut()
		await rig.draw(21)
		await rig.shot("%d-lean"%key)
		v.stream=12.633
		await rig.key(KEY_Y)
		v.theta=.073
		await rig.draw(34)
		await rig.shot("%d-heat"%key)
		rig.check(v.model.jet.power>.81,"Reheat %d"%key)
		await rig.key(KEY_Y)
		await rig.key(KEY_W)
		await rig.draw(18)
		await rig.shot("%d-bow"%key)
		await rig.key(KEY_L)
		v.stream=16.12
		await rig.draw(25)
		await rig.shot("%d-sight"%key)
		rig.check(v.model.jet.focus<-.481 and v.model.body.rotation.z<-.35,"Look into bend %d"%key)
		await rig.key(KEY_L)
		await rig.key(KEY_SPACE)
		await rig.draw(3)
		rig.check(v.playback==0,"Pause before the next pass")
	await rig.key(KEY_V)
	rig.check(not v.lifting and not v.model.jet.course,"Leave pass")

func _motion():
	await _flight("approach",145,0,10.21,9,1.695,Vector3(0,1.135,0.063),Vector3(0,1.071,0.063))
	await _flight("viper",71,0,10.21,3,5.952,Vector3(-0.079,1.036,-0.003),Vector3(0.048,0.977,0.051))
	await _flight("ladder",83,0,10.21,6,12.781,Vector3(0,1,0),Vector3(0.042,1.087,0.019))
	await _flight("bank",102,0,10.21,0,15.521,Vector3(-0.573,0.939,0.064),Vector3(-1.41,0.988,0.642))
	await _flight("delta",108,1,14.027,0,1.479,Vector3(-0.348,0.813,0.36),Vector3(-1.334,0.917,0.689))
	await _flight("inside",65,1,14.027,5,3.092,Vector3(0.078,1.068,-0.086),Vector3(-0.112,1.032,0.048))
	await _flight("canard",65,1,14.027,1,4.968,Vector3(-0.161,1.249,0.061),Vector3(0.182,1.381,-0.152))
	await _flight("cross",103,1,14.027,10,13.018,Vector3(0.138,0.967,0.113),Vector3(0.138,1.043,0.113))
	await _flight("flanker",100,2,16.263,0,10.379,Vector3(0.342,1.07,-0.112),Vector3(-0.741,1.047,0.118))
	await _flight("reheat",81,2,16.263,7,12.172,Vector3(-0.273,1.261,-0.123),Vector3(0.224,0.998,0.085))
	await _flight("turn",73,2,16.263,4,14.812,Vector3(-0.041,0.976,0.01),Vector3(0.073,1.188,-0.021))
	await _flight("brake",77,2,16.263,8,16.371,Vector3(-0.112,1.201,0.002),Vector3(0.308,1.386,0.114))
	await _flight("phantom",104,3,8.846,0,20.681,Vector3(-1.687,1.107,0.284),Vector3(-0.347,0.986,0.531))
	await _flight("backseat",68,3,8.846,2,23.542,Vector3(-0.091,0.911,0.047),Vector3(0.233,1.236,-0.011))
	await _flight("driver",70,3,8.846,3,1.28,Vector3(0.092,1.037,0.023),Vector3(-0.026,0.984,-0.034))
	await _flight("departure",141,3,8.846,10,1.813,Vector3(0,1.008,0.181),Vector3(0,0.936,0.181))


func run(test):
	rig=test
	await rig.choose("Unit viewer")
	await rig.draw(9)
	v=rig.game.studies
	if not v:
		rig.check(false,"Enter aircraft viewer")
		return
	for i in 7: await rig.key(KEY_RIGHT)
	if not v.clean: await rig.key(KEY_F3)
	await rig.key(KEY_SPACE)
	if rig.game.gfx.night_vision: await rig.key(KEY_F7)
	if "--motion" in rig.args: await _motion()
	elif "--pass" in rig.args: await _crossing()
	elif "--seats" in rig.args: await _seats()
	else: await _pairs()
	await rig.key(KEY_ESCAPE)
	await rig.draw(5)
