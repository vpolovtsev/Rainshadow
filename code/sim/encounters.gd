extends RefCounted

# [FICTIONAL] Game rules and numeric assumptions. Unit ratings and economy are in data/balance.json.

const Book = preload("res://code/book.gd")
const Motion = preload("res://code/sim/motion.gd")

# Formation-level balance points and rhythm, independent of visual equipment.
# Invented three-zone game ratings. This is a diminishing-returns curve,
# not a physical model. Only the relative art facing selects the zone.
static func resolve(source,target,points:float,tick:int) -> float:
	if target.building: return points
	var direction = Motion.forward(target.yaw).dot(target.pos.direction_to(source.pos))
	var zone = "front" if direction>.5 else ("back" if direction<-.5 else "side")
	var shield = target.spec["armor_"+zone]
	var force = source.spec.penetration
	var factor = (force+16.)/(force+16.+shield)
	target.last_hit = {zone=zone, tick=tick, outcome="Through" if force>=shield else "Deflected", amount=points*factor}
	return points*factor

static func _support(game,e,neighbors):
	if e.design not in [12,15,11]: return
	for unit in neighbors:
		if unit.team!=e.team or unit.hp<=0. or e.id==unit.id or unit.air: continue
		if Book.rules.support_distance<=0. or e.pos.distance_squared_to(unit.pos)>Book.rules.support_distance*Book.rules.support_distance: continue
		if unit.building:
			if e.design==11 and unit.progress<1.:
				unit.assisted_until = game.tick+10
			continue
		if e.design==11 or (e.design==12)!=(unit.kind<2): continue
		var limit = unit.max_hp
		if unit.kind<2: limit *= float(unit.count)/unit.spec.count
		if unit.hp<limit: unit.hp = minf(limit,unit.hp+Book.rules.support_gain)

static func _terrain(game, e, neighbors):
	e.surface = game.ground.surface(e.pos)
	e.cover = 0.85 if e.kind < 2 and e.surface < 1.0 else 1.0
	var drift = Vector2.ZERO
	for other in neighbors:
		if other.id == e.id or other.hp <= 0.0 or other.air:
			continue
		var d = e.pos.distance_squared_to(other.pos)
		if not other.building:
			var spacing = e.radius + other.radius + 1.4
			if d > 0.0 and d < spacing * spacing and other.team == e.team:
				drift += (e.pos - other.pos).normalized() * (1.0 - d / (spacing * spacing))
			continue
		if d > 121.0 or other.progress < 1.0:
			continue
		match other.kind:
			4:
				if other.team==e.team and e.kind<2: e.cover=minf(e.cover,.58)
			5:
				# Passing through the cut gives brief shelter. Reserve the
				# deeper benefit and fortification for the assigned section.
				if e.kind<2 and d<28.:
					var q=(e.pos-other.pos).rotated(other.yaw)
					if absf(q.x)<4.44 and absf(q.y)<1.33: e.cover=minf(e.cover,.677)
			6:
				if other.team != e.team and d < 16.0:
					game.damage(e, 52.0)
					game.damage(other, other.hp)
			7:
				if other.box.grow(1.5).has_point(e.pos):
					e.surface *= 0.36
	if e.kind<2:
		# Lower the pose near a feature. Decide actual protection at
		# impact, from the incident direction and the bays still present.
		e.base_cover=e.cover
		e.cover=minf(e.cover,game.ground.protection(e.pos))
	e.flow = drift.limit_length(0.55)

static func _nearest(e, neighbors, reach: float,cloud=null):
	var best = null
	var score = INF
	var mask = 1 << e.team
	for other in neighbors:
		if other.team == e.team or other.hp <= 0.0 or (other.seen & mask) == 0:
			continue
		var d = e.pos.distance_squared_to(other.pos)
		if d > reach * reach:
			continue
		if cloud and cloud.obscures(e.pos,other.pos): continue
		if other.building:
			d += -400.0 if other.kind == 0 else 450.0
		if d < score:
			score = d
			best = other
	return best

