extends "res://code/inspection/drill.gd"
# [FICTIONAL] The actual F4 playback controls, motion and field clock.
func _wait(at:float):
	await _until(at)
	await rig.draw(1)

func _still(label:String,side:float,r:float,up:float):
	_angle(side,r,up)
	await rig.draw(5)
	await rig.shot(label)

func _capture(key:String):
	var actor=v.model.members[0]
	await rig.key(KEY_H)
	rig.check(v.gear_mode and v.low_walk and v.stride_key.caption=="Pace","Follow the full low walk "+key)
	var angle=[-.323,1.826,.244,-.861][v.faction]
	_angle(angle,2.43,.063)
	await _wait(.332)
	var origin=actor.global_position
	var high=actor.eye_line()
	var left=actor.left.foot
	var right=actor.right.foot
	await rig.shot(key+"-up")
	await _wait(1.68)
	await rig.shot(key+"-low")
	rig.record("Drop %s  eye %.5f  centre %.5f  feet %.6f / %.6f  curve %.4f"%[
		key,high.y-actor.eye_line().y,origin.distance_to(actor.global_position),left.distance_to(actor.left.foot),
		right.distance_to(actor.right.foot),actor.posture.down])
	rig.check(origin==actor.global_position and left==actor.left.foot and right==actor.right.foot and
		actor.left.bearing and actor.right.bearing,"Two planted soles through descent "+key)
	var drop=high.y-actor.eye_line().y
	rig.check(actor.posture.down==1. and drop>.153 and drop<.319,"Complete descent and eye height "+key)
	await _wait(3.02)
	await rig.shot(key+"-step")
	rig.check(actor.speed>.72 and actor.posture.caution>.87,"Mid-stride in cover "+key)
	await rig.key(KEY_SPACE)
	var poses=_frames(actor)
	await _still(key+"-hands",-1.102,1.303,.164)
	rig.check(poses==_frames(actor),"Hands and pack freeze on the same frame "+key)
	await rig.key(KEY_SPACE)
	await _wait(6.99)
	rig.check(actor.posture.action>.94 and actor.left.bearing and actor.right.bearing,"Hold after last step "+key)
	await rig.key(KEY_SPACE)
	await _still(key+"-stock",1.711,1.326,.103)
	await _still(key+"-watch",-.182,1.38,.127)
	await _still(key+"-bent",-.752,2.493,.086)
	await rig.key(KEY_SPACE)
	await _wait(10.742)
	rig.check(actor.posture.down==.0 and actor.posture.caution==.0 and actor.eye_line().y>high.y-.111,
		"Rise and lower both hands "+key)

func run(inspection):
	rig=inspection
	await rig.choose("Unit viewer")
	await rig.draw(9)
	v=rig.game.studies
	rig.check(v.low_key.visible and not v.low_walk,"Infantry has the cover rehearsal")
	await rig.click(v.low_key.get_global_rect().get_center())
	rig.check(not v.drill and v.low_walk and v.stride_key.caption=="Pace","Low walk replaces the circuit")
	await rig.shot("controls")
	await rig.key(KEY_F3)
	if "--motion" in rig.args:
		await _film()
	else:
		for i in 4:
			if i>0: await rig.key(KEY_1+i)
			await _capture(str(i))
		await rig.key(KEY_H)
		await rig.key(KEY_RIGHT)
		await _wait(3.462)
		await _still("cases",.333,.614,.14)
		rig.check(v.low_walk and v.model.members[0].gear.kit=="case","Case shares the footwork")
		await rig.key(KEY_U)
		rig.check(not v.low_walk and not v.drill and v.stride_mode==0,"Ordinary pace returns")
		await rig.key(KEY_U)
		await rig.key(KEY_V)
		rig.check(v.drill and not v.low_walk,"Drill replaces cover")
		await rig.key(KEY_U)
		rig.check(not v.drill and v.low_walk,"Cover replaces drill")
		await rig.key(KEY_M)
		rig.check(v.stride_mode==1 and not v.low_walk,"M restores the pace control")
		await rig.key(KEY_U)
		await rig.key(KEY_RIGHT)
		rig.check(v.shell==2 and not v.low_key.visible and not v.low_walk,"Vehicle controls have their own shortcut")
	await rig.key(KEY_ESCAPE)
	rig.check(rig.game.mode=="brief" and rig.game.sim.time==0.,"Display leaves the match untouched")

func _film():
	await rig.key(KEY_H)
	await _take("drop",.146,121,-.643,2.51,.057)
	await rig.key(KEY_2)
	await _take("approach",.93,137,-.386,.685,.118)
	await rig.key(KEY_3)
	await rig.key(KEY_H)
	await _take("load",2.393,107,-1.04,1.48,.124)
	await rig.key(KEY_4)
	await rig.key(KEY_H)
	await _take("look",5.27,117,1.683,1.359,.092)
	await rig.key(KEY_1)
	await rig.key(KEY_H)
	await _take("rise",7.56,118,-.38,2.56,.086)
