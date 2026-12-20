extends SceneTree
# [FICTIONAL] Test scenarios exercise invented game rules and effects.

const Match = preload("res://code/match.gd")
const Book = preload("res://code/book.gd")
const Combat = preload("res://code/sim/encounters.gd")
var failures = 0

func expect(ok,label):
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)

func make(n=2,ffa=false):
	var game = Match.new()
	game.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=n,ffa=ffa})
	return game

func presentation():
	var match_test=make()
	var source=match_test.create(match_test.players[0],2,false,Vector2(12.,6.),.0)
	var victim=match_test.create(match_test.players[1],2,false,Vector2(-14.,6.),.0)
	for i in 4:
		source.visible=bool(i&1)
		victim.visible=bool(i&2)
		victim.hp=victim.max_hp
		match_test.events.clear()
		Combat._pressure(match_test,source,victim.pos,victim)
		var visible=match_test.events.filter(func(e): return e.type=="discharge")
		expect(visible.size()==int(i==3) and victim.hp<victim.max_hp,"present combat only when both models are visible %d"%i)
		if not visible.is_empty():
			expect(visible[0].id==source.id and visible[0].pos==victim.pos and visible[0].raised,"discharge records the visible position")
	for unit in [source,victim]:
		match_test.events.clear()
		Combat._pressure(match_test,unit,Vector2.ZERO,null)
		var visible=match_test.events.filter(func(e): return e.type=="discharge")
		expect(visible.size()==int(unit.owner==0),"only publish own ordered ground point %d"%unit.owner)

	# Roof stations follow the same visibility boundary in a normal match.
	for owner in [0,1]:
		var car=match_test.create(match_test.players[owner],13,false,Vector2(3.,9.),.0)
		var other=victim if owner==0 else source
		var cases=0
		for mask in 8:
			car.visible=bool(mask&1)
			other.visible=bool(mask&2)
			var at=other.pos if mask&4 else Vector2(24.,-37.)
			other.hp=other.max_hp
			match_test.events.clear()
			Combat._pressure(match_test,car,at,other if mask&4 else null)
			var events=match_test.events.filter(func(e): return e.type=="discharge")
			var visible=car.visible and (other.visible if mask&4 else owner==0)
			if events.size()!=int(visible): continue
			if visible and (events[0].id!=car.id or events[0].pos!=at or events[0].raised!=bool(mask&4)): continue
			cases+=1
		expect(cases==8,"Patrol contact and ordered points respect visibility for owner %d"%owner)

	# A click may turn the visible section. A hidden target, garrison or
	# enemy order must never give the presentation an observation point.
	for owner in [0,1]:
		var troop=match_test.create(match_test.players[owner],owner,false,Vector2(11.,-4.),.0)
		var other=victim if owner==0 else source
		var cases=0
		for mask in 16:
			troop.visible=bool(mask&1)
			other.visible=bool(mask&2)
			troop.room=12 if mask&4 else 0
			var at=other.pos if mask&8 else Vector2(-30.,12.)
			other.hp=other.max_hp
			match_test.events.clear()
			Combat._pressure(match_test,troop,at,other if mask&8 else null)
			var cues=match_test.events.filter(func(e): return e.type=="discharge")
			var ok=troop.visible and troop.room==0 and (other.visible if mask&8 else owner==0)
			if cues.size()!=int(ok): continue
			if ok and (cues[0].id!=troop.id or cues[0].pos!=at or cues[0].raised!=bool(mask&8)): continue
			cases+=1
		expect(cases==16,"All infantry visibility, building and ground cues for owner %d"%owner)

func _initialize():
	Book.configure()
	presentation()
	var g = make()
	var p = g.players[0]
	var old = p.income
	print("Home ",p.hectares," ha ",p.income," Cr/s")
	expect(old>0,"home funds opening")
	var u = g.entities[3]
	var initial = u.pos
	u.pos += Vector2(137.,-35.)
	g.front.update(g)
	expect(p.income>old and g.front.controls(u.pos,0),"push extends connected income")
	u.pos = initial
	var air = g.create(p,7,false,Vector2.ZERO,0.)
	g.front.update(g)
	expect(is_equal_approx(old,p.income),"withdrawal contracts income and aircraft earn nothing")
	var valid = 0
	for f in 4:
		p.faction = f
		for k in Book.UNITS.size():
			var e = g.create(p,k,false,g.starts[0],.54)
			if e.spec==Book.unit(k,f) and e.max_hp==e.spec.hp and e.design==k: valid+=1
	expect(valid==64,"all faction roster entries resolve")
	var defender = g.entities[4]
	var a = g.entities[8]
	a.pos = defender.pos+Vector2(-sin(defender.yaw),-cos(defender.yaw))*7.
	var front = Combat.resolve(a,defender,12.,12)
	a.pos = defender.pos-(a.pos-defender.pos)
	var rear = Combat.resolve(a,defender,12.,12)
	expect(rear>front and defender.last_hit.zone=="back","facing changes abstract result")
	var base = make()
	var foot = base.entities[3]
	var home = base.entities[2]
	expect(base.shelter(foot.id,"enter",home.id)=="","garrison accepts a foot section")
	for i in 570:
		base.step(1./30.)
		if foot.room: break
	expect(foot.room==home.id,"section entered the building after walking")
	var credits = base.players[0].credits
	expect(base.shelter(foot.id,"fortify")=="" and base.shelter(foot.id,"fortify")!="" and is_equal_approx(credits-base.players[0].credits,35.),"fortify is paid exactly once")
	for i in 184: base.step(1./30.)
	expect(foot.fortified and foot.cover<.4,"occupied building finishes fortification")
	base.damage(home,home.max_hp*.72)
	expect(foot.room==0 and base.ground.open(foot.pos) and not base.quarters.rooms.has(home.id),"breach evacuates occupants")
	for mode in [false,true]:
		var sim = make(10,mode)
		var start = Time.get_ticks_usec()
		for i in 600: sim.step(1./30.)
		print("10 players ",mode," ",sim.entities.size()," actors. Elapsed ",(Time.get_ticks_usec()-start)*.001," ms")
		expect(sim.time>=20. and sim.players[0].income>0,"ten players accrue territory")
	quit(failures)
