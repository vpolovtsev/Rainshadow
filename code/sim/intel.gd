extends RefCounted

# [FICTIONAL] Game rules and numeric assumptions. Unit ratings and economy are in data/balance.json.

# A shared snapshot, never a second set of game rules for CPU players. Each
# contact carries the bit mask of teams with live observation of that actor.
const Book = preload("res://code/book.gd")
const BIN = 64.0
var cells = {}
var lenses = {}
var hints = {}
var smoke
var sample = -1

func reset():
	cells.clear()
	lenses.clear()
	hints.clear()
	sample = -1

func nearby(p: Vector2, radius: float) -> Array:
	var lo = Vector2i(((p - Vector2.ONE * radius) / BIN).floor())
	var hi = Vector2i(((p + Vector2.ONE * radius) / BIN).floor())
	if lo == hi:
		return cells.get(lo, [])
	var actors = []
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			var bucket = cells.get(Vector2i(x, y))
			if bucket != null:
				actors.append_array(bucket)
	return actors

func observes(p: Vector2, team: int) -> bool:
	var bucket = lenses.get(Vector2i((p / BIN).floor()))
	if bucket != null:
		for source in bucket:
			if source.team == team and source.pos.distance_squared_to(p) <= source.view2:
				if not smoke or not smoke.obscures(source.pos,p): return true
	return false


# [FICTIONAL] Discover the front of a bank even if the far side and
# the canister's owner remain hidden. Use the same observation cells.
func sees_bank(p:Vector2,radius:float):
	var span=Vector2.ONE*radius
	var lo=Vector2i(((p-span)/BIN).floor())
	var hi=Vector2i(((p+span)/BIN).floor())
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			for source in lenses.get(Vector2i(x,y),[]):
				if source.team!=0: continue
				var edge=p.move_toward(source.pos,radius+.08)
				if source.pos.distance_squared_to(edge)<=source.view2 and (not smoke or not smoke.obscures(source.pos,edge)): return true
	return false

func _observe(source, range_m: float):
	var p = source.pos
	var extent = Vector2.ONE * range_m
	var lo = Vector2i(((p - extent) / BIN).floor())
	var hi = Vector2i(((p + extent) / BIN).floor())
	var gain = source.spec.contact if source.has("spec") and not source.building else 20
	var reach = range_m * range_m
	source.view2 = reach
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			var bin = Vector2i(x, y)
			if not lenses.has(bin):
				lenses[bin] = []
			lenses[bin].append(source)
			var bucket = cells.get(bin)
			if bucket != null:
				for e in bucket:
					if e.team != source.team and p.distance_squared_to(e.pos) <= reach:
						if smoke and smoke.obscures(p,e.pos): continue
						e.incoming[source.team] = maxi(gain,e.incoming.get(source.team,0))

func refresh(game):
	# [FICTIONAL] An arcade progress meter. Use only the largest contribution
	# per team. Multiple refreshes in one step cannot accelerate the clock.
	var advance = sample != game.tick
	sample = game.tick
	hints.clear()
	cells.clear()
	lenses.clear()
	var links = []
	for id in game.entities:
		var e = game.entities[id]
		var bin = Vector2i((e.pos / BIN).floor())
		if not cells.has(bin):
			cells[bin] = []
		cells[bin].append(e)
		e.seen = 1 << e.team
		e.incoming.clear()
		if e.building and e.kind == 0 or not e.building and e.design == 9:
			links.append(e)
	for s in game.sectors:
		if s.active:
			links.append(s)
			_observe(s, 62.0)
	var survey = game.orbit.team if game.orbit.phase == "active" and game.orbit.kind == 0 else -1
	var relay = game.orbit.team if game.orbit.phase == "active" and game.orbit.kind == 1 else -1
	for id in game.entities:
		var e = game.entities[id]
		if e.sight > 0.0 and e.progress >= 1.0:
			_observe(e, e.sight * game.clarity * (Book.boosted(Book.rules.survey_view_bonus) if e.team == survey else 1.0))
		var linked = e.radio or e.team == relay
		if not linked:
			for source in links:
				if source.team == e.team and e.pos.distance_squared_to(source.pos) <= source.link2:
					linked = true
					break
		if linked != e.linked:
			e.linked = linked
			if e.owner == 0 and not e.building:
				game.events.append({type="order", pos=e.pos, id=e.id, linked=linked})
	for id in game.entities:
		var e = game.entities[id]
		for team in e.charge.keys():
			if not e.incoming.has(team): e.charge.erase(team)
		for team in e.incoming:
			var score = mini(100,e.charge.get(team,0)+(e.incoming[team] if advance else 0))
			e.charge[team] = score
			if score>=100:
				e.seen |= 1 << team
			elif team==0:
				hints[id] = {pos=e.pos,amount=score*.01}
		# [FICTIONAL] First contact can share a tick with a loss. Record
		# when this section first becomes eligible for a displayed pose.
		if not e.visible and (e.seen & 1)!=0: e.introduced=game.tick
		e.visible = (e.seen & 1) != 0
