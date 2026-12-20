extends "res://code/inspection/road_report.gd"
# [FICTIONAL] A paused ground click, a puncture and a final hit on
# each patrol. Use real camera projection and the live pointer surface.
func _sidewall(car):
	var best=INF
	var hit={}
	var camera=game.camera
	for i in car.hubs.size():
		var wheel=car.carriage.global_transform*car._hub_transform(car.hubs[i])
		var d=camera.global_position.distance_to(wheel.origin)
		if d>=best: continue
		var face=wheel.basis.x.normalized()
		var up=car.carriage.global_basis.y
		for travel in [-.733,.733]:
			var mark=wheel.origin+wheel.basis.x*.442+(up*.173+face.cross(up)*travel)*car.hubs[i].w
			var pixel=camera.unproject_position(mark)
			var pick=Pick.mark(game,pixel,camera.ground_at(pixel),false)
			if pick.id!=car.unit_id or pick.get("tyre",-1)!=i or pick.dish.is_finite(): continue
			best=d
			hit={pixel=pixel,index=i}
			break
	return hit

func _edits_per_car(): return 3

func _edit(k:int):
	lab.force=k
	lab.role=13
	var frame=[13.7,13.,13.5,14.4][k]
	var spot=_road({side=1.873,frame=frame})
	rig.check(not spot.is_empty(),"Road for patrol %d"%k)
	if spot.is_empty(): return
	used.append(spot.at)
	var problem=lab.place(game.sim,spot.at,spot.yaw)
	rig.check(problem.is_empty(),"Deploy patrol %d %s"%[k,problem])
	if not problem.is_empty(): return
	rig._district_view(spot.at,1.47,frame,spot.view,.174)
	game.set_hour([16.85,18.13,13.41,11.14][k])
	await _advance(21)
	var id=lab.last
	var actor=game.sim.entities[id]
	var car=game.nodes[id]
	var arm=car.mount
	var fx=game.atmos
	var sound=fx.patrol_take
	var shots=lab.shots
	var name=str(130+k)
	game.ids.assign([id])
	var head=spot.yaw+[.615,-.661,.736,-.682][k]
	var at=spot.at-Vector2(sin(head),cos(head))*24.6
	actor.visible=false
	fx.report({id=id,pos=at,raised=false})
	actor.visible=true
	rig.check(arm and arm.patrol and not arm.pending and arm.released==0 and sound==fx.patrol_take,
		"Hidden patrol presents no source "+name)
	rig._district_view(at,.0,28.,head,1.214)
	await rig.draw(8)
	var rested=arm.tube.global_transform
	var first=rig._frame_clock()
	await rig._frozen_click(rig.project(at),true)
	rig.check(first==rig._frame_clock() and lab.shots==shots+1 and arm.pending and arm.released==0 and
		arm.tube.global_transform==rested,"Hold one queued edit "+name)
	await rig.key(KEY_V)
	rig._district_view(spot.at,1.546,frame,spot.view,.173)
	await rig.draw(11)
	await rig.shot(name+"-hold")
	lab.hold(false)
	for i in 88:
		await rig.draw()
		if arm.released: break
	lab.hold(true)
	await rig.draw(3)
	var light=fx.effects.burst
	rig.check(not arm.pending and arm.released==1 and fx.patrol_take==(sound+1)%3 and car.driver and
		arm.last.distance_to(arm.mouth())<.07 and not fx.traces.is_empty(),"One roof cue and one trace "+name)
	if light.count:
		var item=light.pieces[0]
		rig.check(item.small and item.node.global_position.distance_to(arm.last)<.243 and item.light.omni_range<2.,
			"Compact light at the moving tip "+name)
	var frozen=[rig._frame_clock(),arm.tube.global_transform,arm.released,fx.patrol_take]
	await rig.shot(name+"-report")
	rig.check(frozen==[rig._frame_clock(),arm.tube.global_transform,arm.released,fx.patrol_take],
		"Exposure holds on the chosen frame "+name)
	await _advance(13)
	rig.check(arm.released==1 and light.count==0 and fx.traces.is_empty(),"No second report "+name)
	game.ids.clear()
	await rig.key(KEY_F)
	var rubber=_sidewall(car)
	rig.check(not rubber.is_empty(),"Visible sidewall "+name)
	if rubber.is_empty(): return
	lab.impact=1
	await rig._frozen_click(rubber.pixel)
	await rig._wait_for_panels(car,true)
	await _advance(11)
	rig.check(car.punctures[rubber.index]>.0 and actor.hp<actor.max_hp and actor.hp>.0,
		"Only the picked wheel softens "+name)
	await rig.shot(name+"-puncture")
	var mark=game.camera.unproject_position(car.body.to_global(Vector3(.0,1.341,-.441)))
	var pick=Pick.mark(game,mark,game.camera.ground_at(mark),false)
	rig.check(pick.id==id and pick.skin.is_finite(),"Real hull beneath the cursor "+name)
	if pick.id!=id: return
	lab.impact=2
	await rig._frozen_click(mark)
	rig.check(car.wrecked and car.rack_loss and not car.rack_loss.finished and car.rack_loss.tick==0 and
		not car.lookout and not car.driver,"Release waits for unpause "+name)
	await _advance(8)
	await rig.shot(name+"-strike")
	await _advance(134)
	rig.check(car.rack_loss.finished and car.tyres.settled and car.scatter.finished and
		not game.sim.entities.has(id) and lab.shots==shots+3,"Three edits and a settled wreck "+name)
	await rig.shot(name+"-street")
	lab.impact=0
