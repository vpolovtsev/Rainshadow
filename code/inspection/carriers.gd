extends RefCounted
# [FICTIONAL] Photograph the four truck bodies at fixed orbit distances.
# These registration views can be repeated using an older art checkout.
var rig
var v

func _angle(theta:float,metres:float,height:float):
	v.theta=theta
	v.zoom=metres/v._framing_range()
	rig.game.camera.elevation=height
	v._reframe=true
	rig.game.camera.cut()
	await rig.draw(13)

func _show(label:String,theta:float,metres:float,height:float):
	await _angle(theta,metres,height)
	await rig.shot(label)

func _pairs():
	for side in 4:
		await rig.key(KEY_1+side)
		var key=140+side
		rig.check(v.playback==0 and v.actor.design==14 and v.faction==side,"Road registration %d"%key)
		var distance=[15.15,20.53,14.92,16.78][side]
		await _show("%d-front"%key,1.59,distance,.184)
		await _show("%d-back"%key,-1.492,distance*1.024,.283)
		await _show("%d-line"%key,-.824,distance,.125)
		await _show("%d-top"%key,-1.259,distance*1.193,.746)

func _advance(t:float):
	v._rate(2)
	for i in 390:
		if v.stream+.00013>=t: break
		await rig.draw()
	v._rate(0)
	rig.check(absf(t-v.stream)<.034,"Presentation clock %.3f"%v.stream)
	await rig.draw(3)

func _expose(side:int,hour:float,label:String):
	await rig.key(KEY_1+side)
	if not v.firing: await rig.key(KEY_V)
	if not v.firing or not v.model.mount:
		rig.check(false,"Open lift viewer")
		return
	var arm=v.model.mount
	var effects=rig.game.atmos.effects
	var jets=effects.burst.lifts
	var meters=[20.5,26.78,19.8,23.71][side]
	rig.game.set_hour(hour)
	await rig.draw(4)
	await _angle(-.278,meters,.135)
	rig.check(v.drill_key.visible and v.drill_key.caption=="Fire" and arm.design.hydraulic and
		v.playback==0 and v.model.tyre_width>0.,"Firing pose "+label)
	await _advance(2.133)
	rig.check(arm.released==0 and arm.pitch>.398 and arm.yaw>.613 and arm.parts.size()==5,
		"Raise, turn, hold "+label)
	await rig.shot(label+"-high")
	await _show(label+"-bay",.68,meters*.682,.018)
	await _advance(2.47)
	rig.check(arm.released==1 and arm.last.is_finite() and arm.last_tail.is_finite() and
		arm.recoil==0. and jets.active==1,"Both ends on the first cue "+label)
	if not jets.active: return
	var first=jets.jobs[0]
	var at=first.wake.global_position
	var y=first.wake.get_instance_shader_parameter(&"grade").x
	rig.check(first.back.visible and not first.sheet.visible and
		(at+Vector3.UP*y).distance_to(arm.last_tail)<.005,"Warm ground flash "+label)
	await _show(label+"-rear",-.566,meters*1.075,.123)
	await _show(label+"-flare",-1.27,meters,.492)
	await _advance(2.668)
	rig.check(first.sheet.visible and first.lamp.visible and first.back.visible and
		first.sheet.global_position.distance_to(arm.last)<.004,"Moving light and wake "+label)
	await _show(label+"-head",-.026,meters*1.279,.118)
	var paused=[first.age,arm.phase,effects.now]
	await _show(label+"-lift",1.79,meters,.191)
	rig.check(paused==[first.age,arm.phase,effects.now],"Pause and orbit the jets "+label)
	await _advance(2.837)
	await _show(label+"-streak",-.155,meters*1.749,.146)
	await _show(label+"-white",.517,meters*1.297,.233)
	await _advance(3.37)
	rig.check(not first.back.visible and not first.lamp.visible and first.wake.visible and
		first.sheet.visible and at==first.wake.global_position,"Smoke remains after the flash "+label)
	await _show(label+"-wind",-.31,meters*1.383,.323)
	await _advance(3.955)
	rig.check(arm.released==2 and jets.active==2 and first.sheet.global_position.distance_to(arm.last)>.14,
		"Second distinct opening "+label)
	await _show(label+"-second",.193,meters*1.371,.284)
	await rig.key(KEY_V)
	rig.check(not v.firing and jets.active==0 and effects.billows.plumes.is_empty(),"Clear on catalog change "+label)

