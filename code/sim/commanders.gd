extends RefCounted

# [FICTIONAL] Game rules and numeric assumptions. Unit ratings and economy are in data/balance.json.

const Book = preload("res://code/book.gd")
const Motion = preload("res://code/sim/motion.gd")
const Production = preload("res://code/sim/production.gd")
const Port = preload("res://code/sim/port.gd")

# Use the same prices, placement checks, command delays and observations as
# the player. Different reinforcement cycles give each force its own tempo.
const CYCLE = [
	[2, 10, 4, 1, 3, 12, 7, 11, 9, 8, 13, 15, 14, 0],
	[0, 2, 13, 6, 10, 8, 2, 4, 9, 15, 11, 12, 14],
	[2, 1, 3, 11, 9, 2, 14, 8, 15, 10, 12, 13, 0],
	[0, 14, 2, 10, 5, 3, 6, 14, 8, 13, 15, 12, 11],
]

static func _yard(game, p, kind: int, sites):
	var home = game.starts[p.id]
	var axis = -home.normalized()
	var side = Vector2(-axis.y, axis.x)
	var yaw = Motion.bearing(axis)
	for slot in [Vector2(-20, 0), Vector2(-40, -2), Vector2(40, -2), Vector2(22, -25), Vector2(-22, -25), Vector2(0, -26), Vector2(-58, 0), Vector2(58, 0)]:
		var point = home + side * slot.x + axis * slot.y
		var clear = true
		for site in sites.values():
			if Production.exit_position(site).distance_squared_to(point) < 225.0:
				clear = false
				break
		if clear and Production.build(game, p, kind, point, yaw).is_empty():
			return

# [FICTIONAL] Keep a single prepared position near the first held
# objective. Reserve at most one section here and one at the barracks.
static func _shelter(game,p,site,troops,reach:float):
	if not site or site.progress<1.: return
	var room=game.quarters.rooms.get(site.id)
	if not room or room.reserved: return
	if room.occupant:
		var unit=game.entities.get(room.occupant)
		if unit and unit.owner==p.id and p.credits>170. and not room.working and room.progress<1.:
			game.quarters.fortify(game,unit)
		return
	var choices=[]
	for unit in troops:
		if unit.kind>1 or unit.room or unit.entering or game.tick<unit.get("falling_back",0) or unit.pos.distance_to(site.pos)>reach: continue
		choices.append(unit)
	choices.sort_custom(func(a,b): return a.pos.distance_squared_to(site.pos)<b.pos.distance_squared_to(site.pos))
	for squad in choices:
		if game.quarters.request(game,squad,site.id).is_empty(): return


static func _defend(game,p,sites,troops):
	if troops.size()>=6:
		_shelter(game,p,sites.get(5),troops,89.)
		if not sites.has(5) or troops.size()>=8: _shelter(game,p,sites.get(1),troops,52.)
	if sites.has(5) or troops.size()<6 or game.tick<p.get("next_trench",0): return
	var yard=game.sectors[p.id+1]
	if not yard.active or yard.team!=p.team or p.credits<Book.BUILDINGS[5].cost+185.: return
	var forward=-yard.pos.normalized()
	var yaw=Motion.bearing(forward)
	for offset in [Vector2(0,12),Vector2(11,7),Vector2(-11,7),Vector2(0,-9)]:
		var at=yard.pos+forward*offset.y+forward.orthogonal()*offset.x
		if Production.build(game,p,5,at,yaw).is_empty():
			p.next_trench=game.tick+30*77
			break


static func _economy(game, p, sites, troops):
	_defend(game,p,sites,troops)
	var saving = false
	for kind in [1, 2, 3]:
		if not sites.has(kind) and (kind != 3 or game.time > 48.0 and troops.size() >= 4):
			_yard(game, p, kind, sites)
			saving = troops.size() >= 3 and kind != 1
			break
	if troops.size() < 15 and not saving:
		var cycle = CYCLE[p.faction]
		var choice = cycle[p.muster % cycle.size()]
		var producer = Book.UNITS[choice].producer
		if not sites.has(producer) or sites[producer].progress < 1.0:
			producer = 1
			choice = p.muster % 2
		if sites.has(producer):
			var site = sites[producer]
			if site.queue.is_empty() and Production.train(game, p, site.id, choice).is_empty():
				p.muster += 1
	var port = game.sectors[0]
	if port.active and port.team == p.team:
		match game.orbit.phase:
			"idle": Port.operate(game, p, "survey" if p.faction % 2 == 0 else "relay")
			"ready": Port.operate(game, p, "dispatch")
			"blocked": Port.operate(game, p, "repair")
	if p.credits >= 220.0 and not sites.has(4):
		var s = game.sectors[p.id + 1]
		if s.active and s.team == p.team:
			var side = s.pos.normalized().orthogonal()
			Production.build(game, p, 4, s.pos + side * 13.0, Motion.bearing(-s.pos))
	if p.credits >= 215.0:
		for e in troops:
			if e.kind <= 1 and not e.kit:
				Production.upgrade(game, p, e.id, "kit")
				break
			if e.kind <= 1 and not e.radio and not e.linked:
				Production.upgrade(game, p, e.id, "radio")
				break

