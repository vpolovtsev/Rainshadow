extends RefCounted

# [FICTIONAL] Game rules and numeric assumptions. Unit ratings and economy are in data/balance.json.

const Motion = preload("res://code/sim/motion.gd")
const Book = preload("res://code/book.gd")
var rooms = {}
var projects = {}
var version = 0
var sequence = -1

# Positive IDs are facilities. The street generator registers the other
# rooms with stable negative IDs. Reservations never depend on a render node.
func register_room(box:Rect2, yaw:float, key=0, team=-1, span=Vector2.ZERO, height=4.2, facility=-1,workshop=false):
	if key==0:
		key = sequence
		sequence-=1
	rooms[key] = {id=key,facility=facility,workshop=workshop,box=box,yaw=yaw,team=team,span=box.size if span.is_zero_approx() else span,height=height,occupant=0,reserved=0,progress=0.,working=false}
	frontage(rooms[key])
	return key

# [FICTIONAL] Architectural entry on the actual front, inside the reserved
# apron. The broad navigation grid still stops the section outside the lot.
static func frontage(room):
	var size:Vector2=room.span
	var kind=room.facility
	var forward=Vector2.UP.rotated(-room.yaw)
	var bay=kind in [2,3] or room.get("workshop",false)
	var across=Vector2(-forward.y,forward.x)
	var trim=1.95 if kind in [2,3] else (3.53 if kind in [0,1] else .0)
	var offset=.215*(size.x-(1.05 if kind==2 else 0.)) if bay and kind!=3 else 0.
	var depth=(size.y-trim)*.5
	if kind==4: depth*=.83
	room.threshold=room.box.get_center()+forward*depth+across*offset
	room.front=forward
	room.bay=bay

func at(p:Vector2):
	for room in rooms.values():
		if room.box.has_point(p): return room.id
	return 0

func _door(game,room,from:Vector2,prefer_front=true):
	# [FICTIONAL] Open ends on the long axis of a field trench. Try
	# the far ramp if the first end has no route, even after rotation.
	if room.facility==5:
		var axis=Vector2.RIGHT.rotated(-room.yaw)
		var midpoint=room.box.get_center()
		var end=1. if axis.dot(from-midpoint)>=.0 else -1.
		if not prefer_front: end=-end
		for signum in [end,-end]:
			for j in 4:
				var at=midpoint+axis*(signum*(5.679+.514*j))
				if game.ground.open(at): return at
		return Vector2.INF
	if prefer_front:
		for i in 10:
			var landing=room.threshold+room.front*(4.2+float(i)*.63)
			if game.ground.open(landing): return landing
	var best = Vector2.INF
	var cost = INF
	var center = room.box.get_center()
	for i in 16:
		var axis = Vector2.from_angle(i*TAU/16.)
		var border = (room.box.size*.5+Vector2.ONE*4.9)/axis.abs().max(Vector2.ONE*.001)
		var q = center+axis*minf(border.x,border.y)
		var d = from.distance_squared_to(q)
		if d<cost and game.ground.open(q):
			best = q
			cost = d
	return best

func request(game,unit,id:int) -> String:
	var room = rooms.get(id)
	if not room or (room.team>=0 and room.team!=unit.team): return "Choose a friendly trench or an available building"
	if unit.building or unit.kind>=2: return "Select an infantry section"
	if id<0 and not game.sandbox and not game.intel.observes(room.box.get_center(),unit.team): return "Survey the building first"
	if id>0 and game.entities[id].progress<1.: return "Finish construction first"
	if room.occupant or room.reserved: return "Position already assigned"
	var door = _door(game,room,unit.pos)
	if not door.is_finite(): return "No open approach"
	var route = game.ground.route(unit.pos,door)
	if unit.pos.distance_to(door)>2. and (route.is_empty() or route[-1].distance_to(door)>2.5):
		# A blocked frontage must not strand an otherwise reachable room.
		door=_door(game,room,unit.pos,false)
		if not door.is_finite(): return "No open approach"
		route=game.ground.route(unit.pos,door)
		if unit.pos.distance_to(door)>2. and (route.is_empty() or route[-1].distance_to(door)>2.5): return "No clear route"
	if unit.room and not leave(game,unit): return "Exit blocked"
	cancel(unit)
	room.reserved = unit.id
	unit.entering = id
	Motion.assign(unit,"move",door,0,game.tick)
	return ""

