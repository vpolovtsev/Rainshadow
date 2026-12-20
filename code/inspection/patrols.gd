extends "res://code/inspection/carriers.gd"
# [FICTIONAL] Matched framing of the four patrol cars in the F4 scene.
func _pairs():
	for side in 4:
		await rig.key(KEY_1+side)
		var key=130+side
		rig.check(v.playback==0 and v.actor.design==13 and v.faction==side,"Patrol body %d"%key)
		var distance=[11.77,11.91,12.408,12.921][side]
		await _show("%d-front"%key,1.59,distance,.184)
		await _show("%d-back"%key,-1.492,distance*1.024,.283)
		await _show("%d-line"%key,-.824,distance,.125)
		await _show("%d-top"%key,-1.259,distance*1.193,.746)

# [FICTIONAL] Check both views of the turning roof while a live car
# is in motion. Rejoin glass, tyres and the damaged version at rest.
func _details():
	for side in 4:
		var key=130+side
		await rig.key(KEY_1+side)
		if not v.firing: await rig.key(KEY_V)
		rig.game.set_hour([13.36,10.27,15.79,14.35][side])
		await _angle(.31,v._framing_range(),.195)
		await _advance(1.495)
		var mount=v.model.mount
		rig.check(mount.released==1 and mount.recoil>.0,"First recoil %d"%key)
		await _show("%d-first"%key,.62 if side%2==0 else -.62,v._framing_range()*.834,.081)
		await _advance(1.97)
		var kept=v.stream
		var orbit=Vector3(v.theta,v.zoom,rig.game.camera.elevation)
		rig.check(mount and mount.patrol and mount.released==3 and absf(mount.yaw)>.7,"Roof follows first cue %d"%key)
		await rig.key(KEY_H)
		rig.check(v.gun_view and v.firing and v.lamp_key.caption=="Whole" and v.stream==kept,"Follow roof %d"%key)
		await _show("%d-guard"%key,.478,3.557,.396)
		await _show("%d-face"%key,-1.02,3.744,.322)
		await _show("%d-near"%key,1.039,2.964,.44)
		await rig.key(KEY_H)
		rig.check(not v.gun_view and v.lamp_key.caption=="Roof" and v.lamp_key.hint=="H" and
			orbit.is_equal_approx(Vector3(v.theta,v.zoom,rig.game.camera.elevation)),"Restore patrol orbit %d"%key)
		await _show("%d-turn"%key,-.236,v._framing_range()*.959,.138)
		await rig.key(KEY_H)
		await rig.key(KEY_W)
		rig.check(v.windscreen and not v.gun_view,"Glass from roof %d"%key)
		await rig.key(KEY_W)
		await rig.key(KEY_H)
		await rig.key(KEY_Y)
		rig.check(v.tyre_view==0 and not v.gun_view,"Road wheel from roof %d"%key)
		await rig.key(KEY_Y)
		await _advance(4.066)
		rig.check(v.model.lookout!=null if side!=1 else v.model.lookout==null,"Crew poses on turn %d"%key)
		await rig.key(KEY_H)
		await rig.key(KEY_D)
		await rig._wait_for_panels(v.model,true)
		for j in 3: await rig.key(KEY_D)
		rig.check(v.wrecked and v.model.wrecked and v.model.tyres and not v.model.driver and
			not v.model.mount.demo and not v.gun_view,"Loss mid-turn %d"%key)
		await _show("%d-wreck"%key,1.684,v._framing_range()*.962,.27)
		var loss=v.model.rack_loss
		var lower=mount.tube.global_transform
		rig.check(loss.finished and loss.contact>0 and not v.model.lookout and not v.model.scatter.retained.is_empty(),
			"Roof has fallen and the crew has cleared %d"%key)
		await rig.key(KEY_R)
		rig.check(loss.tick==0 and not loss.finished and not lower.is_equal_approx(mount.tube.global_transform),
			"Rewind the roof without advancing %d"%key)
		v._rate(2)
		await rig.draw(10)
		v._rate(0)
		await _show("%d-loose"%key,-.794,v._framing_range()*1.135,.207)
		v._rate(2)
		await rig.draw(119)
		v._rate(0)
		rig.check(loss.finished and lower.is_equal_approx(mount.tube.global_transform) and
			v.model.scatter.finished and v.model.tyres.settled,"Wreck and replay agree %d"%key)
		await rig.key(KEY_C)
		await rig.draw(13)
		await rig.shot("%d-inside"%key)
		await rig.key(KEY_D)
		if v.firing: await rig.key(KEY_V)
		rig.check(not v.wrecked and not v.firing,"Restore patrol car %d"%key)

