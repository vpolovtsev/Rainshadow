extends RefCounted

# [FICTIONAL] Game rules and numeric assumptions. Unit ratings and economy are in data/balance.json.

const WORKS = Vector2(-36.0, -17.0)
const Book = preload("res://code/book.gd")
const DURATION = {fabricating="fabrication_time",transit="transit_time",launch="launch_time"}

static func initial() -> Dictionary:
	return {team=-1, phase="idle", kind=-1, pos=WORKS, works=WORKS, progress=0.0,
		elapsed=0, resume="", repaired=false}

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
			o.pos = WORKS
			o.repaired = false
			_phase(o, "fabricating")
		"dispatch":
			if o.team != player.team or o.phase != "ready":
				return "Freight is not ready"
			_phase(o, "transit")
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

static func step(game):
	var o = game.orbit
	if o.phase == "idle" or o.phase == "active":
		return
	var port = game.sectors[0]
	if not port.active:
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
		o.pos = WORKS.lerp(port.pos, o.progress)
		# The first crossing reaches the broken freight lane. Repair leaves
		# cargo on the road, including when another team takes possession.
		if not o.repaired and o.progress >= 0.5:
			o.phase = "blocked"
			game.events.append({type="order", pos=o.pos, phase=o.phase})
			return
	if o.progress < 1.0:
		return
	match o.phase:
		"fabricating": _phase(o, "ready")
		"transit": _phase(o, "launch")
		"launch": _phase(o, "active")
	game.events.append({type="launch" if o.phase == "launch" else "finish", pos=o.pos, phase=o.phase})
