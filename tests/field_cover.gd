extends SceneTree
# [FICTIONAL] Field survey, shelter, order, removal and contact invariants.
const Match=preload("res://code/match.gd")
const Book=preload("res://code/book.gd")
const Terrain=preload("res://code/terrain.gd")
const Hamlet=preload("res://code/hamlet.gd")
const Layout=preload("res://code/sim/field_layout.gd")
const Cover=preload("res://code/sim/field_cover.gd")
const Encounters=preload("res://code/sim/encounters.gd")
var failures=0

func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1


func _initialize(): call_deferred("exercise")


func _game(zone=0,n=2,number=231,lab=true):
	var game=Match.new()
	game.setup({faction=0,players=n,ffa=false,light=1,weather=1,seed=number,region=zone},lab)
	return game


func _map(zone,n,number):
	var sim=_game(zone,n,number)
	var land=Terrain.new()
	root.add_child(land)
	land.setup(sim)
	var village=Hamlet.new()
	root.add_child(village)
	village.setup(sim,land)
	sim.set_obstacles([])
	var ground=sim.ground
	var start=Time.get_ticks_msec()
	var holes=Layout.survey(sim,land,village.yards.clearings)
	var delay=Time.get_ticks_msec()-start
	var field=ground.field
	var valid=holes.size()==field.records.size()
	var total=[0,0,0]
	var variants=[{}, {}, {}]
	var reserve=INF
	var digest=0
	for item in field.records:
		var p=item.spot
		digest=hash([digest,p,item.variant,item.kind,item.angle,item.size])
		total[item.kind]+=1
		variants[item.kind][item.variant]=true
		reserve=minf(reserve,land.verge(p))
		if land.verge(p)<1.11 or item.region!=zone or absf(p.x)>sim.half-7. or absf(p.y)>sim.half-7.: valid=false
		for base in sim.starts:
			if p.distance_to(base)<51.: valid=false
		for s in sim.sectors:
			if p.distance_to(s.pos)<s.radius+3.: valid=false
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,Vector2.ZERO,sim.orbit.works))<8.: valid=false
		if item.kind==Cover.STONE:
			if ground.open(p) or ground.open(p,true) or item.collider: valid=false
		elif not ground.crossing.shapes.has(item.collider): valid=false
		if item.box!=holes[item.id] or item.id>=field.records.size(): valid=false
	for k in 3:
		if total[k]<18 or variants[k].size()<4: valid=false
	check(valid,"%s/%d seed %d   %s  groups %d  margin %.2f  %d ms"%[Book.REGIONS[zone],n,number,str(total),field.group_count,reserve,delay])
	village.free()
	land.free()
	return digest


func _shot(game,firer,section):
	section.hp=section.max_hp
	section.count=section.spec.count
	var expected=Encounters.resolve(firer,section,firer.spec.damage*(1.08 if firer.linked else 1.),game.tick)
	Encounters._pressure(game,firer,section.pos,section)
	return (section.max_hp-section.hp)/expected


func _forces(game,kind,region):
	var ground=game.ground
	var angle=.753+region*.334
	var pos=Vector2(-83.,32.)
	var rows=ground.field.place(ground,pos,angle,kind,region)
	var wall=rows[floori(rows.size()*.5)]
	ground.rebuild(game.entities)
	var point=pos+wall.rear*17.
	var unit=game.create(game.players[0],0,false,point,angle)
	var order=Cover.approach(ground,wall,point)
	var ok=order.is_finite() and wall.rear.dot(order-pos)>.0 and ground.open(order)
	if not ok: return false
	var target=game.create(game.players[1],0,false,pos-wall.rear*17.,angle+PI)
	if not game.seek_cover(unit.id,wall,order).is_empty(): return false
	for i in 780:
		game.step(1./30.)
		if unit.order=="stop" and unit.vel.length()<.01: break
	if unit.pos.distance_to(order)>.626 or unit.screen!=wall.id: return false
	Encounters._terrain(game,unit,[])
	var scale=Book.rules[Cover.FIELDS[kind]]
	ok=ok and absf(_shot(game,target,unit)-scale)<.00001 and is_equal_approx(unit.cover,scale)
	target.pos=point
	ok=ok and absf(_shot(game,target,unit)-1.)<.00001
	target.pos=pos-wall.rear*17.
	if kind==Cover.STONE:
		var route=ground.route(point,target.pos,true)
		var previous=point
		ok=ok and not route.is_empty() and route[-1].distance_to(target.pos)<.01
		for turn in route:
			for block in rows:
				var closest=Geometry2D.get_closest_point_to_segment(block.spot,previous,turn)
				if Cover.near_sq(block,closest)<2.7*2.7: ok=false
			previous=turn
		game.blast(pos,9.)
		ok=ok and wall.active and not ground.open(pos,true) and not ground.open(pos)
	else:
		var tank=game.create(game.players[0],2,false,point,angle)
		var step=-wall.rear*19.5
		tank.pos=point+step
		tank.vel=step*.36
		game.events.clear()
		ground.crossing.sweep(game,tank,point,angle)
		ok=ok and not wall.active and rows[0].active and rows[-1].active
		ok=ok and not ground.crossing.shapes.has(wall.collider)
		ok=ok and absf(_shot(game,target,unit)-1.)<.00001
		var n=0
		for event in game.events:
			if event.type=="roll" and event.kind==&"field": n+=1
		ok=ok and n>=1 and n<rows.size()
		var side=rows[0]
		ok=ok and is_equal_approx(ground.protection(side.spot+wall.rear*1.93,side.spot-wall.rear*10.),scale)
		var pruned=game.blast(side.spot,.81,"ground",null,true)
		ok=ok and not side.active and not pruned.field.is_empty() and rows[-1].active
		ground.field.remove_plot(ground,rows[-1].box)
		ok=ok and not rows[-1].active
	game.order([unit.id],"stop",unit.pos)
	return ok and unit.screen==-1


