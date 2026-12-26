extends "res://code/inspection/carriers.gd"
# [FICTIONAL] Exercise the actual F4 controls with live skeletons, a
# paused landing, a second look from the kit and exact entry-pose replay.
const PROFILES=[
	[0,0,0,3,10.71],[0,1,1,1,14.65],[1,2,0,3,17.14],[11,3,1,1,8.49],
	[10,0,0,0,10.47],[1,1,2,2,16.73],[12,2,1,1,9.26],[0,3,3,2,16.87]]
var start_clock=0.


func _start(key:int):
	var p=PROFILES[key]
	v._rate(0)
	v._role(p[0])
	await rig.key(KEY_1+p[1])
	rig.game.set_hour(p[4])
	for i in 4:
		if v.stride_mode==p[3]: break
		await rig.key(KEY_M)
	if key==4:
		await rig.key(KEY_U)
		v.stream=2.87
	v._rate(2)
	await rig.draw(26+posmod(13*key,18))
	v._rate(0)
	for i in p[2]+1: await rig.key(KEY_R)
	var person=v.model.members[p[2]]
	var at=person.rig.get_bone_global_pose(person.bones[0])
	for i in key+1: await rig.key(KEY_D)
	var study=v.fall_study
	rig.check(study and study.state.take==key and study.state.actor==person and
		study.state.time==.0 and at.is_equal_approx(person.rig.get_bone_global_pose(person.bones[0])),
		"Exact held entry %d / member %d"%[key,p[2]])
	start_clock=v.stream
	return study


func _land(study,seconds:float):
	v._rate(2)
	for i in 186:
		if v.stream-start_clock+.0001>=seconds: break
		await rig.draw()
	v._rate(0)
	var t=study.state.time
	await rig.draw(4)
	rig.check(absf(study.state.time-t)<.0001 and absf(v.stream-start_clock-seconds)<.042 and (study.state.finished or absf(t-seconds)<.042),
		"Hold at %.3f"%seconds)


func _sequence():
	var all="--all" in rig.args
	for key in PROFILES.size():
		var view=await _start(key)
		if not view: return
		if key==0:
			await rig.key(KEY_F3)
			await rig.draw(9)
			await rig.shot("control")
			await rig.key(KEY_F3)
		var tag="take%d-"%key
		var start=[.026,-.123,.211,-.17,.367,-.19,.197,-.39][key]
		var swing=-.04 if key!=6 else -.56
		await _angle(start,5.30,.168)
		if all: await rig.shot(tag+"walk")
		await _land(view,.30)
		if all: await rig.shot(tag+"break")
		await _land(view,.533333 if key in [0,5,6] else .666667)
		await rig.shot(tag+"drop")
		await _land(view,.933333 if key!=0 else .80)
		await rig.shot(tag+"catch")
		await _land(view,1.866667)
		await _angle(start+swing,3.94,.415)
		await rig.shot(tag+"rest")
		await _angle(start+[-.298,.029,-.43,.126,.316,-.176,-.07,-.276][key],4.86,1.337)
		await rig.shot(tag+"above")
		if all:
			await rig.key(KEY_H)
			await rig.draw(12)
			await rig.shot(tag+"load")
			await rig.key(KEY_H)
			await rig.key(KEY_G)
			await rig.draw(12)
			await rig.shot(tag+"pack")
			await rig.key(KEY_G)
		var pinned=view.state.support.frame[0]
		await rig.key(KEY_R)
		start_clock=v.stream
		await _land(view,1.866667)
		rig.check(view.state.support.frame[0].is_equal_approx(pinned),"Replay one displayed stride %d"%key)
		await rig.key(KEY_M)
		rig.check(v.fall_study==null and v.member_index==-1,"Back to full section %d"%key)
		if v.low_walk: await rig.key(KEY_U)


func _trigger(key:int):
	v._rate(0)
	v._role(0)
	await rig.key(KEY_1+key)
	for i in 4:
		if v.stride_mode==[3,1,2][key]: break
		await rig.key(KEY_M)
	rig.game.set_hour([16.14,9.68,12.27][key])
	await rig.key(KEY_H)
	v._rate(2)
	await rig.draw(48)
	v._rate(0)
	await _angle([.27,-.55,1.19][key],5.12,.152)
	var person=v.model.members[maxi(0,v.member_index)]
	var pose=person.rig.get_bone_global_pose(person.bones[0])
	for i in key+1: await rig.key(KEY_B)
	var reaction=person.startle
	rig.check(reaction and v.pace_line.text.contains("%02d / 30"%(key+1)) and
		pose==person.rig.get_bone_global_pose(person.bones[0]),"Held recovery %d, sequence counter"%key)
	if not reaction: return null
	rig.check((reaction.recovery_boot!=null)==(key==0),"Reserve a step only at rest %d"%key)
	return [person,reaction]


