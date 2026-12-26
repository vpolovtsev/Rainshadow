extends "res://tests/groundfall.gd"
# [FICTIONAL] Revisit separated losses from a section which moved before
# its final hit. Check appearance-only reveal, silence and later regrading.

const FAR=Vector3(799.,.0,210.)
var elapsed=0
var total=0
var worst=.0


func _scout(game,point,company):
	game.intel.reset()
	game.intel._observe({pos=point,team=0},7.)
	game.step(.0)
	var seen=0
	for event in game.events:
		if event.type=="discovery":
			company.discover(event)
			seen+=event.count-event.left
		else: failures+=1
	game.events.clear()
	return seen


func _losses(side:int,design:int):
	var game=Match.new()
	game.setup(CONFIG,false)
	game.entities.clear()
	game.events.clear()
	game.intel.reset()
	game.tick=12
	var beginning=Vector2(-18.,-7.)
	var end=Vector2(22.,13.)
	var owner=game.players[1].duplicate()
	owner.faction=side
	var unit=game.create(owner,design,false,beginning,.147)
	var amount=unit.count
	var dummy=art.spawn(unit)
	var shape={}
	for actor in dummy.members:
		shape[actor.carriage]=[actor.build,actor.lead_hand,actor.gear.kit,actor.offset_time]
	dummy.free()
	var company=Company.new()
	root.add_child(company)
	company.setup(game,null,self,[art,art])
	var field=company.fallen
	field.contact.connect(contact)
	var start_credits=game.players[0].credits
	map=1
	game.damage(unit,unit.max_hp*.045)
	expect(game.unseen_cuts.is_empty() and not unit.visible,"Surviving hidden hit leaves no marker")
	game.damage(unit,unit.max_hp*.412,Vector3.INF,Vector3.BACK)
	var left=unit.count
	var previous=amount-left
	unit.pos=end
	unit.yaw=-1.83
	unit.vel=Vector2(.64,-1.57)
	game.damage(unit,unit.max_hp,Vector3.INF,Vector3.RIGHT)
	game._purge()
	game.step(.0)
	var ok=not game.entities.has(unit.id) and game.events.is_empty() and game.unseen_cuts.size()==2
	for event in game.unseen_cuts:
		ok=ok and event.quiet and not event.has("spec") and not event.has("unit") and not event.has("hp")
	expect(ok and field.entries.is_empty() and field.promised.is_empty(),"No intelligence, live object or voice before ground discovery")
	expect(_scout(game,end,company)==left and game.unseen_cuts.size()==1,"A scout finds only the final location")
	field.advance(1.,FAR)
	expect(field.entries.is_empty() and field.promised.size()==1,"No skinning for an off-camera discovery")
	var before=Time.get_ticks_usec()
	field.advance(.033,Vector3.ZERO)
	expect(field.entries.size()==mini(left,field.DISCOVER_LIMIT),"Deferred arrivals respect the display budget")
	for i in 4: field.advance(.033,Vector3.ZERO)
	elapsed+=Time.get_ticks_usec()-before
	ok=field.entries.size()==left and field.moving.is_empty()
	for entry in field.entries:
		var at=entry.center()
		ok=ok and Vector2(at.x,at.z).distance_to(end)<3.35
	expect(ok and _scout(game,end,company)==0,"First location remains out of sight and a repeated visit makes no copy")
	expect(_scout(game,beginning,company)==previous and game.unseen_cuts.is_empty(),"Later patrol finds the earlier losses at the old position")
	before=Time.get_ticks_usec()
	for i in 4: field.advance(1./30.,Vector3.ZERO)
	elapsed+=Time.get_ticks_usec()-before
	total+=amount
	ok=field.entries.size()==amount and field.promised.is_empty() and field.moving.is_empty()
	for entry in field.entries:
		var actor=entry.actor
		var match_build=shape.get(actor.carriage)==[actor.build,actor.lead_hand,actor.gear.kit,actor.offset_time]
		shape.erase(actor.carriage)
		worst=minf(worst,gaps(entry))
		ok=ok and match_build and entry.finished and entry.gear.asleep() and entry.gear.piece.top_level
		ok=ok and not actor.has_meta(&"member") and actor.gear.costume==side
	expect(ok and shape.is_empty(),"Each member retains one uniform, build, pack and loose item in the correct faction")
	if field.entries.is_empty():
		company.free()
		return
	var old=field.entries[0]
	var site=old.center()
	center=Vector2(site.x,site.z)
	map=2
	field.settle(center,1.8)
	field.advance(8.,Vector3.ZERO)
	expect(old.finished and old.center().y<site.y-.17 and cues.is_empty(),"A revealed body follows a later cut without old audio")
	expect(game.entities.is_empty() and company.roots.is_empty() and company.frames.is_empty()
		and game.players[0].credits==start_credits,"No new formation, selection, income or map presence")
	company.free()