static func _enemy_start(game, p) -> Vector2:
	var best = INF
	var aim = Vector2.ZERO
	var home = game.starts[p.id]
	# Starting yards and eliminated players are public, mobile contacts are not.
	for offset in range(1, game.players.size()):
		var rival = game.players[(p.id + offset) % game.players.size()]
		if rival.team == p.team or not rival.alive:
			continue
		var d = home.distance_to(game.starts[rival.id])
		if d < best - 1.0:
			best = d
			aim = game.starts[rival.id]
	return aim

# [FICTIONAL] A foot section already in contact may take a short walk
# behind a local feature. Use the formation's own sight mask and the same
# finite segment, open cells and damage settings as a player's order.
static func _field_position(game,e,troops):
	if e.kind>=2 or e.room or e.entering or game.ground.field.records.is_empty(): return false
	var field=game.ground.field
	var slot=e.get("screen",-1)
	if slot>=0 and field.records[slot].active and e.order=="move" and game.tick<e.get("post_due",0):
		return true
	if not e.hold: return false
	var reach=e.spec.reach
	var visible=game.intel.nearby(e.pos,reach+3.)
	var opponent=preload("res://code/sim/encounters.gd")._nearest(e,visible,reach)
	if not opponent: return false
	var goal=null
	var chosen=Vector2.INF
	var cost=1.
	for item in field.around(Rect2(e.pos,Vector2.ZERO).grow(8.)):
		var protection=Book.rules[field.FIELDS[item.kind]]
		if protection>=cost: continue
		if item.id==slot and field.screened(item,field.local(item,e.pos),opponent.pos): return true
		var at=field.approach(game.ground,item,e.pos)
		if not at.is_finite() or at.distance_to(opponent.pos)>reach: continue
		if not field.screened(item,field.local(item,at),opponent.pos): continue
		var travel=e.pos.distance_to(at)
		var score=protection+.012*travel
		if travel>6.7 or score>=cost or not game.ground.clear_path(e.pos,at): continue
		var occupied=false
		for other in troops:
			if e.id==other.id or other.room or other.air: continue
			if other.dest.distance_squared_to(at)<7.29 or other.pos.distance_squared_to(at)<6.25:
				occupied=true
				break
		if occupied: continue
		cost=score
		goal=item
		chosen=at
	if not goal: return false
	if chosen.distance_squared_to(e.pos)>.42: Motion.assign(e,"move",chosen,0,game.tick)
	else: Motion.assign(e,"stop",e.pos,0,game.tick)
	e.screen=goal.id
	e.post_due=game.tick+178
	return true


static func _direct(game, p, troops, threat):
	var n = game.players.size()
	var yard = game.sectors[p.id + 1]
	var outpost = game.sectors[p.id + 1 + n]
	var port = game.sectors[0]
	var enemy = _enemy_start(game, p)
	var vanguard = 0
	var taking_home = yard.team != p.team or yard.contested
	var taking_far = outpost.team != p.team or outpost.contested
	for e in troops:
		if e.room or e.entering or game.tick<e.get("falling_back",0): continue
		if game.smoke.disengage(game,e,Vector2.ZERO,true): continue
		if _field_position(game,e,troops): continue
		var aim = enemy
		if threat != null and (e.pos.distance_to(game.starts[p.id]) < 155.0 or vanguard < 2):
			aim = threat.pos
		elif taking_home and not e.air and vanguard < 2 and e.pos.distance_to(yard.pos) < 125.0:
			aim = yard.pos
		elif taking_far and not e.air and (game.time < 65.0 or vanguard == 0):
			aim = outpost.pos
		elif game.time < 92.0 or e.id % 4 == p.id % 4 and not port.active:
			aim = port.pos
		elif e.design in [4,9,12,15]:
			aim = enemy.lerp(port.pos, 0.25)
		vanguard += 1
		aim += Vector2.from_angle(e.id * 2.4) * (4.0 + (e.id % 4) * 2.0)
		if e.dest.distance_squared_to(aim) > 20.0 or e.order == "stop" and e.pos.distance_squared_to(aim) > 900.0:
			Motion.assign(e, "advance", aim, 0, game.tick)

static func think(game, p):
	var sites = {}
	var troops = []
	var threat = null
	var near = 110.0 * 110.0
	var home = game.starts[p.id]
	for id in game.entities:
		var e = game.entities[id]
		if e.owner == p.id:
			if e.building:
				sites[e.kind] = e
			else:
				troops.append(e)
		elif e.team != p.team and (e.seen & (1 << p.team)) != 0:
			var d = e.pos.distance_squared_to(home)
			if d < near:
				near = d
				threat = e
	_economy(game, p, sites, troops)
	_direct(game, p, troops, threat)
