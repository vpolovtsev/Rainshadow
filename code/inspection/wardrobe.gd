extends RefCounted
# [FICTIONAL] Exercise both close views with live mouse events. The crop
# and bearing are independent of the held actor and the game clock.
var rig
var game
var s
var a

func _frame(label:String,turn:float,slope:float,range_m:float,x:float,y:float):
	s.theta=turn
	s.zoom=range_m/.942
	s.crop=Vector2(x,y)
	game.camera.elevation=slope
	s._reframe=true
	game.camera.cut()
	await rig.draw(6)
	await rig.shot(label)
	rig.check(game.camera.global_transform.is_finite() and game.camera.range_m>=.322,"Clear lens "+label)

func _drag(delta:Vector2):
	var start=rig.size*.5
	rig.point(start)
	rig.button(start,MOUSE_BUTTON_RIGHT,true)
	rig.point(start+delta,MOUSE_BUTTON_MASK_RIGHT)
	rig.button(start+delta,MOUSE_BUTTON_RIGHT,false)
	await rig.draw(4)

func _check_lens():
	var held=[game._elapsed,s.stream,a.eye_line(),a.global_transform,s.theta,s.zoom]
	var at=game.camera.global_position
	var scale=2.*game.camera.range_m*tan(deg_to_rad(.5*game.camera.fov))
	await _drag(rig.size.y*Vector2(.12,.08))
	rig.check(s.crop.distance_to(scale*Vector2(-.12,.08))<.00004,"Pan distance follows zoom and resolution")
	rig.check(held==[game._elapsed,s.stream,a.eye_line(),a.global_transform,s.theta,s.zoom] and at.distance_to(game.camera.global_position)>.004,"Panning only moves the lens")
	await rig.key(KEY_R)
	rig.check(s.member_index==1 and s.crop.length()>.004,"Next member keeps the offset")
	for i in 4: await rig.key(KEY_R)
	rig.check(s.member_index==0,"First member after a lap")
	await rig.click(rig.size*.5,MOUSE_BUTTON_RIGHT)
	await rig.draw(3)
	rig.check(s.crop==Vector2.ZERO and at.distance_to(game.camera.global_position)<.00031,"A right click recentres the camera")
	await _drag(rig.size.y*Vector2(.24,-.18))
	await rig.key(KEY_G)
	rig.check(s.crop==Vector2.ZERO and s.pack_mode,"Change sides with a fresh crop")
	await _drag(rig.size.y*Vector2(-.19,.27))
	rig.check(s.crop.x>.0 and s.crop.y>.0,"The pack can move to the opposite corner")
	await rig.key(KEY_C)
	rig.check(s.crop==Vector2.ZERO and not s.pack_mode,"Portrait recentres after the pack")
	await rig.draw(5)

func _take():
	await _frame("still",1.197,.047,.628,.021,-.033)
	await rig.key(KEY_SPACE)
	await rig.key(KEY_M)
	await rig.key(KEY_M)
	await rig.draw(12)
	await rig._clip("stride",75)
	await rig.key(KEY_M)
	await rig._clip("pace",72)
	await rig.key(KEY_M)
	s.theta=1.79
	s.zoom=.55
	s.crop=Vector2(.061,-.029)
	s._reframe=true
	game.camera.cut()
	await rig.draw(9)
	await rig._clip("ease",81)
	await rig.key(KEY_C)
	await rig.key(KEY_3)
	await rig.key(KEY_C)
	s.theta=.753
	s.zoom=.461
	s.crop=Vector2(.017,-.072)
	s._reframe=true
	game.camera.cut()
	await rig.draw(7)
	await rig._clip("talk",57)
	rig.check(s.member_index==0 and s.stride_mode==3 and not s.pack_mode,"At rest in the third wardrobe")

func _stills():
	var held=[game._elapsed,s.stream,a.eye_line()]
	await _frame("fitted",.138,.071,.876,.0,.027)
	await _frame("right",-.852,.012,.506,-.083,-.037)
	await _frame("left",2.025,-.021,.586,.069,-.013)
	await _frame("tip",.308,-.037,.356,-.022,-.072)
	await _frame("jaw",.865,-.237,.373,.0,-.114)
	await _frame("band",.156,.185,.413,-.04,.069)
	await _frame("hem",.382,-.115,.341,-.065,.036)
	await _frame("top",.774,1.387,.69,.0,.118)
	await _frame("plug",-.636,.106,.384,-.123,-.041)
	await _frame("wire",-1.338,.041,.421,-.177,.005)
	await _frame("foam",1.337,-.089,.329,.019,-.076)
	await _frame("clip",1.746,-.134,.359,.073,-.067)
	await _frame("nape",3.738,.083,.572,-.033,.041)
	await _frame("rim",1.578,.194,.471,.086,.065)
	rig.check(held==[game._elapsed,s.stream,a.eye_line()],"All fourteen close angles share the same pose")
	for i in 4:
		if i:
			await rig.key(KEY_1+i)
			await rig.key(KEY_C)
		await _frame("wardrobe%d"%i,.475,.167,.772,.0,.041)
		await _frame("crown%d"%i,1.375,.721,.593,.043,.092)
		await _frame("side%d"%i,-.344,.041,.584,-.067,-.023)
	await rig.key(KEY_R)
	await rig.key(KEY_R)
	await _frame("glasses",.944,.018,.682,.03,.019)
	await rig.key(KEY_C)
	rig.check(s.member_index<0 and s.crop==Vector2.ZERO,"The whole section has no residual crop")

func run(inspection):
	rig=inspection
	game=rig.game
	await rig.choose("Unit viewer")
	await rig.draw(9)
	s=game.studies
	for i in 3:
		if game.gfx.optics==0: break
		await rig.key(KEY_O)
	for i in 3: await rig.key(KEY_M)
	await rig.key(KEY_C)
	await rig.draw(36)
	a=s.model.members[0]
	await rig.key(KEY_F3)
	for i in 8: await rig.click(rig.size*.5,MOUSE_BUTTON_WHEEL_UP)
	await rig.draw(10)
	await rig.key(KEY_SPACE)
	await rig.draw(3)
	await _check_lens()
	if "--motion" in rig.args: await _take()
	else: await _stills()
	await rig.key(KEY_ESCAPE)
	rig.check(game.mode=="brief" and game.sim.time==0.,"Fitting study returns to deployment")
