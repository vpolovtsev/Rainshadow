extends RefCounted

# [FICTIONAL] Game rules and numeric assumptions. Unit ratings and economy are in data/balance.json.

const Staging=preload("res://code/sim/staging.gd")
const NAMES = ["Orchard", "Ridge", "Orchard Road", "Gully", "Crossing", "Hollow", "Cut", "Terrace", "Turn", "Meadow"]

static func _sector(p: Vector2, radius: float, label: String) -> Dictionary:
	return {pos=p, radius=radius, name=label, team=-1, claim=-1, progress=0.0,
		contested=false, active=false, link2=158.0 * 158.0, view2=0.0}

static func layout(game, rng):
	var n = game.cfg.players
	game.half = 340.0 + 30.0 * n
	game.starts.assign(Staging.draw(game.cfg,game.half))
	game.sectors.append(_sector(Vector2.ZERO, 34.0, "Spaceport"))
	for i in n:
		var yard = game.starts[i]
		var near = yard - yard.normalized() * 55.0
		game.sectors.append(_sector(near, 19.0, "Junction %02d" % (i + 1)))
	# Keep contiguous lane objectives without making every seed the same.
	for i in n:
		var yard = game.starts[i]
		var spread = 6.0 if n == 10 else 14.0
		var offset = yard.normalized().orthogonal() * rng.randf_range(-spread, spread)
		var p = yard * rng.randf_range(0.37, 0.48) + offset
		game.sectors.append(_sector(p, 20.0, NAMES[i]))
	if n == 2:
		for sign_z in [-1, 1]:
			var p = Vector2(rng.randf_range(-72.0, 72.0), sign_z * rng.randf_range(145.0, 206.0))
			var label="North pass" if sign_z<0 else "South pass"
			if game.cfg.get("start_seed",0)!=0:
				var line=game.starts[1]-game.starts[0]
				p=p.rotated(line.angle())
				if absf(p.x)>absf(p.y): label="West pass" if p.x<0 else "East pass"
				else: label="North pass" if p.y<0 else "South pass"
			game.sectors.append(_sector(p,23.,label))

static func _presence(game, s):
	var team = -1
	var weight = 0.0
	var occupied = false
	for e in game.intel.nearby(s.pos, s.radius + 4.0):
		if e.hp <= 0.0 or e.air or e.pos.distance_squared_to(s.pos) > s.radius * s.radius:
			continue
		if e.building and (e.kind != 4 or e.progress < 1.0):
			continue
		if team != -1 and e.team != team:
			occupied = true
			break
		team = e.team
		weight += 1.0 if e.building else (0.6 + 0.16 * e.count)
	var was_contested = s.contested
	s.contested = occupied or team >= 0 and s.team >= 0 and team != s.team
	if not occupied:
		var rate = 0.2 * clampf(weight, 0.8, 2.4) / 6.0
		if s.team >= 0:
			if team == s.team or team < 0:
				s.progress = minf(1.0, s.progress + rate)
			else:
				s.progress = maxf(0.0, s.progress - rate)
				if s.progress == 0.0:
					s.team = -1
					s.claim = team
					s.contested = false
		elif team < 0 or team != s.claim and s.progress > 0.0:
			s.progress = maxf(0.0, s.progress - rate)
		else:
			s.claim = team
			s.progress = minf(1.0, s.progress + rate)
			if s.progress == 1.0:
				s.team = team
				if team == 0 or game.visible_at(s.pos) or s == game.sectors[0]:
					game.events.append({type="capture", pos=s.pos, team=team, name=s.name})
	s.active = s.team >= 0 and not s.contested
	if was_contested != s.contested and (s.team == 0 or game.visible_at(s.pos)):
		game.events.append({type="order", pos=s.pos, contested=s.contested, name=s.name})

static func update(game):
	var share = {}
	for p in game.players:
		if p.alive:
			share[p.team] = share.get(p.team, 0) + 1
	for s in game.sectors:
		if s.team >= 0 and not share.has(s.team):
			s.team = -1
			s.claim = -1
			s.progress = 0.0
		_presence(game, s)
	if game.tick%12==0 or game.defeated or game.winner>=0:
		game.front.update(game)