func _brace_review():
	for key in 3:
		var pair=await _trigger(key)
		if not pair: return
		var person=pair[0]
		var reaction=pair[1]
		var t=v.stream
		for frame in [9,18,31,57]:
			v._rate(2)
			for i in 65:
				if v.stream-t+.0001>=frame/30.: break
				await rig.draw()
			v._rate(0)
			await rig.draw(3)
			if "--all" in rig.args or frame==18: await rig.shot("brace%d-%02d"%[key,frame])
		rig.check(not person.startle and absf(v.stream-t-1.9)<.035,"Finish the recovery %d"%key)
		await rig.key(KEY_B)
		rig.check(person.startle and reaction!=person.startle,"Next recovery after rest %d"%key)
		if key==0 and "--all" in rig.args:
			await rig.key(KEY_F3)
			await rig.shot("brace-panel")
			await rig.key(KEY_F3)


# [FICTIONAL] Continuous camera passes over the same control actions as
# the stills. The movie recorder captures the engine's stereo sound.
func _record(label:String,count:int,a:Vector3,b:Vector3):
	var montage="--montage" in rig.args
	var folder=rig.base.path_join(label)
	if not (rig.logic_only or montage): DirAccess.make_dir_recursive_absolute(folder)
	await _angle(a.x,a.y,a.z)
	var start=Engine.get_frames_drawn()
	var t=v.stream
	var ok=true
	v._rate(2)
	for i in count:
		var u=float(i)/(count-1)
		var p=a.lerp(b,lerpf(u,smoothstep(.0,1.,u),.66))
		v.theta=p.x
		v.zoom=p.y/v._framing_range()
		rig.game.camera.elevation=p.z
		await rig.draw()
		if montage:
			if i in [0,17,33,count-1]: await rig.shot("%s-%d"%[label,i])
		elif not rig.logic_only:
			var frame=rig.viewport.get_texture().get_image()
			ok=ok and frame.save_jpg(folder.path_join("%04d.jpg"%i),.973)==OK
	v._rate(0)
	var span=v.stream-t
	rig.record("TAKE %s engine frames %d..%d / clock %.4f"%[label,start,Engine.get_frames_drawn(),span])
	rig.check(ok and (montage or absf(span-count/30.)<.001),"Unbroken take "+label)
	await rig.draw(3)


func _motion():
	var from=[.026,-.123,.211,-.17,.367,-.19,2.84,-.39]
	var to=[-.352,.247,-.433,.161,.115,-.548,3.413,-.22]
	var count=[79,73,69,70,82,87,76,96]
	for i in 8:
		if i in [0,2,5]:
			var key=[0,2,5].find(i)
			if not await _trigger(key): return
			await _record("brace%d"%key,[64,58,62][key],
				[Vector3(.371,4.16,.134),Vector3(-.76,4.36,.168),Vector3(1.29,4.28,.183)][key],
				[Vector3(.08,3.82,.187),Vector3(-.43,3.84,.087),Vector3(.818,4.12,.219)][key])
			await rig.key(KEY_H)
		var study=await _start(i)
		if not study: return
		await _record("fall%d"%i,count[i],Vector3(from[i],5.22,.157),
				Vector3(to[i],[3.88,4.27,4.59,5.17,4.65,4.26,4.49,3.89][i],.684 if i in [1,3,5] else .409))
		await rig.key(KEY_M)
		if v.low_walk: await rig.key(KEY_U)