func _details():
	for side in 4:
		var key=140+side
		await rig.key(KEY_1+side)
		if not v.firing: await rig.key(KEY_V)
		rig.game.set_hour([11.4,15.8,14.1,10.8][side])
		await _angle(-.357,v._framing_range(),.19)
		await _advance(1.953)
		var kept=v.stream
		var orbit=Vector3(v.theta,v.zoom,rig.game.camera.elevation)
		await rig.key(KEY_H)
		for i in 3:
			rig.check(v.rack_view==i and v.lamp_key.caption=="Whole" and v.firing and v.stream==kept,
				"%d close lens %d without movement"%[key,i])
			await rig.draw(12)
			await rig.shot("%d-%s"%[key,["jack","open","rear"][i]])
			await rig.key(KEY_R)
		await rig.key(KEY_H)
		rig.check(v.rack_view==-1 and v.lamp_key.caption=="Rack" and v.lamp_key.hint=="H" and
			orbit.is_equal_approx(Vector3(v.theta,v.zoom,rig.game.camera.elevation)),"Restore truck orbit %d"%key)
		await _show("%d-rise"%key,-.286,v._framing_range()*.918,.118)
		await rig.key(KEY_H)
		await rig.key(KEY_W)
		rig.check(v.windscreen and not v.gun_view and v.rack_view<0,"Move from lift to glass %d"%key)
		await rig.key(KEY_W)
		await rig.key(KEY_H)
		await rig.key(KEY_Y)
		rig.check(v.tyre_view==0 and not v.gun_view,"Move from lift to wheels %d"%key)
		await rig.key(KEY_Y)
		await rig.key(KEY_H)
		await rig.key(KEY_D)
		await rig._wait_for_panels(v.model,true)
		for j in 3: await rig.key(KEY_D)
		rig.check(v.wrecked and v.model.wrecked and v.model.tyres and not v.model.separation and
			not v.model.mount.demo and v.rack_view==-1 and v.model.rack_loss.finished and
			v.model.rack_loss.initial.y>.39 and v.model.mount.pitch<v.model.rack_loss.initial.y,"Loss mid-turn %d"%key)
		await _show("%d-wreck"%key,1.684,v._framing_range()*.943,.257)
		var lowered=v.model.mount.tube.global_transform
		await rig.key(KEY_R)
		rig.check(not v.model.rack_loss.finished and v.model.mount.pitch>.39 and
			v.model.rack_loss.tick==0,"Paused replay restores hinge %d"%key)
		await rig.shot("%d-pinned"%key)
		v._rate(2)
		await rig.draw(105)
		v._rate(0)
		rig.check(v.model.rack_loss.finished and lowered.is_equal_approx(v.model.mount.tube.global_transform),
			"Live and quiet rack settle together %d"%key)
		await rig.key(KEY_C)
		await rig.draw(11)
		await rig.shot("%d-inside"%key)
		await rig.key(KEY_D)
		await rig.key(KEY_V)
		rig.check(not v.wrecked and v.lamp_key.caption=="Lights" and not v.firing and v.playback==0,
			"Restore driving controls %d"%key)

func _spent():
	for side in 4:
		var key=140+side
		await rig.key(KEY_1+side)
		if not v.firing: await rig.key(KEY_V)
		rig.game.set_hour([13.1,10.77,14.9,11.58][side])
		var arm=v.model.mount
		await _angle(.22,v._framing_range(),.177)
		await _advance(2.03)
		await rig.key(KEY_H)
		await rig.key(KEY_R)
		await _show("%d-cold"%key,(-.455 if side!=1 else .416),v._framing_range()*.9,.423)
		await _advance(6.939)
		var bits=arm.tube.get_instance_shader_parameter(&"used_ports")
		rig.check(arm.released==2 and arm.ports_used==bits and bits.w==0. and bits.z>0.,
			"Spent openings visible at %d"%key)
		await _show("%d-spent"%key,(-.455 if side!=1 else .416),v._framing_range()*.9,.423)
		await rig.key(KEY_R)
		await _show("%d-rings"%key,-.294,v._framing_range()*.89,.094)
		await rig.key(KEY_D)
		await rig._wait_for_panels(v.model,true)
		rig.check(arm.tube.get_instance_shader_parameter(&"used_ports")==bits,"Keep traces after a strike %d"%key)
		await _show("%d-scuffed"%key,-.294,v._framing_range()*.89,.094)
		await rig.key(KEY_H)
		await rig.key(KEY_V)

