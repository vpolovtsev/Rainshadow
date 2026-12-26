extends RefCounted
# [FICTIONAL] Exercise the live deployment and rehearsal controls, including
# freeze, frame stepping and releasing the camera during a second launch.
var rig
var game
var lab
var sim
var port


func _leave():
	await rig.key(KEY_P)
	await rig.choose("Change setup")
	await rig.choose("Leave")
	await rig._field_ready("brief")


func _refresh():
	await rig.draw(22)
	await rig._field_ready("brief")
	rig.check(game.sim.cfg==game.cfg,"Preview catches the deployment choices")


func _type(text:String):
	var line=game.menu.start_box
	await rig.click(line.get_global_rect().get_center())
	await rig.key(KEY_A,true)
	for k in text:
		for push in [true,false]:
			var key=InputEventKey.new()
			key.keycode=k.unicode_at(0)
			key.unicode=k.unicode_at(0)
			key.pressed=push
			rig.viewport.push_input(key,true)
		await rig.draw()
	rig.record("Seed entry %s, field %s, focused %s"%[text,line.text,line.has_focus()])
	await rig.key(KEY_ENTER)
	rig.check(game.cfg.start_seed==int(text),"Enter commits start seed")
	await _refresh()


func _seeds():
	var seed0=game.cfg.seed
	var basis=game.cfg.start_seed
	var places=game.sim.starts.duplicate()
	rig.check(basis>0 and int(game.menu.start_box.text)==basis,"Start with an independent formation")
	await rig.choose("Roll")
	await _refresh()
	var second=game.cfg.start_seed
	rig.check(basis!=second and game.cfg.seed==seed0 and game.sim.starts!=places,"Reroll bases only")
	await rig.shot("rerolled")
	await _type(str(basis))
	rig.check(game.sim.starts==places,"Repeat the original formation from the keyboard field")
	await rig.choose("Deploy")
	await rig._field_ready("play")
	rig.check(game.sim.starts==places,"Play the previewed deployment")
	await rig.key(KEY_P)
	await rig.shot("restart")
	await rig.choose("Restart match")
	await rig.choose("Restart")
	await rig._field_ready("play")
	rig.check(game.cfg.seed==seed0 and game.cfg.start_seed==basis and game.sim.starts==places,"Restart repeats both seeds")
	await _leave()
	rig.check(game.cfg.seed==seed0 and game.cfg.start_seed!=basis and game.sim.starts!=places,"New game draws another formation")
	await _type("0")
	rig.check(game.cfg.start_seed==0,"Restore original orientation")
	await rig.choose("Shuffle")
	await _refresh()
	rig.check(game.cfg.seed!=seed0 and game.cfg.start_seed==0,"Shuffle map independently")


func _time(state:String,target:float,rate:int=5):
	game.action("lab_rate",rate)
	for n in 840:
		if sim.orbit.phase==state and sim.orbit.progress>=target: break
		await rig.draw()
	lab.hold(true)
	await rig.draw(3)
	rig.check(sim.orbit.phase==state and sim.orbit.progress>=target,"Reached %s %.2f / %s %.2f"%[state,target,sim.orbit.phase,sim.orbit.progress])


func _angle(tag:String,at:Vector2,h:float,d:float,angle:float,tilt:float):
	var eye=game.camera
	eye.jump(at)
	eye.focus_height=h
	eye.bearing=port.pad.rotation.y+angle
	eye.range_m=d
	eye.elevation=tilt
	eye.cut()
	await rig.draw(11)
	if not tag.is_empty(): await rig.shot(tag)


func _record(label:String,count:int,rate:int,turn=.0):
	var folder=rig.base.path_join(label)
	if not rig.logic_only: DirAccess.make_dir_recursive_absolute(folder)
	var start=Engine.get_frames_drawn()
	var t=sim.time
	var ok=true
	var eye=game.camera
	var yaw=eye.bearing
	game.action("lab_rate",rate)
	for i in count:
		eye.bearing=yaw+turn*float(i)/(count-1)
		await rig.draw()
		if not rig.logic_only:
			var frame=rig.viewport.get_texture().get_image()
			ok=ok and frame.save_jpg(folder.path_join("%04d.jpg"%i),.973)==OK
	lab.hold(true)
	var span=sim.time-t
	rig.record("TAKE %s engine frames %d..%d / clock %.4f"%[label,start,Engine.get_frames_drawn(),span])
	rig.check(ok and absf(span-count*lab.RATES[rate]/30.)<.034,"Unbroken take "+label)
	await rig.draw(2)


func _film(pad:Vector2):
	await rig.key(KEY_F3)
	await _time("fabricating",.382)
	await rig.draw(6)
	await _record("doors",102,4,-.236)
	await _record("rollout",97,3,-.281)
	await _time("transit",.107)
	await rig.draw(9)
	await _record("road",128,3,-.83)
	await _time("transit",.81)
	await rig.draw(11)
	await _record("transfer",112,1,-.323)
	await _time("transit",.981,3)
	await rig.draw(12)
	await _record("lift",131,3)
	# Clear the old deluge, watch ground steam obliquely. Use the same
	# clock as the selectable sandbox rates, including the half-speed pass.
	game.action("lab_rate",5)
	await rig.draw(114)
	lab.hold(true)
	game.set_hour(18.27)
	await rig.key(KEY_Y,false,true)
	await _angle("",pad,7.28,53.12,-.497,.114)
	await _record("dusk",96,1,.216)
	game.action("lab_rate",5)
	await rig.draw(143)
	lab.hold(true)
	game.set_hour(22.77)
	await rig.key(KEY_Y,false,true)
	await _angle("",pad,19.1,96.41,2.425,.166)
	await _record("cloud",123,3,-.188)


