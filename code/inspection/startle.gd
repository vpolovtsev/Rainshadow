extends "res://code/inspection/scrap.gd"
# [FICTIONAL] Exercise the same frozen edit alongside several outdoor
# performers. A field clock, a raised shoulder and a rebooted field.
var band
var subject
var person
var point
var start
var where
var branch
var target
var wide
var blink
var position

func _hold_pose(tag:String,n:int):
	var tick=game.sim.tick
	var now=game._elapsed
	lab.hold(false)
	if movie: await rig._clip(tag,n)
	else: await rig.draw(n)
	lab.hold(true)
	await rig.draw(3)
	rig.check(tick+n==game.sim.tick and absf(game._elapsed-now-n/30.)<.001,"Held step "+tag)

func _frame(close:bool,side=0.,r=3.36):
	if close:
		var xz=Vector2(position.x,position.z)
		rig._district_view(xz,position.y-game.terrain.height(xz)-.187,r,point.yaw+PI+side,.071)
	else: rig._district_view(point.at,.995,wide,point.yaw+PI+.451,.143)
	await rig.draw(13)

func _still(tag:String):
	var eye=game.camera.global_transform
	var held=person.rig.get_bone_global_pose(person.bones[4])
	var clock=rig._frame_clock()
	await rig.shot(tag)
	rig.check(eye.is_equal_approx(game.camera.global_transform) and held==person.rig.get_bone_global_pose(person.bones[4]) and
		clock==rig._frame_clock(),"The camera and face hold together "+tag)
	rig.record("%s eye %s forward %s"%[tag,eye.origin,-eye.basis.z])

func _players(faction:int,slot:int,index:int=0):
	lab.force=faction
	lab.role=slot
	point=_road({side=2.81,frame=13.24})
	if point.is_empty(): return false
	used.append(point.at)
	var reason=lab.place(game.sim,point.at,point.yaw)
	rig.check(reason.is_empty(),"Place one formation "+str(point)+" "+reason)
	if not reason.is_empty(): return false
	lab.hold(false)
	await rig.draw(24)
	lab.hold(true)
	var id=lab.last
	subject=game.sim.entities[id]
	band=game.nodes[id]
	person=band.members[index]
	wide=15.4
	position=person.eye_line()
	target=point.at+Vector2(-7.15,2.047).rotated(-point.yaw)
	start=person.rig.get_bone_global_pose(person.bones[4])
	where=subject.pos
	rig.check(person.visible and person.startle==null and not person.waiting,"Fitted formation and inactive expression")
	return true

func _throw():
	rig._district_view(target,0.,43.,.0,1.18)
	await rig.draw(6)
	var clock=rig._frame_clock()
	var count=lab.shots
	await rig._frozen_click(rig.project(target),true)
	var stamps={}
	for actor in band.members:
		if actor.visible and actor.startle:
			stamps[roundi((actor.startle.start-game._elapsed)*1000.)]=true
	rig.check(lab.shots==count+1 and stamps.size()>1 and clock==rig._frame_clock() and subject.pos==where,
		"Shift and Control edit a nearby patch. Distinct reaction clocks "+str(stamps.size()))
	if not person.startle: return false
	branch=person.startle
	blink=person.body.get_instance_shader_parameter(&"startle_time")
	rig.check(start==person.rig.get_bone_global_pose(person.bones[4]) and is_equal_approx(branch.start,blink.x),
		"Initial freeze preserves the whole pose")
	return true

func _poses():
	if not await _players(0,0,1): return
	await _frame(false)
	await _still("row")
	await _frame(true,-.32,2.927)
	await _still("early")
	await _frame(true,.118,1.117)
	await _still("eyes")
	if not await _throw(): return
	var start_at=game._elapsed
	var frames=roundi((branch.start-start_at+.089/branch.rate)*30.)
	await _hold_pose("respond",frames)
	await _frame(true,-.32,2.927)
	await _still("blink")
	var age=(game._elapsed-blink.x)*blink.y
	rig.check(age>.054 and age<.118 and branch.raised[0].y>.003 and person.eye_line().distance_to(position)>.009,
		"Eyes close as the shoulder comes up")
	await _frame(true,.118,1.117)
	await _still("lids")
	await _hold_pose("bend",5)
	await _frame(false)
	await _still("group")
	await _frame(true,-.32,2.927)
	await _still("tuck")
	await _frame(true,1.084,3.77)
	await _still("turn")
	var drop=position.y-person.eye_line().y
	rig.check(branch.hunch>.072 and drop>.05 and subject.pos==where,"Reaction shifts the visible weight by %.3f"%drop)
	await _hold_pose("listen",11)
	await _frame(true,-.32,2.927)
	await _still("look")
	await _frame(false)
	await _still("raise")
	await _hold_pose("back",57)
	await _frame(true,-.32,2.927)
	await _still("returned")
	rig.check(person.startle==null and person.body.get_instance_shader_parameter(&"startle_time").z==.0 and
		subject.pos==where and game.sim.sandbox.frozen,"Brief reaction finishes at the original position")
	rig.check(person.posture.down>.96 and person.posture.action>.97,"The reaction continues into cover")
	await _hold_pose("ease",123)
	rig.check(person.posture.down==.0 and person.posture.action==.0 and subject.pos==where,
		"Rise from cover without a new order")
	if "--short" in rig.args: return
	for other in [[2,10,"reader"],[3,12,"satchel"],[1,1,"load"]]:
		if not await _players(other[0],other[1]): continue
		await _frame(true,.316,4.23)
		await _still(other[2]+"-before")
		if not await _throw(): continue
		await _hold_pose(other[2],10)
		await _frame(true,.316,4.23)
		await _still(other[2]+"-after")

func _movie():
	for card in [[0,0,"crowd",false,.0,0.],[2,10,"paper",true,.306,3.94],[3,12,"strap",true,-.374,2.961],[1,0,"side",true,1.122,4.57]]:
		if not await _players(card[0],card[1]): continue
		await _frame(card[3],card[4],card[5])
		await _hold_pose(card[2]+"-in",16)
		start=person.rig.get_bone_global_pose(person.bones[4])
		if not await _throw(): continue
		await _frame(card[3],card[4],card[5])
		await _still(card[2]+"-start")
		await _hold_pose(card[2],83)
		rig.check(person.startle==null,"Finished "+str(card[2]))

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
	lab.impact=1
	if game.gfx.night_vision: await rig.key(KEY_F7)
	if movie: await _movie()
	else: await _poses()
	rig.check(lab.shots==(1 if "--short" in rig.args else 4),"All field reactions reached")
	game.cfg=original
	await game._load_field(true)
	await rig.draw(6)
	rig.check(game.mode=="brief" and game.sim.time==.0,"Clean exit from the street rehearsal")