func _cabins(first:int=140):
	for side in 4:
		var key=first+side
		await rig.key(KEY_1+side)
		rig.game.set_hour([13.22,15.66,11.5,14.18][side])
		await _advance(.26)
		await rig.key(KEY_W)
		await rig.draw(12)
		await rig.shot("%d-pane"%key)
		await rig.key(KEY_C)
		for j in 3:
			if j: await rig.key(KEY_R)
			await rig.draw(12)
			rig.check(v.driver_view==j+1 and v.model.driver and v.model.driver.visible,"Cab angle %d %d"%[key,j])
			if first==130 and j==2:
				rig.check(rig.game.camera.attributes.exposure_multiplier>1.4,"Passenger exposure %d"%key)
			await rig.shot("%d-seat%d"%[key,j])
		await rig.key(KEY_C)
		await rig.key(KEY_W)
		await rig.key(KEY_Y)
		await rig.draw(9)
		rig.check(is_equal_approx(rig.game.camera.attributes.exposure_multiplier,1.),"Restore exterior exposure %d"%key)
		await rig.shot("%d-tyre"%key)
		await rig.key(KEY_Y)
		await rig.key(KEY_L)
		rig.game.set_hour(19.18)
		await _advance(.544)
		await rig.draw(11)
		await rig.shot("%d-lamps"%key)
		await rig.key(KEY_R)
		await rig.draw(11)
		await rig.shot("%d-stop"%key)
		await rig.key(KEY_L)
		rig.check(v.playback==0 and not v.firing and not v.lamp_view and not v.windscreen,
			"Cabin and lamp controls %d"%key)

# Record the same camera and sound as the normal viewer. Settle at each
# starting angle while held, then leave a little motion either side of a cut.
func _take(tag:String,n:int,side:int,hour:float,turn:bool,start:int,a:Vector3,b:Vector3,wheel:int=-1):
	await rig.key(KEY_1+side)
	if v.firing!=turn: await rig.key(KEY_V)
	if wheel==-2: await rig.key(KEY_H)
	if wheel==-6 or wheel==-7:
		await rig.key(KEY_W)
		if wheel==-6: await rig.key(KEY_C)
	if wheel==-8: await rig.key(KEY_L)
	if wheel in [-3,-4]:
		await rig.key(KEY_W)
		await rig.key(KEY_C)
		await rig.key(KEY_R)
		if wheel==-4: await rig.key(KEY_R)
	if wheel>=0:
		await rig.key(KEY_Y)
		for i in wheel: await rig.key(KEY_R)
	rig.game.set_hour(hour)
	await _angle(a.x,a.y*v._framing_range(),a.z)
	if start>0:
		v._rate(2)
		await rig.draw(start)
		v._rate(0)
		await rig.draw(3)
	if wheel==-5:
		await rig.key(KEY_D)
		await rig._wait_for_panels(v.model,true)
		for i in 3: await rig.key(KEY_D)
		await rig.key(KEY_R)
		await _angle(a.x,a.y*v._framing_range(),a.z)
		rig.check(v.wrecked and not v.model.rack_loss.finished,"Ready to show the falling bed")
	var dir=rig.base.path_join(tag)
	if not rig.logic_only: DirAccess.make_dir_recursive_absolute(dir)
	var ok=true
	var t=v.stream
	var first=Engine.get_frames_drawn()
	var previous=rig.game.atmos.mix.last.get("blast",0)
	v._rate(2)
	for i in n:
		var f=float(i)/(n-1)
		var p=a.lerp(b,lerpf(f,smoothstep(.0,1.,f),.45))
		v.theta=p.x
		v.zoom=p.y
		if wheel==-4:
			v.seat_turn=Vector2(p.x,p.z)
			v.seat_zoom=p.y
		else: rig.game.camera.elevation=p.z
		await rig.draw()
		if wheel==-5 and v.model.rack_loss.contact==1 and v.model.rack_loss.speed>.0:
			rig.record("KNOCK %d"%i)
		if not rig.logic_only:
			var frame=rig.viewport.get_texture().get_image()
			var result=frame.save_jpg(dir.path_join("%04d.jpg"%i),.973)
			ok=ok and result==OK
	v._rate(0)
	var age=v.stream-t
	rig.record("TAKE %s engine frames %d..%d / clock %.4f"%[tag,first,Engine.get_frames_drawn(),age])
	await rig.draw(3)
	if wheel==-5:
		rig.check(rig.game.atmos.mix.last.get("blast",0)>previous,"Blast audible on first resumed frame")
		rig.check(v.model.rack_loss.finished and v.model.rack_loss.contact>0 and
			rig.game.atmos.mix.last.has("rack"),"Recorded the first jam on the last angle")
	var patrol=v.role==13
	var joint=v.gun_view and (v.rack_view==0 if not patrol else v.rack_view<0)
	var posed=v.model.mount.pitch>.127 if not patrol else v.model.mount.released>0
	if patrol and wheel!=-5:
		var mix=rig.game.atmos.mix
		rig.check(mix.engines.any(func(o): return o.id==v.actor.id and o.patrol and o.intake.stream==mix.clips.patrol_high),
			"Pass follows the moving car "+tag)
	rig.check(ok and v.playback==0 and absf(age-n/30.)<.001 and v.firing==turn and
		(wheel<0 or v.tyre_view>=0) and (wheel!=-3 or v.driver_view==2) and (wheel!=-4 or v.driver_view==3) and
		(wheel!=-2 or joint) and (wheel!=-6 or v.driver_view==1) and
		(wheel!=-7 or v.windscreen) and (wheel!=-8 or v.lamp_view) and
		(not turn or wheel==-5 or posed) and
		(not turn or wheel in [-2,-5] or v.model.mount.released>=2),
		"Record "+tag+" over "+str(n)+" frames")

