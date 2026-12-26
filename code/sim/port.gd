extends RefCounted

# [FICTIONAL] Game rules and numeric assumptions. Unit ratings and economy are in data/balance.json.

# [FICTIONAL] Both the map and transporter read this same centreline.
const DISTANCE=Vector2(123.,151.)
const DOOR=10.9
const STOP=24.91
const OFFLOAD=.849
const BERTH=Vector2(-3.469,STOP+.732)
const Book = preload("res://code/book.gd")
const DURATION = {fabricating="fabrication_time",transit="transit_time",launch="launch_time"}

static func _yard(game):
	var rng=RandomNumberGenerator.new()
	rng.seed=int(game.cfg.seed)*18233+game.cfg.region*4477+951
	var turn=rng.randf_range(-PI,PI)
	var best=-INF
	var chosen=Vector2.ZERO
	for i in 64:
		var p=Vector2.from_angle(turn+TAU*(i/64.))*rng.randf_range(DISTANCE.x,DISTANCE.y)
		var score=rng.randf_range(.0,4.1)
		for sector in game.sectors:
			if sector.pos==Vector2.ZERO: continue
			var gap=p.distance_to(sector.pos)-sector.radius
			var edge=Geometry2D.get_closest_point_to_segment(sector.pos,Vector2.ZERO,p)
			score-=maxf(.0,19.-gap)*16.+maxf(.0,5.-sector.pos.distance_to(edge)+sector.radius)*.57
		# Leave space for the roof and the concrete ramp even beside
		# secondary lanes which are not part of the paved-road grid.
		var right=Vector2(p.y,-p.x).normalized()
		var dock=p.normalized()*BERTH.y+right*BERTH.x
		for road in game.ground.spokes:
			var a=Vector2(road.x,road.y)
			var b=Vector2(road.z,road.w)
			var clearance=p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))
			score-=maxf(.0,22.-clearance)*3.7
			score-=maxf(.0,7.13-dock.distance_to(Geometry2D.get_closest_point_to_segment(dock,a,b)))*1.84
			var spot=p*.46
			score-=maxf(.0,10.-spot.distance_to(Geometry2D.get_closest_point_to_segment(spot,a,b)))*.42
		for chain in game.ground.roads.lanes:
			for k in range(1,chain.size()):
				var near=Geometry2D.get_closest_point_to_segment(p,chain[k-1],chain[k])
				score-=maxf(.0,16.-p.distance_to(near))*1.25
		if score>best:
			best=score
			chosen=p
	return chosen


static func initial(game) -> Dictionary:
	var at=_yard(game)
	return {team=-1, phase="idle", kind=-1, pos=at, works=at, progress=0.0,
		elapsed=0, resume="", repaired=false}

static func freight(works:Vector2,pad:Vector2,t:float):
	var dir=works.direction_to(pad)
	# Ease into motion in the apron and slow before the rings. Preserve
	# the half-time interruption and the editable transit duration.
	var u=clampf(t,.0,1.)
	var arc=lerpf(u,smoothstep(.0,1.,u),.635)
	if u>.5:
		# Arrive with zero speed at the transfer table. Match both the
		# position and velocity on the far side of the repair stop.
		var q=clampf((u-.5)/(OFFLOAD-.5),.0,1.)
		var slope=1.3175*2.*(OFFLOAD-.5)
		arc=.5+.5*q*(slope+q*(3.-2.*slope+(slope-2.)*q))
	return (works+dir*DOOR).lerp(pad-dir*STOP,arc)


static func _phase(o, phase: String):
	o.phase = phase
	o.elapsed = 0
	o.progress = 1.0 if phase == "ready" or phase == "active" else 0.0

static func operate(game, player, cmd: String) -> String:
	var s = game.sectors[0]
	var o = game.orbit
	if not s.active or s.team != player.team:
		return "Secure the spaceport first"
	var price = 0
	match cmd:
		"survey", "relay":
			if o.phase != "idle" and o.phase != "active":
				return "The works are already committed"
			var kind = 0 if cmd == "survey" else 1
			if o.kind == kind and o.team == player.team:
				return "Already active"
			price = Book.rules.survey_price if kind == 0 else Book.rules.relay_price
			if player.credits < price:
				return "Need %d credits" % price
			o.team = player.team
			o.kind = kind
			o.pos = o.works
			o.repaired = false
			_phase(o, "fabricating")
		"dispatch":
			if o.team != player.team or o.phase != "ready":
				return "Freight is not ready"
			_phase(o, "transit")
			o.pos=freight(o.works,s.pos,.0)
		"repair":
			if o.team != player.team or o.phase != "blocked":
				return "No obstruction to repair"
			price = Book.rules.repair_price
			if player.credits < price:
				return "Need %d credits"%price
			o.repaired = true
			o.phase = "transit"
		_:
			return "Unknown port order"
	player.credits -= price
	game.events.append({type="order", pos=o.pos, phase=o.phase})
	return ""

# [FICTIONAL] The free-play rehearsal uses the ordinary timers and path
# without granting an orbital service or editing any player's credits.
static func rehearse(game, ignition:bool):
	if not game.sandbox: return
	var o=game.orbit
	if not ignition and o.phase not in ["idle","active"]: return
	o.team=-1
	o.kind=-1
	o.repaired=true
	o.loaded=not ignition
	o.resume=""
	o.pos=game.sectors[0].pos if ignition else o.works
	_phase(o,"launch" if ignition else "fabricating")
	if ignition: game.events.append({type="launch",pos=o.pos,phase=o.phase})


static func step(game):
	var o = game.orbit
	if o.phase == "idle" or o.phase == "active":
		return
	var port = game.sectors[0]
	if game.sandbox and o.phase=="ready":
		_phase(o,"transit")
	if not port.active and not game.sandbox:
		if o.phase != "interrupted":
			o.resume = o.phase
			o.phase = "interrupted"
			game.events.append({type="order", pos=o.pos, phase=o.phase})
		return
	if o.phase == "interrupted":
		o.phase = o.resume
		o.team = port.team
		game.events.append({type="order", pos=o.pos, phase=o.phase})
	if not DURATION.has(o.phase):
		return
	o.elapsed += 1
	o.progress = float(o.elapsed) / (30*Book.rules[DURATION[o.phase]])
	if o.phase == "transit":
		o.pos = freight(o.works,port.pos,o.progress)
		# The first crossing reaches the broken freight lane. Repair leaves
		# cargo on the road, including when another team takes possession.
		if not o.repaired and o.progress >= 0.5:
			o.phase = "blocked"
			game.events.append({type="order", pos=o.pos, phase=o.phase})
			return
	if o.progress < 1.0:
		return
	match o.phase:
		"fabricating":
			_phase(o, "ready")
			o.pos=freight(o.works,port.pos,.0)
		"transit":
			_phase(o, "launch")
			o.pos=port.pos
		"launch": _phase(o, "active")
	game.events.append({type="launch" if o.phase == "launch" else "finish", pos=o.pos, phase=o.phase})
