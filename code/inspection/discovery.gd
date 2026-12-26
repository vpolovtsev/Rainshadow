extends RefCounted
# [FICTIONAL] Run a normal match's observation gate on a held Sandbox
# frame. Move the scout between two losses without a stray combat tick.
var rig
var sim
var game
var field
var lab
var sounds=0


func _heard(_p,_cue,_rate):
	sounds+=1


func _observe(p:Vector2):
	# Suspend omniscient picking only for the synchronous discovery tick.
	sim.sandbox=null
	sim.intel.reset()
	if p.is_finite(): sim.intel._observe({pos=p,team=0},7.)
	sim.step(.0)
	sim.sandbox=lab
	game._publish_actions(false)


func _mean(index:int,fallback:Vector2):
	if field.entries.size()<=index: return fallback
	var p=Vector3.ZERO
	for i in range(index,field.entries.size()): p+=field.entries[i].center()
	return Vector2(p.x,p.z)/(field.entries.size()-index)


func _view(at:Vector2,angle:float,pitch:float,range_m:float,name:String):
	rig._district_view(at,.192,range_m,angle,pitch)
	await rig.draw(13)
	if name: await rig.shot(name)


# [FICTIONAL] Observe an actual doorway in the short interval between
# accepting occupancy and the last walker clearing the porch.
func _door():
	var company=game.company
	var room=sim.quarters.rooms[2]
	var section=sim.entities[3]
	var reason=sim.shelter(section.id,"enter",room.id)
	rig.check(reason.is_empty(),"Approach the barracks "+reason)
	if reason: return
	var at=room.threshold+room.front*.75
	var look=room.yaw+PI-.79
	rig._district_view(at,.879,6.14,look,.327)
	section.pos=section.dest
	game._publish_actions()
	company.place(1.)
	var actor=company.frames[section.id]
	for person in actor.node.members: person.waiting=true
	company.pose_subject(section.id,1./30.,game._elapsed,4.)
	sim.quarters.advance(sim,section)
	game._publish_actions()
	company.place(1.)
	var path=actor.passage
	rig.check(path!=null,"Live entrance is aligned")
	if not path: return
	game.action("lab_rate",3)
	var chosen=null
	for tick in 141:
		await rig.draw()
		for person in actor.node.members:
			if not person.is_visible_in_tree() or person.waiting: continue
			var ahead=room.front.dot(person.location-room.threshold)
			if ahead<.32 or ahead>.78: continue
			chosen=person
			break
		if chosen: break
	lab.hold(true)
	rig.check(chosen!=null,"Member reaches the steps")
	if not chosen: return
	await rig.draw(8)
	await rig.shot("door-before")
	var n=field.entries.size()
	var members=section.count
	sim.damage(section,section.max_hp*.228,chosen.global_position+Vector3.UP)
	game._publish_actions(false)
	rig.check(field.entries.size()==n+1 and field.entries.back().actor==chosen,"The walker on the step keeps the original rig")
	if field.entries.size()!=n+1: return
	var fallen=field.entries.back()
	game.action("lab_rate",3)
	await rig.draw(17)
	lab.hold(true)
	await rig.draw(6)
	await rig.shot("door-fall")
	game.action("lab_rate",4)
	await rig.draw(106)
	lab.hold(true)
	await rig.draw(12)
	await rig.shot("door-after")
	var mark=fallen.center()
	var p=Vector2(mark.x,mark.z)
	var level=path.height(p)
	rig.record("Final position %s   step %.3f   soil %.3f"%[mark,level,game.terrain.height(p)])
	rig.check(fallen.finished and chosen.is_visible_in_tree() and fallen.threshold==path.steps and mark.y>level-.063 and mark.y<level+.76,"One member stays on the outside steps")
	rig.check(section.room==room.id and section.count==members-1 and path.finished and path.passed==section.count and not actor.passage and not chosen in actor.node.members,"The others finish their walk and close the door")
	await _view(p,room.yaw+PI+.61,.596,4.52,"porch")


func run(owner):
	rig=owner
	game=rig.game
	var saved=game.cfg.duplicate()
	game.cfg.region=0
	game.cfg.seed=17091
	game.cfg.start_seed=0
	game.cfg.players=2
	game.cfg.weather=1
	game.cfg.light=1
	game.cfg.day_minutes=0
	await game._load_field(false,true)
	sim=game.sim
	lab=sim.sandbox
	lab.hold(true)
	game.set_hour(16.37)
	game.hidden=true
	game._update_ui()
	field=game.company.fallen
	field.contact.connect(_heard)
	var yaw=sim.home_yaw
	var a=sim.starts[0]+Vector2(-22,-23).rotated(-yaw)
	var b=a+Vector2(.0,-16.).rotated(-yaw)
	var n=sim.entities.size()
	var funds=sim.players[0].credits
	var unit=sim.create(sim.players[1],0,false,a,yaw)
	var expected=unit.count
	unit.vel=Vector2(.0,-1.491).rotated(-yaw)
	var start=game._elapsed
	sim.damage(unit,unit.max_hp*.47,Vector3.INF,Vector3(.1,.0,.3))
	var left=unit.count
	unit.pos=b
	unit.yaw=yaw+.692
	sim.damage(unit,unit.max_hp,Vector3.INF,Vector3(.36,.0,-.06))
	sim._purge()
	_observe(Vector2.INF)
	var patch=a+Vector2(.454,.831).rotated(-yaw)
	await _view(patch,yaw+1.33,.735,8.79,"unseen")
	rig.check(sim.unseen_cuts.size()==2 and field.entries.is_empty() and field.promised.is_empty(),"Unseen fighting leaves no displayed marker")
	_observe(a)
	await rig.draw(11)
	await rig.shot("first")
	rig.check(field.entries.size()==expected-left and sim.unseen_cuts.size()==1,"Only first location discovered")
	if not field.entries.is_empty():
		var spot=_mean(0,a)
		await _view(spot,yaw+.13,.479,5.65,"kit")
	var found=field.entries.size()
	_observe(b)
	await rig.draw(7)
	await _view(_mean(found,b),yaw-.647,.85,9.33,"second")
	_observe(a)
	await _view(patch,yaw+1.33,.735,8.79,"again")
	var quiet=field.moving.is_empty() and sounds==0 and start==game._elapsed
	var ok=true
	for entry in field.entries:
		ok=ok and entry.actor.is_visible_in_tree() and entry.finished and entry.gear.asleep()
	rig.check(quiet and ok and field.entries.size()==expected,"One settled pose per person without replayed contact sounds or duplicate arrivals")
	rig.check(not game.nodes.has(unit.id) and sim.entities.size()==n and funds==sim.players[0].credits,"No selectable formation or income created")
	if not field.entries.is_empty():
		var old=field.entries[0]
		var anchor=old.center()
		lab.impact=1
		lab.fire(sim,Vector2(anchor.x,anchor.z))
		game.action("lab_rate",5)
		await rig.draw(55)
		lab.hold(true)
		await _view(patch,yaw+1.33,.735,12.35,"regraded")
		rig.check(old.center().y<anchor.y-.19 and old.finished and sounds==0,"Later excavation reaches the same person without an old landing sound")
	await _door()
	game.cfg=saved
	await game._load_field(true)
	await rig.draw(6)
