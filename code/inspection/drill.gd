extends RefCounted
# [FICTIONAL] The normal model viewer runs its own clock, camera and route.
var rig
var v

func _frames(actor):
	return [v.stream,actor.global_transform,actor.frames.duplicate(),actor.gear.model.transform,
		actor.pack_lag,actor.swing,actor.transfer.amount,actor.left.foot,actor.right.foot]

func _until(at:float):
	var ticks=ceili(maxf(.0,at-v.stream)*30.)
	if ticks: await rig.draw(ticks)

func _angle(turn:float,zoom:float,elevation:float):
	v.theta=turn
	v.zoom=zoom
	rig.game.camera.elevation=elevation
	v._reframe=true
	rig.game.camera.cut()

func _take(tag:String,start:float,stop:int,turn:float,zoom:float,elevation:float):
	_angle(turn,zoom,elevation)
	await _until(start)
	await rig.draw(4)
	await rig._clip(tag,stop)

func run(inspection):
	rig=inspection
	await rig.choose("Unit viewer")
	await rig.draw(9)
	v=rig.game.studies
	if not v:
		rig.check(false,"Unit viewer"); return
	rig.check(v.drill_key.visible and not v.drill,"Walking subject has a drill")
	await rig.click(v.drill_key.get_global_rect().get_center())
	var actor=v.model.members[0]
	rig.check(v.drill and actor.speed<.01 and v.stride_key.caption=="Pace","Start the course at ease")
	await rig.shot("course")
	await rig.key(KEY_F3)
	if "--motion" in rig.args:
		await _take("section",.18,152,-.45,.85,.136)
		await rig.key(KEY_2)
		await rig.key(KEY_H)
		await _take("side",.15,125,1.86,2.39,.055)
		await rig.key(KEY_3)
		await rig.key(KEY_H)
		v.crop=Vector2(.0,.201)
		await _take("step",2.94,106,.047,1.76,.084)
		await rig.key(KEY_4)
		await _take("turn",.61,101,3.08,.875,.215)
		await rig.key(KEY_ESCAPE)
		return
	_angle(-.54,.729,.132)
	await _until(.94)
	rig.check(actor.transfer.shot and actor.transfer.shot.launch and actor.transfer.amount>.1,"Recorded launch over live strides")
	await rig.shot("launch")
	await rig.key(KEY_SPACE)
	var snapshot=_frames(actor)
	await rig.key(KEY_H)
	_angle(-.845,1.97,.094)
	await rig.draw(7)
	rig.check(v.gear_mode and snapshot==_frames(actor),"The lens can change on a frozen launch")
	await rig.shot("held")
	await rig.key(KEY_F3)
	await rig.click(v.modes[1].get_global_rect().get_center())
	var now=v.stream
	await rig.draw(12)
	rig.check(absf(v.stream-now-.2)<.003,"Half-speed movement")
	await rig.click(v.modes[2].get_global_rect().get_center())
	await rig.key(KEY_F3)
	await rig.key(KEY_H)
	await _until(2.27)
	await rig.shot("cut")
	var turn=actor.heading
	await _until(2.97)
	await rig.shot("return")
	rig.check(absf(angle_difference(turn,actor.heading))>.16,"Bend changes facing")
	await _until(3.92)
	await rig.shot("catch")
	await _until(5.12)
	rig.check(actor.speed<.12 and actor.left.bearing and actor.right.bearing,"Weight settles on both feet")
	await rig.shot("settle")
	await _until(6.46)
	rig.check(actor.speed>.51 and actor.speed<2.,"Restart at a walk")
	await rig.key(KEY_V)
	rig.check(not v.drill and v.stride_mode==0 and v.stride_key.caption=="Auto","Normal viewer restored")
	await rig.key(KEY_V)
	await rig.key(KEY_M)
	rig.check(not v.drill and v.stride_mode==1,"Pace control exits the course")
	await rig.key(KEY_RIGHT)
	await rig.key(KEY_RIGHT)
	rig.check(v.shell==2 and v.drill_key.visible and v.drill_key.caption=="Fire" and
		not v.drill and not v.stride_key.visible,"Tank replaces the movement drill with its own fire control")
	await rig.key(KEY_V)
	rig.check(v.firing and not v.drill,"Tank firing uses no foot course")
	await rig.key(KEY_LEFT)
	rig.check(not v.firing and v.drill_key.caption=="Drill" and v.stride_key.visible,
		"Foot controls return without a firing state")
	await rig.key(KEY_F3)
	await rig.key(KEY_ESCAPE)
	rig.check(rig.game.mode=="brief" and rig.game.sim.time==0.,"The exercise leaves the match untouched")