func _placed():
	var game=rig.game
	var sim=game.sim
	var lab=sim.sandbox
	var field=game.company.fallen
	await rig.key(KEY_K)
	game.set_hour(14.62)
	await rig._lab_key("Rifle section")
	var site=rig._clear_lab_site()
	await rig.click(site)
	await rig.draw(4)
	rig.check(lab.frozen and lab.placed==1 and game.nodes.has(lab.last),"Frozen rifle section in the field")
	if not game.nodes.has(lab.last): return
	var e=sim.entities[lab.last]
	var group=game.nodes[e.id]
	var people=group.members.duplicate()
	await rig._study_point(e.pos,1.16,.54,10.3,.81)
	await rig._lab_key("Light")
	var tick=sim.tick
	var subject=people[0]
	var pick=game.camera.unproject_position(subject.global_position+Vector3.UP*1.1)
	var old=subject.rig.get_bone_global_pose(subject.bones[0])
	rig.point(pick)
	await rig.draw(5)
	await rig.shot("outfit")
	await rig._frozen_click(pick)
	rig.check(lab.shots==1 and e.hp<e.max_hp and e.count==5 and field.entries.is_empty(),"Light contact keeps the five")
	await rig._frozen_click(pick)
	var transferred=field.entries.size()==1 and group.members.size()==4
	rig.check(transferred,"Repeated light contact removes a member from the active section")
	if not transferred: return
	var entry=field.entries[0]
	rig.check(entry.actor==subject and old.is_equal_approx(subject.rig.get_bone_global_pose(subject.bones[0])) and
			sim.tick==tick and entry.time==.0,"Correct clicked member, held on exact pose")
	await rig.key(KEY_F3)
	await rig.key(KEY_PERIOD)
	rig.check(is_equal_approx(entry.time,1./30.),"One display step, two pose steps")
	await rig._study_point(e.pos,1.79,.271,9.72,.832)
	for j in [9,12,15,48,75]:
		for i in j: lab.step_once()
		await rig.draw(j+4)
		if j in [9,12,15,75]: await rig.shot("field%d"%j)
	rig.check(entry.finished and sim.tick==tick+160 and field.entries.size()==1,"One complete fall surrounded by four live walkers")
	var rest=entry.center()
	var at=Vector2(rest.x,rest.z)
	var start_y=game.terrain.height(at)
	await rig._study_point(at,1.61,1.07,7.77,.31)
	await rig.shot("uncut")
	await rig.key(KEY_F3)
	await rig._lab_key("Heavy")
	await rig.key(KEY_F3)
	var before=sim.tick
	await rig._frozen_click(rig.project(at),true)
	var delta=start_y-game.terrain.height(at)
	rig.check(delta>.086 and before==sim.tick and not entry.finished and rest.is_equal_approx(entry.center()),
			"A new ground cut waits for motion, soil change %.3f"%delta)
	for i in 6: lab.step_once()
	await rig.draw(11)
	await rig.shot("moving")
	for i in 182: lab.step_once()
	await rig.draw(186)
	await rig.shot("regraded")
	rig.check(entry.finished and entry.center().y<rest.y-.036,"Weight follows the revised surface")
	await rig._study_point(e.pos,.416,1.287,13.8,.41)
	await rig.key(KEY_F3)
	await rig._lab_key("Ruin")
	await rig.key(KEY_F3)
	var last=group.members[1]
	await rig._frozen_click(game.camera.unproject_position(last.global_position+Vector3.UP))
	rig.check(not sim.entities.has(e.id) and not game.nodes.has(e.id) and field.entries.size()==5,
		"Transfer remaining four on full loss without duplicate remains")
	for i in 16: lab.step_once()
	await rig.draw(22)
	await rig.shot("together")
	for i in 201: lab.step_once()
	await rig.draw(212)
	var done=0
	for part in field.entries:
		if part.finished: done+=1
	rig.check(done==5,"Five final poses, %d asleep"%done)
	await rig.shot("resting")
	await rig._study_point(e.pos,-.63,.266,9.93,.387)
	await rig.shot("line")


func _field():
	await rig.choose("Sandbox")
	await rig._field_ready("play")
	await _placed()
	if rig.game.hidden: await rig.key(KEY_F3)
	await rig.key(KEY_P)
	await rig.draw(6)
	await rig.choose("Change setup")
	await rig.choose("Leave")
	await rig._field_ready("brief")


func run(test):
	rig=test
	if "--sandbox-floor" in rig.args:
		await _field()
		return
	await rig.choose("Unit viewer")
	await rig.draw(9)
	v=rig.game.studies
	if not v:
		rig.check(false,"Enter foot viewer")
		return
	if not v.clean: await rig.key(KEY_F3)
	if rig.game.gfx.night_vision: await rig.key(KEY_F7)
	if "--motion" in rig.args: await _motion()
	else:
		await _sequence()
		await _brace_review()
	await rig.key(KEY_ESCAPE)
	await rig.draw(5)
