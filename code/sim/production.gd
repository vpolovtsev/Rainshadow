extends RefCounted

# [FICTIONAL] Game rules and numeric assumptions. Unit ratings and economy are in data/balance.json.

const Book = preload("res://code/book.gd")
const Ground = preload("res://code/sim/ground.gd")
const Motion = preload("res://code/sim/motion.gd")

static func validate(game, player, kind: int, pos: Vector2, yaw: float) -> String:
	if kind < 1 or kind >= Book.BUILDINGS.size():
		return "Choose a buildable structure"
	var spec = Book.BUILDINGS[kind]
	if player.credits < spec.cost:
		return "Need %d credits" % spec.cost
	if not game.intel.observes(pos, player.team):
		return "Survey the site first"
	var box = Ground.footprint(kind, pos, yaw).grow(1.0)
	var corner = Vector2.ONE * (game.half - 4.0)
	if not Rect2(-corner, corner * 2.0).encloses(box):
		return "Outside the field"
	if kind <= 3 and not game.ground.open(_gate(box.grow(-1.0), pos, yaw)):
		return "Rotate for a clear exit"
	var freight = Geometry2D.get_closest_point_to_segment(pos, game.orbit.works, Vector2.ZERO)
	if box.grow(7.0).has_point(freight) or box.grow(13.0).has_point(game.orbit.works):
		return "Keep the freight lane clear"
	var supplied = game.front.controls(pos,player.team)
	for s in game.sectors:
		if s.active and s.team == player.team and s.pos.distance_squared_to(pos) <= 48.0 * 48.0:
			supplied = true
			break
	for id in game.entities:
		var e = game.entities[id]
		if e.air:
			continue
		if e.building:
			if e.box.intersects(box):
				return "Site obstructed"
			if Ground.hard(kind) and e.kind >= 1 and e.kind <= 3 and box.grow(3.2).has_point(exit_position(e)):
				return "Keep production exits open"
			if e.owner == player.id and e.kind == 0 and e.pos.distance_squared_to(pos) <= 74.0 * 74.0:
				supplied = true
		else:
			if box.grow(maxf(3.2, e.radius + 0.7)).has_point(e.pos):
				return "Move formations clear of the site"
			if e.team == player.team and e.pos.distance_squared_to(pos) <= 32.0 * 32.0:
				supplied = true
	if not supplied:
		return "Build near your house, held territory or friendly ground formations"
	for wall in game.ground.houses:
		if wall.intersects(box):
			return "Site obstructed"
	return ""

static func build(game, player, kind: int, pos: Vector2, yaw: float) -> String:
	var reason = validate(game, player, kind, pos, yaw)
	if not reason.is_empty():
		return reason
	player.credits -= Book.BUILDINGS[kind].cost
	var e = game.create(player, kind, true, pos, yaw)
	e.progress = 0.0
	e.hp = e.max_hp * 0.2
	game.ground.add(e)
	if e.visible:
		game.events.append({type="build", pos=pos, id=e.id, owner=e.owner})
	return ""

static func train(game, player, id: int, kind: int) -> String:
	var producer = game.entities.get(id)
	if producer == null or producer.owner != player.id or not producer.building:
		return "Select your production site"
	if kind < 0 or kind >= Book.UNITS.size() or Book.UNITS[kind].producer != producer.kind:
		return "Wrong production site"
	if producer.progress < 1.0:
		return "Construction in progress"
	if producer.queue.size() >= 5:
		return "Queue full"
	var price = Book.unit(kind,player.faction).cost
	if player.credits < price:
		return "Need %d credits" % price
	player.credits -= price
	producer.queue.append(kind)
	if player.id == 0:
		game.events.append({type="order", pos=producer.pos, id=id})
	return ""

