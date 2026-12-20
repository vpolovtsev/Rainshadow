extends "res://code/inspection/scrap.gd"
# [FICTIONAL] Pick a different piece of wet road for each body. The
# recorded interaction goes through the player's paused Sandbox tool.
func _advance(n:int):
	lab.hold(false)
	await rig.draw(n)
	lab.hold(true)
	await rig.draw(2)

func _edit(k:int):
	lab.force=k
	lab.role=14
	var frame=[25.,34.,26.,28.][k]
	var spot=_road({side=1.77,frame=frame})
	rig.check(not spot.is_empty(),"Road for "+str(k))
	if spot.is_empty(): return
	used.append(spot.at)
	var hint=lab.place(game.sim,spot.at,spot.yaw)
	rig.check(hint.is_empty(),"Roll out %d %s"%[k,hint])
	if not hint.is_empty(): return
	rig._district_view(spot.at,1.42,frame,spot.view,.208)
	game.set_hour([13.15,18.44,14.21,16.93][k])
	await _advance(21)
	var id=lab.last
	var actor=game.sim.entities[id]
	var truck=game.nodes[id]
	var arm=truck.mount
	var fx=game.atmos
	var jobs=fx.effects.burst.lifts
	var sound=fx.lift_take
	var shots=lab.shots
	game.ids.assign([id])
	var head=spot.yaw+[.514,-.44,.73,-.571][k]
	var at=spot.at-Vector2(sin(head),cos(head))*29.1
	# Inspect visibility gating without advancing the scene.
	actor.visible=false
	fx.report({id=id,pos=at,raised=false})
	actor.visible=true
	rig.check(arm and arm.design.hydraulic and not arm.pending and arm.released==0 and
		jobs.active==0 and sound==fx.lift_take,"A hidden actor has no audible or visible source "+str(k))
	rig._district_view(at,.0,28.,head,1.214)
	await rig.draw(8)
	var rested=arm.tube.global_transform
	var first=rig._frame_clock()
	await rig._frozen_click(rig.project(at),true)
	rig.check(first==rig._frame_clock() and lab.shots==shots+1 and arm.pending and arm.released==0 and
		arm.tube.global_transform==rested and jobs.active==0,"One queued edit with no time passing "+str(k))
	await rig.key(KEY_V)
	var angle=head+[1.685,-1.377,1.476,-1.853][k]
	rig._district_view(spot.at,1.771,frame,angle,[.166,.195,.129,.148][k])
	await rig.draw(9)
	var name=str(140+k)
	await rig.shot(name+"-hold")
	lab.hold(false)
	for i in 98:
		await rig.draw()
		if arm.released: break
	lab.hold(true)
	await rig.draw(3)
	rig.check(jobs.active==1 and not arm.pending and arm.released==1 and sound!=fx.lift_take and
		arm.pitch>.38 and arm.last.distance_to(arm.mouth())<.025,"One flash on the selected body "+name)
	if not jobs.active: return
	var item=jobs.jobs[0]
	var grade=item.wake.get_instance_shader_parameter(&"grade")
	var attachment=item.wake.global_position+Vector3.UP*grade.x
	rig.check(attachment.distance_to(arm.last_tail)<.001 and grade.w<.1 and item.back.visible and
		not item.sheet.visible and item.sheet.global_position.distance_to(arm.last)<.001,
		"Two anchors follow different ends over wet ground "+name)
	var saved=[rig._frame_clock(),item.age,arm.ports_used,arm.tube.global_transform]
	await rig.shot(name+"-backwash")
	rig.check(saved==[rig._frame_clock(),item.age,arm.ports_used,arm.tube.global_transform],
		"Held launch, single sound and stationary smoke "+name)
	await rig.key(KEY_PERIOD)
	rig.check(saved[0][0]+1==game.sim.tick and item.age>saved[1] and item.back.visible,
		"Step into the rear light "+name)
	await _advance(6)
	await rig.shot(name+"-flare")
	rig.check(item.sheet.visible and item.lamp.visible and item.back.visible,"Both exposures "+name)
	await _advance(9)
	rig._district_view(spot.at,3.28,frame*1.357,angle-.156,.223)
	await rig.draw(13)
	await rig.shot(name+"-rise")
	rig.check(item.sheet.visible and not item.back.visible and jobs.active==1,"Truck emerging "+name)
	await _advance(44)
	await rig.shot(name+"-cloud")
	rig.check(arm.ports_used.w==.0 and item.wake.visible and not item.lamp.visible and
		not item.back.visible and sound!=fx.lift_take,"Lingering cloud and one spent face "+name)
	await _advance(112)
	rig.check(jobs.active==0 and not item.sheet.visible and not item.wake.visible and arm.released==1 and
		actor.hp==actor.max_hp and actor.pos==spot.at and arm.pitch<.01,"Clear and fold without another edit "+name)
	game.ids.clear()
	await rig.key(KEY_F)
	lab.impact=0

func _edits_per_car(): return 1

func run(review):
	rig=review
	game=rig.game
	var original=game.cfg.duplicate()
	game.cfg.region=2
	game.cfg.weather=2
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.hidden=true
	lab=game.sim.sandbox
	game.action("lab_rate",3)
	await rig.draw(7)
	await rig.key(KEY_F)
	lab.impact=0
	if game.gfx.night_vision: await rig.key(KEY_F7)
	for k in 4: await _edit(k)
	rig.check(lab.shots==4*_edits_per_car() and lab.placed==4,"Four models and exactly %d edits"%(4*_edits_per_car()))
	game.cfg=original
	await game._load_field(true)
	await rig.draw(6)
	rig.check(game.mode=="brief" and game.sim.time==.0,"Exit the held road scene")