static func screened(game,recipient,from:Vector2):
	if recipient.building or recipient.kind>=2 or recipient.room: return recipient.cover
	var base=recipient.get("base_cover",recipient.cover)
	return minf(base,game.ground.protection(recipient.pos,from))


static func _pressure(game, e, at: Vector2, target):
	var kind = e.kind
	var points = e.spec.damage if e.building else e.spec.damage * e.count / e.spec.count
	if e.kit:
		points *= Book.boosted(Book.rules.kit_strength_bonus)
	if e.linked:
		points *= 1.08
	# [FICTIONAL] The renderer can turn toward a visible incident. Never
	# publish the destination of a contact that the observer cannot see.
	var release=null
	var contact=null
	if e.visible and not e.building and (e.design in [2,3,13,14] or (e.kind<2 and (not e.room or e.get("dug_in",false)))) and (target.visible if target else e.owner==0):
		release={type="discharge",id=e.id,pos=at,raised=target!=null}
		game.events.append(release)
	if target != null:
		var bonus = 1.65 if not e.building and kind == 1 and not target.building and target.spec.tracked else 1.0
		var incoming=e.pos.direction_to(target.pos)
		game.damage(target,resolve(e,target,points*bonus*screened(game,target,e.pos),game.tick),Vector3.INF,Vector3(incoming.x,.0,incoming.y))
	if target == null or not e.building and e.design in [3,14]:
		for other in game.intel.nearby(at, 12.0):
			if other.team != e.team and (target == null or other.id != target.id) and other.pos.distance_squared_to(at) <= 100.0:
				var outward=at.direction_to(other.pos)
				game.damage(other,resolve(e,other,points*screened(game,other,at)*(.62 if target!=null else 1.),game.tick),Vector3.INF,Vector3(outward.x,.0,outward.y))
		contact=game.blast(at, 4.0)
	elif target.visible:
		contact={type="hit", pos=at, id=target.id}
		game.events.append(contact)
	# [FICTIONAL] Pair only effects that both reached the observer.
	# The impact owns the cue, never a hidden contact or a copy of
	# the formation. A fatal hit is immediately followed by a loss.
	if release and contact and (not target or target.hp>.0):
		release.paired=true
		contact.shot=release
	if not e.building and (kind == 5 or kind == 6):
		game.damage(e, e.hp)
	e.ready = game.tick + e.spec.cooldown

static func consider(game, e):
	if e.building and (e.kind != 4 or e.progress < 1.0):
		return
	var reach = e.spec.reach
	var radius = maxf(reach,11.)+8.
	if e.design in [11,12,15]: radius=maxf(radius,Book.rules.support_distance)
	var neighbors = game.intel.nearby(e.pos,radius)
	if not e.air and not e.building:
		if not e.room: _terrain(game, e, neighbors)
		_support(game,e,neighbors)
	if e.hp <= 0.0 or reach == 0.0 or e.spec.damage<=0. or e.order == "move" or e.delay > game.tick:
		return
	e.hold = false
	var target = null
	var aim = e.dest
	if e.order == "engage":
		target = game.entities.get(e.target)
		if target == null or target.hp <= 0.0 or (target.seen & (1 << e.team)) == 0:
			# Never follow a hidden target. Search its last observed position.
			e.order = "advance"
			e.target = 0
			return
		# Another observer may still see the target across smoke.
		# Hold an explicit aim without tracking through the bank.
		if game.smoke.obscures(e.pos,target.pos):
			e.hold=true
			return
		e.dest = target.pos
		aim = e.dest
	elif e.order != "ground":
		target = _nearest(e, neighbors, reach,game.smoke)
		if target == null:
			return
		aim = target.pos
	if e.pos.distance_squared_to(aim) > reach * reach:
		return
	e.hold = true
	if game.tick < e.ready:
		return
	_pressure(game, e, aim, target)
	if e.order == "ground":
		Motion.assign(e, "stop", e.pos, 0, game.tick)
