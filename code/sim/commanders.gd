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

static func _economy(game, p, sites, troops):
	if troops.size()>=6 and sites.has(1):
		for unit in troops:
			if unit.kind>1: continue
			if unit.room:
				if p.credits>170.: game.quarters.fortify(game,unit)
				break
			if unit.entering: break
			if unit.pos.distance_to(sites[1].pos)<52. and game.quarters.request(game,unit,sites[1].id).is_empty(): break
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
		if e.room or e.entering: continue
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