static func upgrade(game, player, id: int, what: String) -> String:
	var e = game.entities.get(id)
	if e == null or e.owner != player.id or e.building or e.kind > 1:
		return "Select your section"
	if what != "radio" and what != "kit":
		return "Choose kit or radio"
	if e[what]:
		return "Already equipped"
	var price = Book.rules.kit_price if what == "kit" else Book.rules.radio_price
	if player.credits < price:
		return "Need %d credits" % price
	player.credits -= price
	e[what] = true
	if what == "kit":
		var factor = Book.boosted(Book.rules.kit_health_bonus)
		e.max_hp *= factor
		e.hp *= factor
	else:
		e.sight *= Book.boosted(Book.rules.radio_view_bonus)
		e.linked = true
	if e.visible:
		game.events.append({type="order", pos=e.pos, id=id, owner=e.owner, upgrade=what})
	return ""

static func _gate(box: Rect2, center: Vector2, yaw: float) -> Vector2:
	# Even an oblique yard must spawn outside its padded world-axis box.
	var axis = Motion.forward(yaw)
	var edge = (box.size * 0.5 + Vector2.ONE * 5.5) / axis.abs().max(Vector2.ONE * 0.001)
	return center + axis * minf(edge.x, edge.y)

static func exit_position(e) -> Vector2:
	return _gate(e.box, e.pos, e.yaw)

static func _free(game, exit: Vector2, radius: float) -> bool:
	if not game.ground.open(exit):
		return false
	for id in game.entities:
		var other = game.entities[id]
		var space = other.radius + radius
		if not other.building and other.pos.distance_squared_to(exit) < space * space:
			return false
	return true

static func _available(game, point: Vector2, team: int) -> bool:
	if not game.ground.open(point):
		return false
	for id in game.entities:
		var e = game.entities[id]
		if e.team != team:
			continue
		if e.building:
			if e.kind >= 1 and e.kind <= 3 and exit_position(e).distance_squared_to(point) < 42.25:
				return false
		elif point.distance_squared_to(e.pos) < 36.0 or point.distance_squared_to(e.dest) < 36.0:
			return false
	return true

static func _muster(game, site, kind: int) -> Vector2:
	# Another order may have arrived or a building may have gone up on
	# this rally. Fill nearby free slots without occupying a production gate.
	if kind == 5 or kind == 7 or _available(game, site.rally, site.team):
		return site.rally
	var back = site.rally.direction_to(site.pos)
	if back.is_zero_approx():
		back = Motion.forward(site.yaw)
	for ring in range(1, 5):
		for i in 6 * ring:
			var point = site.rally + back.rotated(TAU * i / (6 * ring)) * (ring * 7.0)
			if _available(game, point, site.team):
				return point
	return site.rally

static func step(game, e):
	if e.progress < 1.0:
		var ticks = Book.BUILDINGS[e.kind].time * 30
		var step_count = 1
		if game.tick<=e.get("assisted_until",-1):
			var extra = Book.rules.engineer_bonus
			step_count += game.tick*extra/100 - (game.tick-1)*extra/100
		step_count = mini(step_count,ticks-e.elapsed)
		e.elapsed = mini(ticks,e.elapsed+step_count)
		e.progress = float(e.elapsed) / ticks
		e.hp = minf(e.max_hp, e.hp + 0.8 * e.max_hp * step_count / ticks)
		if e.progress == 1.0:
			e.elapsed = 0
			if e.visible:
				game.events.append({type="finish", pos=e.pos, id=e.id, owner=e.owner})
		return
	if e.queue.is_empty():
		return
	var kind = e.queue[0]
	if e.produced < 1.0:
		e.elapsed += 1
		e.produced = float(e.elapsed) / (Book.unit(kind,e.faction).time * 30)
		if e.produced < 1.0:
			return
	var exit = exit_position(e)
	if not _free(game, exit, Book.UNITS[kind].radius * 3.0):
		return
	var point = _muster(game, e, kind)
	var unit = game.create(game.players[e.owner], kind, false, exit, e.yaw)
	Motion.assign(unit, "advance", point, 0, game.tick)
	e.queue.pop_front()
	e.produced = 0.0
	e.elapsed = 0
	if unit.visible:
		game.events.append({type="spawn", pos=exit, id=unit.id, owner=unit.owner})
