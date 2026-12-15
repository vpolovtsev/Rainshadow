extends RefCounted
# [FICTIONAL] Use the field study controls and the same walking performers
# that appear in the match. Held views keep the actual pose and its springs.
var rig
var s
var game

func _view(turn:float,slope:float,scale:float,label:String):
	s.theta=.448-PI+turn
	s.zoom=scale
	game.camera.elevation=slope
	game.camera.cut()
	s._reframe=true
	await rig.draw(11)
	await rig.shot(label)

func _film():
	await rig.key(KEY_F3)
	await rig.key(KEY_M)
	await rig.key(KEY_G)
	await rig.draw(26)
	await rig.key(KEY_R)
	await rig.draw(15)
	await rig.shot("still")
	await rig._clip("walk",72)
	await rig.key(KEY_M)
	await rig._clip("run",72)
	await rig.key(KEY_M)
	await rig._clip("rest",60)
	await rig.key(KEY_3)
	await rig.key(KEY_RIGHT)
	await rig.key(KEY_G)
	await rig.key(KEY_R)
	await rig.key(KEY_M)
	await rig.key(KEY_M)
	s.theta=.448-PI+.603
	s.zoom=1.09
	s._reframe=true
	await rig.draw(15)
	await rig._clip("turn",90)
	rig.check(s.pack_mode and s.member_index==1 and s.stride_mode==1,"The turn follows the second large pack")

func _stills():
	await rig.key(KEY_M)
	await rig.draw(21)
	var outside=Vector3(s.theta,s.zoom,game.camera.elevation)
	await rig.click(s.pack_key.get_global_rect().get_center())
	await rig.draw(14)
	rig.check(s.member_index==0 and s.pack_mode and s.pack_key.caption=="Group","Pack button selects the first person")
	await rig.shot("control")
	await rig.key(KEY_SPACE)
	await rig.key(KEY_F3)
	var wearer=s.model.members[0]
	var held=[wearer.global_transform,wearer.swing,wearer.pack_focus(),s.stream]
	rig.check(wearer.load_size==0 and wearer.rucksack.visible,"The short pack has a live shoulder joint")
	await rig.shot("day")
	await _view(.77,.167,.904,"pocket")
	await _view(.26,.04,.506,"stitch")
	await rig.key(KEY_C)
	rig.check(not s.pack_mode and s.member_index==0 and s.portrait_key.caption=="Group","Portrait selects the same person")
	await rig.shot("face")
	await rig.key(KEY_G)
	await rig.draw(4)
	rig.check(s.pack_mode and held==[wearer.global_transform,wearer.swing,wearer.pack_focus(),s.stream],"Switching lenses holds the pose and loose ends")
	await rig.key(KEY_R)
	await rig.draw(7)
	var next=s.model.members[1]
	rig.check(s.member_index==1 and s.pack_mode and next.load_size==1 and
			next.visible and not wearer.visible,"Next keeps the pack lens and selects the second carrier")
	await rig.shot("haul")
	await _view(.933,.292,.92,"roll")
	await _view(1.167,.418,.607,"return")
	var orbit=Vector3(s.theta,s.zoom,game.camera.elevation)
	await rig.key(KEY_R)
	rig.check(s.member_index==2 and s.pack_mode and orbit.is_equal_approx(Vector3(s.theta,s.zoom,game.camera.elevation)),"Next preserves a custom rear angle")
	await rig.key(KEY_G)
	rig.check(s.member_index<0 and not s.pack_mode and outside.is_equal_approx(Vector3(s.theta,s.zoom,game.camera.elevation)),"A second G restores the group camera")
	await rig.key(KEY_SPACE)
	await rig.key(KEY_G)
	await rig.key(KEY_R)
	await rig.key(KEY_M)
	await rig.draw(26)
	var first=next.swing
	await rig.draw(4)
	rig.check(s.stride_mode==2 and next.swing!=first and next.swing.is_finite(),"Running moves the tabs")
	await rig.shot("run")
	await rig.key(KEY_M)
	await rig.draw(55)
	rig.check(s.stride_mode==3 and s.actor.vel.length()<.01,"Come to rest without leaving the pack lens")
	await rig.shot("rest")
	await rig.key(KEY_RIGHT)
	rig.check(not s.pack_mode and s.member_index<0,"Changing the section clears the close lens")
	for i in 4:
		await rig.key(KEY_1+i)
		await rig.key(KEY_G)
		await rig.key(KEY_R)
		await rig.draw(10)
		rig.check(s.pack_mode and s.model.members[1].load_size==2,"Third size on wardrobe %d"%(i+1))
		await _view([.046,.638,-.36,.508][i],[.18,.26,.29,.105][i],1.113,"long%d"%i)
		if i==0: await _view(-.63,.048,.581,"slider")
		if i==1: await _view(1.31,.352,.813,"lash")
		if i==2: await _view(.028,.32,.641,"straps")
		if i==3: await _view(.897,.157,.726,"piping")
		await rig.key(KEY_G)
	s.theta=PI-.246
	s.zoom=.764
	s._reframe=true
	await rig.draw(15)
	await rig.shot("group")
	await rig.key(KEY_RIGHT)
	await rig.key(KEY_G)
	rig.check(s.shell>=2 and not s.pack_key.visible and not s.pack_mode,"No pack control on the vehicle page")
	await rig.key(KEY_F3)

func run(inspection):
	rig=inspection
	game=rig.game
	await rig.choose("Unit viewer")
	await rig.draw(12)
	s=game.studies
	rig.check(s and s.shell<2 and s.pack_key.visible,"Foot group has a pack control")
	if not s: return
	for i in 3:
		if game.gfx.optics==0: break
		await rig.key(KEY_O)
	if "--motion" in rig.args: await _film()
	else: await _stills()
	await rig.key(KEY_ESCAPE)
	rig.check(game.mode=="brief" and game.sim.time==0.,"Return to the untouched deployment")