# [FICTIONAL] Measure the swept hull while steering past a fixed object,
# not just the polyline returned by the grid.
func _detours(zone:int,variant=0):
	var game=_game(zone)
	var ground=game.ground
	var center=Vector2(-83.31,32.43)+Vector2(variant*.5431,variant*.327)
	var yaw=.753+zone*.334 if not variant else variant*PI*.0625
	var rows=ground.field.place(ground,center,yaw,Cover.STONE,zone)
	ground.rebuild(game.entities)
	var boxes=[]
	for item in rows:
		var box=preload("res://code/sim/crossing.gd").Shape.new()
		box.spot=item.spot
		box.right=item.axis
		box.back=item.rear
		box.half=item.half
		boxes.append(box)
	var motion=preload("res://code/sim/motion.gd")
	for design in ([2,3,13] if not variant else [2,13,14]):
		var unit=game.create(game.players[0],design,false,center+Vector2(20,0),yaw)
		var profile=ground.crossing.frame(unit)
		var blocked=0
		var cuts=0
		var ticks=0
		for j in 16:
			var angle=j*TAU/16.+.071
			var offset=motion.forward(angle)*17.
			unit.pos=center-offset
			unit.yaw=angle
			unit.vel=Vector2.ZERO
			unit.surface=1.
			unit.flow=Vector2.ZERO
			motion.assign(unit,"move",center+offset,0,game.tick)
			var crossed=false
			for tick in 765:
				game.tick+=1
				motion.step(game,unit,1./30.)
				ticks+=1
				var f=motion.forward(unit.yaw)
				for box in boxes:
					if box.meets(unit.pos,-f.orthogonal(),-f,profile.x,profile.y):
						crossed=true
				if unit.order=="stop" and unit.vel.length()<.01: break
			if crossed: cuts+=1
			if unit.pos.distance_to(center+offset)>.871: blocked+=1
		check(not blocked and not cuts,"Detours %d/%d/%d, %d samples, blocked %d, hull overlaps %d"%[zone,design,variant,ticks,blocked,cuts])


func _corners():
	var ground=_game().ground
	var p=Vector2(-1.27767,-1.25141)
	var q=Vector2(.0,15.)
	var solid=Vector2i(-1,0)
	var ok=ground.clear_path(p,q,true)
	ground.heavy.set_point_solid(solid,true)
	var tangent=Vector2(-2.5,-2.5)
	ok=ok and not ground.clear_path(p,q,true) and not ground.clear_path(q,p,true)
	ok=ok and not ground.clear_path(tangent,Vector2.ZERO,true)
	ok=ok and ground.clear_path(p,q,false) and ground.clear_path(Vector2(.0,-5.),q,true)
	check(ok,"Shortcuts cannot clip a grid corner in either direction, including a diagonal tie")


func _surprise():
	var sim=_game(1,2,49,false)
	var p=Vector2(-47.,6.)
	var field=sim.ground.field
	var item=field.place(sim.ground,p,.0,Cover.FENCE,1,1)[0]
	# Your orders should never reveal remote tracks or blast damage.
	var vehicle=sim.create(sim.players[1],2,false,p+Vector2(2.3,.0),0.)
	vehicle.yaw=PI*.5
	sim.ground.crossing.sweep(sim,vehicle,vehicle.pos,.0)
	var ok=not item.active and not sim.unseen_cuts.is_empty() and sim.unseen_cuts[-1].quiet
	var second=field.place(sim.ground,p+Vector2(4.,5.),.44,Cover.HEDGE,1,1)[0]
	sim.blast(second.spot,1.6)
	ok=ok and not second.active and sim.unseen_cuts[-1].field[0].key==second.id
	check(ok,"Turning hull and blast remove live bays, keeping both reveals deferred in fog")


func _rivals():
	var game=_game(0,2,122,false)
	var brains=preload("res://code/sim/commanders.gd")
	var ground=game.ground
	var pos=Vector2(-142.,71.)
	var squad=game.create(game.players[1],0,false,pos+Vector2(.37,6.17),.0)
	var enemy=game.create(game.players[0],0,false,pos-Vector2(.0,9.),PI)
	var wall=ground.field.place(ground,pos,.0,Cover.HEDGE,0,7)
	game.intel.refresh(game)
	squad.hold=true
	enemy.seen=1
	check(not brains._field_position(game,squad,[squad]),"Computer section ignores a concealed unit")
	enemy.seen=3
	var accepted=brains._field_position(game,squad,[squad])
	check(accepted and squad.screen==wall[3].id and squad.dest.y>pos.y and squad.order=="move","Computer chooses a screened open cell facing the seen opponent")
	game.blast(pos,9.)
	check(not brains._field_position(game,squad,[squad]),"Computer releases an assignment when the cover is gone")


func exercise():
	_corners()
	for zone in 5:
		for variant in (17 if "--long-detours" in OS.get_cmdline_user_args() else 1): _detours(zone,variant)
		var ok=true
		for kind in 3:
			var success=_forces(_game(zone),kind,zone)
			if not success: print("DIFF region=",zone," kind=",kind)
			ok=ok and success
		check(ok,"%s approach, march, front and rear damage, clearance, breach and removal"%Book.REGIONS[zone])
	_surprise()
	_rivals()
	if not "--short-field" in OS.get_cmdline_user_args():
		for zone in 5:
			var first=_map(zone,2,231)
			var other=_map(zone,10,46148)
			if zone==0: check(first==_map(zone,2,231),"Identical layout on repeat survey")
			check(first!=other,"Layout varies")
	print("END failures=",failures)
	quit(1 if failures else 0)