func cancel(unit):
	if unit.entering and rooms.has(unit.entering):
		var room = rooms[unit.entering]
		if room.reserved==unit.id: room.reserved = 0
	unit.entering = 0

func leave(game,unit,force=false) -> bool:
	if not unit.room: return true
	var room = rooms[unit.room]
	var door = _door(game,room,unit.door)
	if not door.is_finite() and not force: return false
	room.occupant = 0
	unit.room = 0
	unit.dug_in=false
	unit.fortified = false
	unit.cover = 1.
	unit.base_cover=1.
	unit.pos = door if door.is_finite() else unit.door
	unit.door = unit.pos
	unit.vel = Vector2.ZERO
	Motion.assign(unit,"stop",unit.pos,0,game.tick)
	return true

func remove(game,id:int):
	var room = rooms.get(id)
	if not room: return
	var unit = game.entities.get(room.occupant)
	if unit:
		leave(game,unit,true)
		if unit.owner==0: game.events.append({type="quarters",notice="Trench lost   /   Section evacuated" if room.facility==5 else "Building lost   /   Section evacuated"})
	var inbound = game.entities.get(room.reserved)
	if inbound:
		cancel(inbound)
		Motion.assign(inbound,"stop",inbound.pos,0,game.tick)
	rooms.erase(id)
	if projects.erase(id): version+=1

func fortify(game,unit) -> String:
	if not unit.room: return "Garrison a trench or building first"
	var room = rooms[unit.room]
	if room.working or room.progress>=1.: return "Fortification already ordered"
	var player = game.players[unit.owner]
	var cost = 0 if game.sandbox else Book.rules.fortification_price
	if player.credits<cost: return "Need %d credits"%cost
	player.credits-=cost
	room.working = true
	projects[room.id] = room
	version+=1
	return ""

func advance(game,unit):
	if unit.entering:
		var room = rooms.get(unit.entering)
		if room==null or unit.order not in ["move","stop"]:
			cancel(unit)
		elif unit.pos.distance_to(unit.dest)<1.6:
			unit.door = unit.pos
			cancel(unit)
			room.occupant = unit.id
			unit.room = room.id
			unit.dug_in=room.facility==5
			if unit.dug_in: unit.yaw=room.yaw
			unit.pos = room.box.get_center()
			unit.vel = Vector2.ZERO
			Motion.assign(unit,"stop",unit.pos,0,game.tick)
			if unit.owner==0:
				var text="Garrison in place" if not unit.dug_in else "Section dug in"
				if room.progress>=1.: text+="   /   Fortified"
				elif not room.working: text+="   /   Fortify with U"
				game.events.append({type="quarters",notice=text})
		elif unit.order=="stop":
			cancel(unit)
	if not unit.room: return
	var room = rooms[unit.room]
	if room.working and room.progress<1.:
		room.progress = minf(1.,room.progress+(Book.boosted(Book.rules.fortify_speed_bonus) if unit.design==11 else 1.)/(30.*Book.rules.fortification_time))
		if room.progress>.99999:
			room.progress = 1.
			room.working = false
			if unit.owner==0: game.events.append({type="quarters",notice="Fortification complete"})
	unit.fortified = room.progress>=1.
	var shelter=Book.BUILDINGS[5] if unit.dug_in else Book.rules
	unit.cover=lerpf(shelter.occupied_multiplier,shelter.fortified_multiplier,room.progress)