# [FICTIONAL] Keep the sound and shutter on the unscaled game clock.
# The final pass repeats the same player controls on a wet street.
func _film():
	await _take("trail",93,0,13.82,false,14,Vector3(1.196,1.127,.116),Vector3(1.893,.937,.061))
	await _take("scout",71,0,13.82,true,17,Vector3(.653,1.051,.376),Vector3(.266,1.13,.306),-2)
	await _take("hands",63,2,14.81,false,21,Vector3(.0,.984,.0),Vector3(-.107,.898,.037),-4)
	await _take("verge",83,2,14.81,false,84,Vector3(-1.596,.931,.189),Vector3(-2.173,1.211,.056))
	await _take("sweep",97,2,14.81,true,94,Vector3(.321,1.05,.183),Vector3(-.671,1.076,.107))
	await _take("optic",71,1,10.82,true,11,Vector3(.536,1.193,.388),Vector3(1.026,.873,.119),-2)
	await _take("strut",58,1,10.82,false,23,Vector3(-.369,1.001,.063),Vector3(.281,1.313,.174),1)
	await _take("broad",96,3,15.27,false,11,Vector3(-1.399,1.029,.187),Vector3(-.598,1.021,.142))
	await _take("shield",84,3,15.27,true,119,Vector3(-.36,1.267,.344),Vector3(.718,1.108,.273),-2)
	await _take("fall",110,3,15.27,true,121,Vector3(1.006,1.234,.185),Vector3(1.624,.991,.294),-5)

func _wet(film:bool):
	var game=rig.game
	var original=game.cfg.duplicate()
	game.cfg.region=2
	game.cfg.weather=2
	game.cfg.day_minutes=0
	await game._load_field(true)
	await rig.draw(6)
	await _enter()
	rig.check(game.sim.cfg.weather==2 and v.model.wipers,"Rain on the selected patrol")
	if film:
		await _take("wipers",63,0,14.67,false,31,Vector3(.04,1.348,.136),Vector3(-.193,1.126,.07),-7)
		await _take("storm",87,1,17.63,false,6,Vector3(1.634,.989,.09),Vector3(.973,1.227,.132))
		await _take("glow",75,0,20.13,false,27,Vector3(-.285,1.33,.138),Vector3(.21,1.114,.092),-8)
	else:
		for side in 4:
			await rig.key(KEY_1+side)
			var k=130+side
			game.set_hour([12.87,15.81,16.22,15.24][side])
			await _advance(.539)
			await _show("%d-wet"%k,1.276,v._framing_range()*.907,.049)
			await rig.key(KEY_W)
			await _show("%d-wiper"%k,.031,2.647,.174)
			await rig.key(KEY_W)
			game.set_hour(19.17)
			await _advance(.957)
			await _show("%d-evening"%k,-1.259,v._framing_range()*1.107,.049)
	await rig.key(KEY_ESCAPE)
	await rig.draw(4)
	game.cfg=original
	await game._load_field(true)
	await rig.draw(6)

func _enter():
	await rig.choose("Unit viewer")
	await rig.draw(9)
	v=rig.game.studies
	if not v:
		rig.check(false,"Open catalogue")
		return
	await rig.key(KEY_LEFT)
	await rig.key(KEY_LEFT)
	await rig.key(KEY_LEFT)
	if not rig.game.hidden: await rig.key(KEY_F3)
	await rig.key(KEY_SPACE)

func run(test):
	rig=test
	await _enter()
	if not v: return
	var nv=rig.game.gfx.night_vision
	if nv: await rig.key(KEY_F7)
	if "--motion" in rig.args: await _film()
	elif "--pair" in rig.args: await _pairs()
	else:
		if "--all" in rig.args: await _pairs()
		if "--detail" not in rig.args: await _cabins(130)
		if "--cabins" not in rig.args: await _details()
	if rig.game.gfx.night_vision!=nv: await rig.key(KEY_F7)
	await rig.key(KEY_ESCAPE)
	await rig.draw(5)
	if "--motion" in rig.args or "--all" in rig.args: await _wet("--motion" in rig.args)