func _field():
	await rig.choose("Sandbox")
	await rig._field_ready("play")
	await rig.key(KEY_K)
	sim=game.sim
	lab=sim.sandbox
	port=game.port
	var yard=sim.orbit.works
	var pad=sim.sectors[0].pos
	var money=sim.players[0].credits
	await rig.key(KEY_Y)
	rig.check(sim.orbit.phase=="fabricating" and lab.frozen and port.rehearsal,"Rehearsal starts with the clock held")
	await rig.draw(9)
	if "--motion" in rig.args:
		await _film(pad)
		await rig.key(KEY_F3)
		await _leave()
		return
	await rig.shot("bay-display")
	await rig.key(KEY_F3)
	await _time("fabricating",.379)
	await rig.shot("works")
	await _time("fabricating",.608)
	await rig.shot("opening")
	await _time("fabricating",.879)
	await rig.shot("dispatch")
	rig.check(port.truck.visible and port.doors[0].position.x< -4.,"Doors clear the departing load")
	await _time("transit",.117)
	await rig.shot("apron")
	await _time("transit",.496)
	rig.check(port.truck.visible and port.reel=="road" and Vector2(port.truck.position.x,port.truck.position.z).distance_to(sim.orbit.pos)<.01,"Follow the load on the same route as the objective")
	await rig.shot("convoy")
	await _angle("route",yard.lerp(pad,.5),1.,143.,PI*.591,.747)
	rig.check(not port.rehearsal,"Panning releases the freight camera")
	await rig.key(KEY_Y)
	await _time("transit",.847,4)
	await rig.shot("dock")
	await _time("transit",.92,3)
	var load_at=port.dock.to_local(port.payload.global_position)
	rig.check(port.reel=="dock" and load_at.x>1. and load_at.x<2.48,"Transfer onto the rollers")
	await rig.shot("slide")
	await _time("transit",.98,3)
	rig.check(port.dock.to_local(port.payload.global_position).distance_to(Vector3(.0,1.206,.0))<.003,"Package clears the carrier")
	await rig.shot("pad")
	rig.check(port.reel=="pad" and port.spine.rotation.z==.0,"Framed at delivery with arm upright")
	await _angle("legs",pad,6.3,28.,.634,.196)
	await _angle("mark",pad,18.,33.,.239,.163)
	await _angle("crown",pad,28.49,33.9,-.541,.222)
	await _angle("below",pad,16.7,67.,-1.045,.157)
	await rig.key(KEY_Y)
	await _time("launch",.089,3)
	await rig.shot("release")
	await _time("launch",.17,3)
	rig.check(port.spine.rotation.z<-.22 and port.emission.visible and port.lift==.0,"Release before lift")
	await rig.shot("ignition")
	await _time("launch",.289,3)
	await rig.shot("steam")
	await _time("launch",.376,3)
	await rig.shot("rise")
	await _time("launch",.502,3)
	await rig.shot("ascent")
	await _time("launch",.645,3)
	rig.check(port.flight.visible and port.flight.position.y>port.pad.position.y+40.,"Follow the ascending vehicle")
	await rig.shot("flight")
	await _time("active",1.,3)
	rig.check(not port.flight.visible and not port.rehearsal and port.truck.visible,"Freight returns independently of the launch camera")
	rig.check(port.payload.visible and port.dock.to_local(port.payload.global_position).distance_to(Vector3(.0,1.206,.0))<.003,"Canister remains at the receiving station")
	await _angle("return",Vector2(port.truck.position.x,port.truck.position.z),1.689,21.61,-2.31,.37)
	await _angle("residual",pad,6.5,111.,.976,.415)
	game.action("lab_rate",5)
	await rig.draw(116)
	lab.hold(true)
	rig.check(not port.truck.visible and sim.players[0].credits==money and sim.orbit.team<0,"Rehearsal returns the carrier with no credit or team change")
	await rig.key(KEY_Y,false,true)
	await rig.key(KEY_PERIOD)
	rig.check(sim.orbit.phase=="launch" and sim.orbit.elapsed==1 and port.reel=="pad" and lab.frozen,"Shift Y and a single ignition tick")
	await _angle("tower",pad,16.,75.,2.892,.347)
	await _time("launch",.45,3)
	await rig.shot("blast")
	game.action("lab_rate",5)
	await rig.draw(136)
	lab.hold(true)
	game.set_hour(22.77)
	await rig.key(KEY_Y,false,true)
	await _angle("lights",pad,19.1,96.41,2.425,.166)
	await _time("launch",.348,3)
	await rig.shot("night")
	await rig.key(KEY_F7)
	await rig.draw(18)
	await rig.shot("clear")
	await _time("launch",.499,3)
	await rig.shot("midnight")
	await rig.key(KEY_F7)
	await rig.key(KEY_F3)
	await _leave()


func run(owner):
	rig=owner
	game=rig.game
	if "--deployments" in rig.args: await _seeds()
	else: await _field()
