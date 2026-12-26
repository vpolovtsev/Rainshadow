extends RefCounted

# [FICTIONAL] Game rules and numeric assumptions. Unit ratings and economy are in data/balance.json.

static func forward(yaw: float) -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))

static func bearing(dir: Vector2) -> float:
	return atan2(-dir.x, -dir.y)

static func assign(e, cmd: String, point: Vector2, target: int, tick: int):
	if e.circles and e.delay <= tick:
		e.previous_center = e.dest
	if e.has("screen"): e.screen=-1
	e.erase("backing")
	e.order = cmd
	e.dest = point
	e.target = target
	e.cursor = -1
	e.hold = false
	e.delay = tick + (0 if e.linked or cmd == "stop" else 24)
	if cmd == "stop":
		e.dest = e.pos
		if e.circles:
			e.dest += forward(e.yaw).orthogonal() * e.orbit_radius * e.bank

static func _wing(e, half: float, dt: float, pending: bool):
	# Travel at cruise speed even with no order. The tangent field around
	# the destination has a stable radius, unlike steering toward a point.
	var radius = e.orbit_radius
	var limit = Vector2.ONE * (half - 1.32 * radius)
	var center = (e.previous_center if pending else e.dest).clamp(-limit, limit)
	var delta = center - e.pos
	var distance = delta.length()
	var course = delta.normalized()
	if distance < radius * 2.2:
		if not pending and (e.order == "advance" or e.order == "move"):
			e.order = "stop"
		var tangent = -course.orthogonal() * e.bank
		course = tangent + course * (distance / radius - 1.0) * 2.5
	if course.is_zero_approx():
		course = forward(e.yaw)
	var omega = e.pace / radius
	# Reserve turning room along the projected course, not an entire
	# no-fly strip: a pass along an edge must still reach a corner order.
	var heading = forward(e.yaw)
	var horizon = (e.pos + heading * (radius * 1.32)).abs()
	var clearance = half - maxf(horizon.x, horizon.y)
	if clearance > radius * 0.58:
		e.edge_turn = 0.0
	elif clearance < radius * 0.14 and e.edge_turn == 0.0:
		# Commit to the safer turning circle. Recomputing which way to
		# bank half-way around a corner can cancel yaw while still moving.
		var offset = heading.orthogonal() * (radius / 2.35)
		var left = (e.pos + offset).abs()
		var right = (e.pos - offset).abs()
		e.edge_turn = 1.0 if maxf(left.x, left.y) < maxf(right.x, right.y) else -1.0
	var wanted = clampf(angle_difference(e.yaw, bearing(course)) / (dt * 4.0), -omega, omega)
	var response = omega * 4.0
	if e.edge_turn != 0.0:
		wanted = e.edge_turn * omega * 2.35
		response = omega * 21.0
	e.turn = move_toward(e.turn, wanted, response * dt)
	e.yaw += e.turn * dt
	e.vel = forward(e.yaw) * e.pace
	e.pos += e.vel * dt
	e.travel += e.pace * dt

static func _waypoint(game, e) -> Vector2:
	if e.air:
		return e.dest
	var nav = game.ground
	var tracks=e.kind==2 or e.kind==3
	if e.cursor < 0 or e.path_end.distance_squared_to(e.dest) > 16.0:
		e.path = nav.route(e.pos, e.dest,tracks)
		e.path_end = e.dest
		e.cursor = 0
		e.revision = nav.revision
	elif e.revision != nav.revision:
		# Adding a wall in a different yard must not disturb this march.
		e.revision = nav.revision
		if e.cursor < e.path.size() and not nav.clear_path(e.pos, e.path[e.cursor],tracks):
			e.cursor = -1
			return _waypoint(game, e)
	while e.cursor < e.path.size() - 1 and e.pos.distance_squared_to(e.path[e.cursor]) < 1.5:
		e.cursor += 1
	if e.cursor < e.path.size():
		return e.path[e.cursor]
	return e.pos

static func step(game, e, dt: float):
	var pending = e.delay > game.tick
	if e.circles:
		_wing(e, game.half, dt, pending)
		return
	var active = not pending and e.order != "stop" and not e.hold
	var speed = e.vel.length()
	if not active and speed <= 0.0:
		return
	var old_angle:float=e.yaw
	var course = forward(e.yaw)
	# A tank may be braking in reverse after a new order. Preserve its
	# current travel direction until the tracks actually stop.
	var reverse=e.kind==2 and course.dot(e.vel)<-.001
	var wish = 0.0
	var decel = e.accel * 1.5
	if active:
		var aim = _waypoint(game, e) - e.pos
		var distance = aim.length()
		if distance < 0.48:
			if e.order == "move" or e.order == "advance":
				e.order = "stop"
		else:
			var heading = aim / distance
			if distance > 4.0 and not e.flow.is_zero_approx():
				heading = (heading + e.flow).normalized()
			var turn = e.steer * (1.0 - 0.38 * speed / e.pace)
			if e.get("backing",false) and (e.cursor<e.path.size()-1 or course.dot(heading)>-.14):
				e.erase("backing")
			var back=e.get("backing",false)
			if speed<.001 or reverse==back:
				reverse=back
				var facing=-heading if reverse else heading
				e.yaw=rotate_toward(e.yaw,bearing(facing),dt*turn)
				course=forward(e.yaw)
				var alignment=maxf(.0,course.dot(facing))
				var pace=e.pace*e.surface*(.682 if reverse else 1.)
				wish=minf(pace,sqrt(2.*decel*distance))*alignment*alignment
	if reverse: course=-course
	speed = move_toward(speed, wish, dt * (e.accel if wish > speed else decel))
	var next = e.pos + course * (speed * dt)
	var tracks=e.kind==2 or e.kind==3
	if not e.air and not game.ground.open(next,tracks) and game.ground.open(e.pos,tracks):
		e.cursor = -1
		e.vel = Vector2.ZERO
		return
	var limit = Vector2.ONE * (game.half - 3.0)
	next = next.clamp(-limit, limit)
	e.vel = (next - e.pos) / dt
	var start:Vector2=e.pos
	e.travel += e.pos.distance_to(next)
	e.pos = next
	if tracks or e.kind==9:
		game.ground.crossing.sweep(game,e,start,old_angle)
