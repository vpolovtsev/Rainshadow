extends RefCounted
# [FICTIONAL] Compare the same field actors at a known blink phase,
# keeping the group clock and the private camera independent.
var rig
var game
var s
var a
var base_phase

func _phase(value:float):
	a.sync_performance(value/(.83+1.8*a.idle_rate)-game._elapsed)

func _frame(label:String,turn:float,slope:float,range_m:float,phase=0.19):
	s.theta=turn
	s.zoom=range_m/.942
	game.camera.elevation=slope
	s._reframe=true
	game.camera.cut()
	_phase(phase)
	await rig.draw(7)
	await rig.shot(label)
	rig.check(game.camera.global_transform.is_finite() and game.camera.range_m>=.322,"Safe eye camera at "+label)

func _take():
	# Keep each section continuous. At the cuts change formation and
	# subject using the regular study keys.
	await rig.key(KEY_SPACE)
	_phase(4.98)
	await rig.draw(4)
	await rig.shot("still")
	await rig._clip("blink",78)
	await rig.key(KEY_M)
	await rig.key(KEY_M)
	await rig.key(KEY_R)
	s.theta=.22
	s.zoom=.717
	s._reframe=true
	await rig.draw(12)
	await rig._clip("passing",72)
	await rig.key(KEY_M)
	s.theta=.794
	s.zoom=1.
	s._reframe=true
	await rig.draw(11)
	await rig._clip("run",54)
	await rig.key(KEY_M)
	await rig.key(KEY_C)
	await rig.key(KEY_3)
	await rig.key(KEY_C)
	s.theta=1.19
	s.zoom=.569
	s._reframe=true
	await rig.draw(28)
	await rig._clip("side",66)
	rig.check(s.member_index==0 and not s.pack_mode and s.stride_mode==3,"Final person is standing")

func _stills():
	var held=[s.stream,game._elapsed,a.global_transform,a.eye_line()]
	await _frame("portrait",.448,.037,.942)
	await _frame("look",.615,.038,.517)
	await _frame("lashes",.633,.005,.346)
	await _frame("corner",.032,.051,.361)
	await _frame("profile",1.619,-.036,.38)
	await _frame("brow",.868,.202,.453)
	await _frame("jaw",.191,-.119,.637)
	await _frame("glance",.633,.005,.346,.536)
	await _frame("away",.633,.005,.346,6.19)
	for frame in [["lower",.039],["seal",.078],["open",.138]]:
		await _frame(frame[0],.633,.005,.346,5.93+frame[1])
	await _frame("edge",.032,.051,.361,6.009)
	await _frame("rise",.868,.136,.481,6.073)
	rig.check(held==[s.stream,game._elapsed,a.global_transform,a.eye_line()],"The contact study holds the subject and camera clock")
	a.sync_performance(base_phase)
	await _frame("around",3.67,.17,.339)
	rig.check(game.camera.range_m>.568,"Orbit clears the long side")
	a.sync_performance(base_phase)
	for i in 4:
		if i:
			await rig.key(KEY_1+i)
			await rig.key(KEY_C)
		for m in 5:
			a=s.model.members[m]
			var lens=a.body.get_parent().find_child("Shades",true,false)
			var shade=int(a.body.material_override.get_shader_parameter("portrait"))
			rig.record("CAST %d %d %d glasses=%d"%[i,m,shade,int(lens!=null)])
			if not lens:
				base_phase=a.offset_time
				await _frame("cast%d%d"%[i,m],.292+.143*m,.048,.794)
				a.sync_performance(base_phase)
			if m<4: await rig.key(KEY_R)
		rig.check(s.member_index==4,"Cycle through faces on wardrobe "+str(i))
	await rig.key(KEY_C)
	rig.check(s.member_index<0 and game.camera.follow_min>1.6,"The portrait key restores the group camera")

func run(inspection):
	rig=inspection
	game=rig.game
	await rig.choose("Unit viewer")
	await rig.draw(12)
	s=game.studies
	for i in 3:
		if game.gfx.optics==0: break
		await rig.key(KEY_O)
	for i in 3: await rig.key(KEY_M)
	await rig.key(KEY_C)
	await rig.draw(36)
	a=s.model.members[0]
	base_phase=a.offset_time
	rig.check(s.member_index==0 and a.rucksack and s.stride_mode==3,"Held portrait in the walking section")
	await rig.key(KEY_F3)
	for i in 9: await rig.click(rig.size*.5,MOUSE_BUTTON_WHEEL_UP)
	await rig.draw(11)
	rig.check(game.camera.range_m<.334,"Full zoom follows the eye line")
	await rig.key(KEY_SPACE)
	if "--motion" in rig.args: await _take()
	else: await _stills()
	await rig.key(KEY_ESCAPE)
	rig.check(game.mode=="brief" and game.sim.time==0.,"Portraits leave deployment untouched")
