extends "res://code/inspection/startle.gd"
# [FICTIONAL] The player can hold a click or let the selected performers
# turn to face its mark. Check the visible actor as well as the clock.
func _shoot(k:int):
	if not await _players(k,0): return
	var cue=band.observation
	game.ids.assign([subject.id])
	# A light ground edit well outside the section. Keep a quiet surface
	# at the target and leave room for the whole turn in the near view.
	var dir=point.yaw+[-.42,.56,-.28,.78][k]
	var line=Vector2(-sin(dir),-cos(dir))
	var at=point.at+line*26.
	var fx=game.atmos
	subject.visible=false
	fx.report({id=subject.id,pos=at,raised=false})
	subject.visible=true
	rig.check(not cue.pending.is_valid() and fx.traces.is_empty(),"Hidden rifle section stays quiet %d"%k)
	rig._district_view(at,.0,26.,dir,1.18)
	await rig.draw(9)
	var saved=rig._frame_clock()
	var before=person.rig.get_bone_global_pose(person.bones[4])
	var count=lab.shots
	var heading=subject.yaw
	await rig._frozen_click(rig.project(at),true)
	rig.check(lab.shots==count+1 and saved==rig._frame_clock() and cue.pending.is_valid() and
		actor_still(before),"Held light edit waits for the visible load "+str(k))
	var focus=person.location.lerp(where,[.26,.46,.29,.46][k])+line*.237
	var angle=dir+[2.12,-1.56,2.77,1.28][k]
	var frame=[6.82,7.73,7.43,7.28][k]
	rig._district_view(focus,[1.122,.916,1.067,1.138][k],frame,angle,.109)
	await rig.draw(10)
	var tag=str(k)
	# Clear the pointer after the click. The queued gesture can finish
	# even after the user switches tools to view the shot.
	await rig.key(KEY_V)
	if movie:
		await _hold_pose("turn"+tag,103)
		rig.check(cue.flashes==1 and cue.last.is_finite(),"One visible source "+tag)
	else:
		await _still(tag+"-settled")
		for i in 92:
			lab.hold(false)
			await rig.draw()
			lab.hold(true)
			await rig.draw()
			if cue.flashes:
				rig.record("Contact %s frame %d pose %s point %s"%[tag,i,cue.last,at])
				break
		rig.check(cue.flashes==1 and cue.index>=0,"One performer fires "+tag)
		if cue.index<0: return
		var actor=band.members[cue.index]
		var p=actor.posture
		var model=p.frame(actor)
		var end=model*p.ENDS[k]
		rig.check(cue.last.distance_to(end)<.001 and (-model.basis.x.normalized()).dot(end.direction_to(at3(at)))>.9984,
			"Effect begins at the moving exterior tip "+tag)
		var age=rig._frame_clock()
		var report=game.atmos.foot_take
		var tr=fx.traces.back() if not fx.traces.is_empty() else null
		rig.check(tr and tr.style==k and tr.start.distance_to(end)<.001 and
				Vector2(tr.finish.x,tr.finish.z).distance_to(at)<.21,"Held tracer at the loaded tip "+tag)
		await _still(tag+"-report")
		rig.check(age==rig._frame_clock() and p.jolt==.0 and report==(k+1)%3,"Freeze holds report "+tag)
		await rig.key(KEY_PERIOD)
		rig.check(p.jolt>.23 and p.jolt<=1. and cue.flashes==1,"One step into the rebound "+tag)
		await _still(tag+"-rise")
		await _hold_pose("fall"+tag,15)
		rig.check(p.jolt==.0 and cue.flashes==1 and fx.traces.is_empty(),"Settled hands "+tag)
		await _still(tag+"-steady")
		await _hold_pose("out"+tag,137)
		rig.check(p.caution==.0 and not cue.pending.is_valid(),"Hands return after the visible cue "+tag)
	rig.check(where==subject.pos and heading==subject.yaw and subject.hp==subject.max_hp,"Turn stays with the performers "+tag)
	game.ids.clear()
	await rig.key(KEY_F)
	lab.impact=0

func at3(p):
	return Vector3(p.x,game.terrain.height(p),p.y)

func actor_still(pose):
	return person.rig.get_bone_global_pose(person.bones[4])==pose

func run(inspection):
	rig=inspection
	game=rig.game
	movie="--motion" in rig.args
	var original=game.cfg.duplicate()
	game.cfg.region=2
	game.cfg.weather=1
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	game.hidden=true
	lab=game.sim.sandbox
	game.action("lab_rate",3)
	await rig.draw(6)
	await rig.key(KEY_F)
	lab.impact=0
	if game.gfx.night_vision: await rig.key(KEY_F7)
	for k in 4: await _shoot(k)
	rig.check(lab.shots==4,"All four streets receive the same test edit")
	game.cfg=original
	await game._load_field(true)
	await rig.draw(6)
	rig.check(game.mode=="brief" and game.sim.time==.0,"Exit the frozen field")
