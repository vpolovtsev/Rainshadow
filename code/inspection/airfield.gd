extends RefCounted
# [FICTIONAL] The actual Sandbox input, pause clock, air presentation and
# field. Keep running the camera while one airborne body is held in place.
const Pick=preload("res://code/sandbox_pick.gd")
var rig
var game
var lab


func _target(e,part):
	for mark in [Vector3(1.58,.01,.51),Vector3(-1.47,.22,.0),Vector3(.0,.0,-2.),Vector3.ZERO,Vector3(.0,-.54,.0)]:
		var p=game.camera.unproject_position(part.to_global(mark))
		var hit=Pick.mark(game,p,game.camera.ground_at(p),false)
		if hit.id==e.id and hit.skin.is_finite(): return [p,hit]
	return []


# A single scar can be indexed in more than one terrain cell.
func _cuts(p:Vector2) -> int:
	var ground=game.sim.ground
	var key=Vector2i((p/ground.DAMAGE_CELL).floor())
	var n=0
	for scar in ground.scars.get(key,[]):
		if Vector2(scar.x,scar.y).is_equal_approx(p): n+=1
	return n


func _case(k:int,faction:int,p:Vector2):
	var sim=game.sim
	var label=str(k*10+faction)
	game.reset_tool()
	lab.role=k
	lab.force=faction
	var placed=lab.place(sim,p,sim.home_yaw)
	rig.check(placed.is_empty(),"Flight placed "+label+" "+placed)
	if not placed.is_empty(): return
	var e=sim.entities[lab.last]
	await rig.draw(4)
	var air=game.nodes[e.id]
	var relative=-p.normalized()
	var goal=p+relative*89.
	var order=sim.order([e.id],"move",goal)
	rig.check(order.is_empty(),"Order to fly "+label+" "+order)
	lab.hold(false)
	await rig.draw(17)
	await rig.key(KEY_K)
	var mark_at=sim.tick
	rig.check(lab.frozen and e.vel.length()>.5,"Moving subject, clock held "+label)
	await rig._study_point(e.pos,e.yaw+1.382,.27,29.8 if k==8 else 37.,game.company.ALTITUDE[k])
	await rig.key(KEY_F)
	await rig._lab_key("Light")
	var target=_target(e,air.body)
	rig.check(not target.is_empty(),"Visual surface under the cursor "+label)
	if target.is_empty(): return
	await rig.click(target[0])
	await rig.draw(3)
	var paint=air.get_meta(&"surface_wear",{})
	rig.check(not paint.is_empty() and paint.local.distance_to(target[1].skin)<.001 and
		game.company.damage.contact(air).distance_to(target[1].contact)<.021,"Strike in body space "+label)
	await rig.shot(label+"-mark")
	var first_pose=air.body.global_transform
	await rig._lab_key("Ruin")
	await rig.click(target[0])
	await rig.draw(7)
	var loss=air.descent
	rig.check(loss!=null and not sim.entities.has(e.id) and not game.nodes.has(e.id) and
		game.company.remains.has(air),"Handover outside the roster "+label)
	if not loss: return
	var arc=loss.drop
	var before=game.terrain.height(arc.stop)
	var mix=game.atmos.mix
	rig.check(sim.tick==mark_at and arc.index==0 and loss.frame==0 and first_pose.is_equal_approx(air.body.global_transform)
		and loss.spot.distance_to(target[1].skin)<.001,"Held loss is still at the exact strike "+label)
	rig.check(mix.paused and not loss.contact and _cuts(arc.stop)==0,"Audio and terrain held "+label)
	await rig.key(KEY_PERIOD)
	rig.check(sim.tick==mark_at+1 and loss.frame==4 and arc.index==1,"Four contact steps per held tick "+label)
	for i in arc.steps-2: lab.step_once()
	for i in arc.steps+4:
		if lab.queued==0: break
		await rig.draw()
	await rig._study_point(arc.stop,e.yaw+1.73,.347,42.1,2.82)
	rig.check(arc.index==arc.steps-1 and not loss.contact and _cuts(arc.stop)==0,"Final airborne tick "+label)
	await rig.shot(label+"-before")
	await rig.key(KEY_PERIOD)
	await rig.draw(7)
	rig.check(arc.index==arc.steps and loss.contact==arc.steps*4 and _cuts(arc.stop)==1 and
		game.terrain.height(arc.stop)<before-.14 and sim.flights.is_empty(),"Ground and wreck meet on one step "+label)
	var lateral=Vector2(loss.body.touch.x,loss.body.touch.z).distance_to(arc.stop)
	rig.check(lateral<1.5,"First contact within the ground mark %s (%.3f)"%[label,lateral])
	rig.check(mix.held_impacts.has("belly") and mix.held_impacts.belly.key.begins_with("crush") and
		mix.held_impacts.belly.point.distance_to(loss.body.touch)<.01,"One suspended contact cue "+label)
	await rig.shot(label+"-touch")
	var frame=loss.frame
	await rig.draw(6)
	rig.check(loss.frame==frame,"Impact stays still "+label)
	game.action("lab_rate",5)
	for i in 163:
		if loss.finished: break
		await rig.draw()
	await rig.key(KEY_K)
	rig.check(loss.finished and _cuts(arc.stop)==1 and not mix.engines.any(func(a):return a.id==e.id),
		"Full-speed runout without a second explosion "+label)
	rig.check(mix.held_impacts.is_empty() and loss.alight and loss.hearth.point.distance_to(loss.body.point)<5.13,"Ignition followed the sliding body "+label)
	game.speed=lab.LIVE_RATE
	var spot=Vector2(air.position.x,air.position.z)
	await rig._study_point(spot,e.yaw-1.87,.328,35.7,1.65)
	await rig.shot(label+"-rest")


func run(test):
	rig=test
	game=rig.game
	await rig.choose("Sandbox")
	await rig._field_ready("play")
	lab=game.sim.sandbox
	if not lab:
		rig.check(false,"Open Sandbox")
		return
	await rig.key(KEY_K)
	var home=game.sim.starts[0]
	var forward=-home.normalized()
	var side=forward.orthogonal()
	await _case(8,0,home+forward*37.+side*16.)
	await _case(7,2,home+forward*48.-side*21.)
	await rig.key(KEY_P)
	await rig.draw(5)
	await rig.choose("Change setup")
	await rig.choose("Leave")
	await rig._field_ready("brief")
	rig.check(not game.sim.sandbox and game.sim.flights.is_empty(),"Leaving closes all flights")