func _shelters():
	var game=Match.new()
	game.setup(CONFIG,false)
	game.entities.clear()
	game.intel.reset()
	game.events.clear()
	var person=game.create(game.players[1],0,false,Vector2(-9.,4.),.253)
	person.room=91
	game.damage(person,person.max_hp*.44)
	expect(game.unseen_cuts.is_empty(),"Indoor losses do not place an actor on the roof or the street")
	person.room=0
	var patrol=game.create(game.players[1],0,false,Vector2(18.,.0),.39)
	patrol.room=92
	patrol.dug_in=true
	var company=Company.new()
	root.add_child(company)
	company.setup(game,null,self,[art,art])
	game.damage(patrol,patrol.max_hp*.76)
	var count=patrol.spec.count-patrol.count
	var n=_scout(game,patrol.pos,company)
	for i in 4: company.fallen.advance(.0,Vector3.ZERO)
	var ok=n==count and company.fallen.entries.size()==count
	for injury in company.fallen.entries:
		ok=ok and not injury.channel.is_empty() and injury.channel.at==patrol.pos and injury.finished
	expect(ok,"Open trench discoveries use stations in the channel")
	company.free()


func _mixed():
	var game=Match.new()
	game.setup(CONFIG,false)
	game.entities.clear()
	game.intel.reset()
	game.events.clear()
	var company=Company.new()
	root.add_child(company)
	var unit=game.create(game.players[1],0,false,Vector2(3.,-4.),.0)
	unit.visible=true
	game.tick=12
	map=0
	company.setup(game,null,self,[art,art])
	company.place(1.)
	company.pose_subject(unit.id,.033,.0,3.)
	var first=company.roots[unit.id].members[0]
	game.damage(unit,unit.max_hp*.234,first.global_position+Vector3.UP)
	company.snapshot()
	var field=company.fallen
	expect(unit.count==4 and field.entries.size()==1 and field.entries[0].actor==first,"Witnessed first loss selects the front member")
	unit.visible=false
	company.snapshot()
	var position=unit.pos+Vector2(18.,-.53)
	unit.pos=position
	game.damage(unit,unit.max_hp*.201)
	company.snapshot()
	unit.visible=true
	unit.pos+=Vector2(.0,21.)
	company.snapshot()
	company.place(1.)
	company.pose_subject(unit.id,.033,.0,3.)
	game.damage(unit,unit.max_hp)
	game._purge()
	for event in game.events:
		if event.type=="lost": company.lost(event)
	game.events.clear()
	company.snapshot()
	expect(field.entries.size()==4 and _scout(game,position,company)==1,"Discover the intermediate loss after the last visible one")
	field.advance(.033,Vector3.ZERO)
	var seen_slots={}
	for item in field.entries: seen_slots[item.actor.carriage]=true
	expect(field.entries.size()==5 and seen_slots.size()==5 and field.entries[-1].actor.carriage==4,
		"The same uniform never appears in two places after a loss of sight")
	company.free()


func _contact():
	# A unit gets its first detection and a hit before the scene has
	# received a single snapshot containing the visible members.
	for survived in [true,false]:
		var game=Match.new()
		game.setup(CONFIG,false)
		game.entities.clear()
		game.intel.reset()
		game.events.clear()
		game.tick=18
		var company=Company.new()
		root.add_child(company)
		var enemy=game.create(game.players[1],0,false,Vector2(13.,.0),.0)
		var observer=game.create(game.players[0],0,false,Vector2(13.,4.),.0)
		var count=enemy.count
		company.setup(game,null,self,[art,art])
		enemy.charge[0]=99
		game.intel.refresh(game)
		expect(enemy.visible and not company.frames.has(enemy.id),"A new contact has no displayed actor yet")
		game.damage(enemy,enemy.max_hp*.46,Vector3.INF,Vector3.BACK)
		if not survived:
			game.damage(enemy,enemy.max_hp,Vector3.INF,Vector3.BACK)
			game._purge()
		# A simultaneous witnessed loss on the observer must not be
		# mistaken for a second discovery when both are new.
		var witness=company.roots[observer.id].members[4]
		company.place(1.)
		company.pose_subject(observer.id,.033,.0,4.)
		game.damage(observer,observer.max_hp*.219,witness.global_position)
		for event in game.events:
			if event.type=="discovery": company.discover(event)
			if event.type=="lost": company.lost(event)
		company.snapshot()
		company.place(1.)
		var field=company.fallen
		for i in 4: field.advance(.0,Vector3.ZERO)
		var slots={}
		var own=0
		for body in field.entries:
			if body.actor==witness: own+=1
			elif body.finished: slots[body.actor.carriage]=true
		var remaining=enemy.count if survived else 0
		var ok=company.frames.has(enemy.id)==survived and game.unseen_cuts.is_empty()
		if survived:
			company.pose_subject(enemy.id,.04,.0,4.)
			for member in company.roots[enemy.id].members:
				if member.visible: ok=ok and not slots.has(member.carriage)
		expect(ok and own==1 and slots.size()==count-remaining and field.entries.size()==slots.size()+1,"First-sighting losses persist exactly once, surviving section %s"%survived)
		company.free()


func _run():
	Book.configure()
	_contact()
	_shelters()
	_mixed()
	for side in 4:
		for design in [0,1]: _losses(side,design)
	print(total," discovered, microseconds per performer ",elapsed/maxi(total,1)," lowest ",worst)
	expect(total==32 and worst>-.032,"Four forces keep the loose kit and uniform on the visible ground")
	await process_frame
	print("END failures=",failures)
	quit(int(failures>0))