func _film():
	# [FICTIONAL] Camera positions are the same spherical coordinates
	# available in the viewer. All ten cuts share its unscaled clock.
	await _take("verge",86,0,12.84,false,9,Vector3(1.78,.771,.047),Vector3(1.099,1.18,.13))
	await _take("pilot",57,2,14.58,false,21,Vector3(.081,1.09,.025),Vector3(-.113,.957,.117),-3)
	await _take("panel",57,2,14.58,false,78,Vector3(.0,1.,.0),Vector3(-.066,.888,.063),-4)
	await _take("steering",64,1,14.36,false,18,Vector3(-.371,1.098,.052),Vector3(.315,1.372,.149),1)
	await _take("rod",66,3,11.3,true,3,Vector3(-.527,1.121,.118),Vector3(.11,.944,.083),-2)
	await _take("sky",101,3,11.3,true,44,Vector3(-1.04,1.106,.226),Vector3(-.456,1.62,.115))
	await _take("cross",126,0,13.16,true,3,Vector3(.714,.815,.132),Vector3(-.184,1.732,.195))
	await _take("turn",141,2,15.14,true,151,Vector3(.282,1.152,.538),Vector3(1.436,1.757,.108))
	await _take("dusk",162,1,22.33,true,6,Vector3(-.773,.884,.073),Vector3(.106,1.526,.203))
	await _take("drop",100,1,14.81,true,39,Vector3(-.473,.776,.101),Vector3(-1.224,1.036,.243),-5)

func run(test):
	rig=test
	await rig.choose("Unit viewer")
	await rig.draw(9)
	v=rig.game.studies
	if not v:
		rig.check(false,"Open catalogue")
		return
	await rig.key(KEY_LEFT)
	await rig.key(KEY_LEFT)
	await rig.key(KEY_F3)
	await rig.key(KEY_SPACE)
	var nv=rig.game.gfx.night_vision
	if nv: await rig.key(KEY_F7)
	if "--motion" in rig.args: await _film()
	elif "--all" in rig.args:
		await _pairs()
		await _cabins()
		await _details()
		await _spent()
		await _expose(0,14.2,"day")
		await _expose(1,22.3,"night")
	elif "--pair" in rig.args: await _pairs()
	elif "--carriage" in rig.args: await _details()
	elif "--spent" in rig.args: await _spent()
	elif "--cabins" in rig.args: await _cabins()
	else:
		await _expose(0,14.2,"day")
		await _expose(1,22.3,"night")
	if rig.game.gfx.night_vision!=nv: await rig.key(KEY_F7)
	await rig.key(KEY_ESCAPE)
	await rig.draw(5)
