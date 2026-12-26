extends RefCounted

# [FICTIONAL] Game rules and numeric assumptions. Unit ratings and economy are in data/balance.json.

const Book = preload("res://code/book.gd")
const Ground = preload("res://code/sim/ground.gd")
const Intel = preload("res://code/sim/intel.gd")
const Motion = preload("res://code/sim/motion.gd")
const Encounters = preload("res://code/sim/encounters.gd")
const Production = preload("res://code/sim/production.gd")
const Territory = preload("res://code/sim/territory.gd")
const Port = preload("res://code/sim/port.gd")
const Commanders = preload("res://code/sim/commanders.gd")

var cfg: Dictionary
var half: float
var home_yaw: float
var starts: Array[Vector2] = []
var time = 0.0
var tick = 0
var winner = -1
var defeated = false
var players: Array = []
var entities: Dictionary = {}
var sectors: Array = []
var orbit: Dictionary
var events: Array = []
var clarity: float
var ground = Ground.new()
var quarters = preload("res://code/sim/quarters.gd").new()
var front = preload("res://code/sim/front.gd").new()
var earnings = preload("res://code/sim/earnings.gd").new()
var intel = Intel.new()
var smoke = preload("res://code/sim/smoke.gd").new()
var _next_id = 1
var _sites = []
var unseen_cuts = []
var _dead = []
const Drop=preload("res://code/sim/drop.gd")
var flights=[]
var sandbox

func setup(config: Dictionary, free_play:bool=false):
	if Book.roster.is_empty(): Book.configure()
	cfg = config.duplicate()
	sandbox = preload("res://code/sim/sandbox.gd").new(cfg.faction,cfg.region) if free_play else null
	tick = 0
	time = 0.0
	winner = -1
	defeated = false
	_next_id = 1
	_dead.clear()
	flights.clear()
	unseen_cuts.clear()
	smoke.reset()
	intel.reset()
	intel.smoke=smoke
	quarters.rooms.clear()
	quarters.projects.clear()
	quarters.version+=1
	quarters.sequence = -1
	_sites.clear()
	starts.clear()
	sectors.clear()
	players.clear()
	entities.clear()
	events.clear()
	clarity = [1.0, 1.0, 0.90, 0.84][Book.weather(cfg)]
	var rng = RandomNumberGenerator.new()
	rng.seed = cfg.seed
	Territory.layout(self, rng)
	ground.setup(half,starts,int(cfg.region),int(cfg.seed))
	orbit=Port.initial(self)
	for i in cfg.players:
		var team = i if cfg.ffa else i % 2
		var player = {id=i, team=team, faction=(cfg.faction + i) % 4, credits=float(Book.rules.opening_credits),
			income=0., hectares=0., alive=true, muster=0, think=17 + i * 7}
		players.append(player)
		var home = starts[i]
		var fwd = -home.normalized()
		var right = Vector2(-fwd.y, fwd.x)
		var yaw = Motion.bearing(fwd)
		if i == 0:
			home_yaw = yaw
		if sandbox and i>0: continue
		create(player, 0, true, home, yaw)
		create(player, 1, true, home + right * 18.0 + fwd * 4.0, yaw)
		create(player, 0, false, home + fwd * 17.0 + right * 5.0, yaw)
		create(player, 2, false, home + fwd * 20.0 - right * 3.0, yaw)
	front.setup(half)
	if not sandbox: front.update(self)
	earnings.reset(players[0])
	set_obstacles([])
	if not sandbox: intel.refresh(self)

func set_obstacles(rects: Array):
	ground.replace(rects, entities)

func create(player, kind: int, building: bool, p: Vector2, yaw: float) -> Dictionary:
	var design = kind
	var spec = Book.BUILDINGS[kind] if building else Book.unit(kind,player.faction)
	if not building: kind = Book.CHASSIS[design]
	var air = not building and spec.air
	var circles = air and (kind == 5 or kind == 7)
	var foot = not building and kind < 2
	var pace = 0.0
	var sight = 0.0
	var box = Rect2()
	if building:
		sight = spec.sight
		box = Ground.footprint(kind, p, yaw)
	else:
		sight = spec.sight * 5.0
		pace = spec.speed * [1.0, 1.0, 2.0, 2.0, 2.2, 2.4, 2.2, 3.4, 2.8, 2.15][kind]
	if circles and maxf(absf(p.x), absf(p.y)) > half - 85.0:
		yaw = Motion.bearing(-p)
	var fwd = Motion.forward(yaw)
	var edge = Vector2.ONE * (half - 4.0)
	var e = {
		id=_next_id, kind=kind, design=design, spec=spec, owner=player.id, team=player.team, faction=player.faction,
		building=building, air=air, box=box, pos=p, yaw=yaw, travel=0.0,
		vel=fwd * pace if circles else Vector2.ZERO, hp=float(spec.hp), max_hp=float(spec.hp),
		count=1 if building else spec.count, dest=p, previous_center=p, order="stop", linked=true,
		edge_turn=0.0,
		radius=0.0 if building else spec.radius * 3.0,
		kit=false, radio=false, room=0, dug_in=false, entering=0, door=p, fortified=false, progress=1.0, queue=[], produced=0.0, elapsed=0,
		rally=(p + fwd * 26.0).clamp(-edge, edge), target=0, hold=false, delay=0, ready=0,
		visible=player.team == 0, seen=1 << player.team, sight=sight, charge={}, incoming={},
		view2=0.0, link2=208.0 * 208.0 if building else 150.0 * 150.0,
		pace=pace, surface=1.0, cover=1.0, flow=Vector2.ZERO, circles=circles,
		orbit_radius=34.0 if kind == 7 else 14.0, turn=0.0, bank=1.0 if _next_id % 2 else -1.0,
		steer=4.5 if foot else (2.6 if air else 1.55), accel=7.5 if air else (3.5 if foot else 2.8),
		path=PackedVector2Array(), cursor=-1, path_end=p, revision=0,
	}
	if foot and e.visible: e.introduced=tick
	_next_id += 1
	entities[e.id] = e
	if building:
		_sites.append(e)
		if kind<=5: quarters.register_room(e.box,yaw,e.id,e.team,spec.size,[6.3,3.5,5.1,5.8,2.2,1.74][kind],kind)
	return e

func visible_at(p: Vector2) -> bool:
	return sandbox!=null or intel.observes(p, 0)

func _playing() -> bool:
	return winner == -1 and players[0].alive

func can_build(kind: int, pos: Vector2, yaw: float) -> bool:
	return _playing() and Production.validate(self, players[0], kind, pos, yaw).is_empty()

func build(kind: int, pos: Vector2, yaw: float) -> String:
	if not _playing():
		return "Command unavailable"
	return Production.build(self, players[0], kind, pos, yaw)

func train(id: int, kind: int) -> String:
	if not _playing():
		return "Command unavailable"
	return Production.train(self, players[0], id, kind)

func upgrade(id: int, what: String) -> String:
	if not _playing():
		return "Command unavailable"
	return Production.upgrade(self, players[0], id, what)

func orbital(cmd: String) -> String:
	if not _playing():
		return "Command unavailable"
	return Port.operate(self, players[0], cmd)

func shelter(id:int, command:String, building_id=0) -> String:
	var unit = entities.get(id)
	if not _playing() or not unit or unit.owner!=0: return "Select your section"
	if command=="enter": return quarters.request(self,unit,building_id)
	if command=="fortify": return quarters.fortify(self,unit)
	if command=="leave" and unit.room: return "" if quarters.leave(self,unit) else "Exit blocked"
	return "Choose a garrisoned section"

func seek_cover(id:int,item,point:Vector2) -> String:
	var e=entities.get(id)
	if not e or e.building or e.kind>=2 or not item.active or not point.is_finite():
		return "No open position on this side"
	var reason=order([id],"move",point)
	if reason.is_empty(): e.screen=item.id
	return reason


func order(ids: Array, cmd: String, p: Vector2, target_id: int = 0) -> String:
	if not _playing():
		return "Command unavailable"
	if cmd not in ["move", "advance", "engage", "ground", "stop", "rally"]:
		return "Unknown order"
	if cmd == "engage":
		var target = entities.get(target_id)
		if target == null or not target.visible or target.team == 0:
			return "No hostile contact"
		p = target.pos
	var group = []
	var center = Vector2.ZERO
	var delayed = false
	for id in ids:
		var e = entities.get(id)
		if e == null or e.owner != 0:
			continue
		if cmd == "rally":
			if not e.building or e.kind < 1 or e.kind > 3:
				continue
		elif e.building or cmd in ["ground", "engage"] and e.spec.damage <= 0:
			continue
		quarters.cancel(e)
		if e.room and cmd not in ["stop","engage","ground"] and not quarters.leave(self,e): continue
		group.append(e)
		center += e.pos
	if group.is_empty():
		return "Select a production site" if cmd == "rally" else "No selected formation can take this order"
	center /= group.size()
	var edge = Vector2.ONE * (half - 4.0)
	p = p.clamp(-edge, edge)
	var axis = center.direction_to(p)
	if axis.is_zero_approx():
		axis = Motion.forward(home_yaw)
	var across = ceili(sqrt(float(group.size())))
	var rows = ceili(float(group.size()) / across)
	for i in group.size():
		var e = group[i]
		if cmd == "rally":
			e.rally = p
			continue
		var at = p
		if group.size() > 1 and (cmd == "move" or cmd == "advance"):
			var row = floori(float(i) / across)
			var width = mini(across, group.size() - row * across)
			at += axis.orthogonal() * (i % across - 0.5 * (width - 1)) * 7.0
			at -= axis * (row - 0.5 * (rows - 1)) * 7.0
			at = at.clamp(-edge, edge)
		if cmd=="move": smoke.disengage(self,e,at)
		Motion.assign(e, cmd, at, target_id, tick)
		if cmd=="move" and e.kind==2: smoke.pulling_back(self,e,at)
		delayed = delayed or e.delay > tick
	events.append({type="move" if cmd in ["advance", "move"] else "order",
		pos=center if cmd == "stop" else p, delayed=delayed, cmd=cmd})
	return ""

func damage(e, points: float,contact=Vector3.INF,direction=Vector3.ZERO):
	if e.hp <= 0.0:
		return
	e.hp = maxf(0.0, e.hp - points)
	# [FICTIONAL] Local HUD warning includes blast and building damage.
	if e.owner==0 and points>.0: e.alert_tick=tick
	# [FICTIONAL] Outdoor art can choose the visible member nearest a
	# Sandbox click. These fields never enter damage or target scoring.
	if not e.building and e.kind<2 and points>.0:
		e.foot_contact=contact
		e.foot_direction=direction
		# [FICTIONAL] Keep the position and strength at this hit, even
		# if the survivors move before a scout reaches the scene. Use the
		# same observer gate as terrain cuts. No actor, team, health or
		# orders are retained. Enclosed rooms have no outside pose.
		var new_contact=e.visible and e.get("introduced",-1)==tick
		if (not e.visible or new_contact) and (not e.room or e.dug_in):
			var remaining=ceili(e.spec.count*e.hp/e.max_hp)
			if remaining<e.count:
				# A newly revealed section may be gone before a renderer
				# has even seen the first member. Keep just the missed slots.
				var stream=events if new_contact else unseen_cuts
				stream.append({type="discovery",quiet=true,immediate=new_contact,pos=e.pos,yaw=e.yaw,vel=e.vel,
					id=e.id,design=e.design,kind=e.kind,faction=e.faction,
					count=e.count,left=remaining,channel=e.dug_in,direction=direction})
	if not e.building and e.kind >= 2 and points > 0.:
		e.strikes = e.get("strikes",0)+1
		if e.kind in [7,8]:
			e.last_air_contact=contact
			e.last_air_direction=direction
	if e.building and e.kind<=5 and points>.0:
		var destroyed=e.hp<=.0
		var opening=e.kind<4 and e.progress>=1. and e.hp<=.35*e.max_hp
		if destroyed or opening and e.get("next_break",INF)>=e.hp:
			_break_site(e,contact,direction,destroyed)
	if e.hp <= 0.0:
		if not sandbox and e.building and e.kind == 0:
			# Losing the house ends this player's commands immediately, even
			# for formations whose turn falls later on the same tick.
			players[e.owner].alive = false
			players[e.owner].income = 0.0
		_dead.append(e)
	elif not e.building and e.kind <= 1:
		e.count = ceili(e.spec.count * e.hp / e.max_hp)

# [FICTIONAL] On a live structure, damage carries an actual contact or
# a direction of arrival. Height is relative to the placed foundation.
# Presentation can be deferred or stepped independently of this state.
func _break_site(e,at:Vector3,heading:Vector3,whole:bool):
	if not e.has("shell"):
		e.shell=Ground.Frame.new("station%d"%e.kind,Vector3(e.pos.x,0.,e.pos.y),e.yaw,e.spec.size,hash([cfg.seed,e.id]))
		e.fractures=[]
	var frame=e.shell
	if not at.is_finite():
		var front=frame.base.basis.inverse()*(-heading)
		var offset=Vector2(front.x,front.z)
		if offset.length_squared()<.01: offset=Vector2.UP
		var u=offset.normalized()/(frame.span*.5)
		var point=offset.normalized()*.83/maxf(absf(u.x),absf(u.y))
		at=frame.base*Vector3(point.x,1.21,point.y)
	var strength=6.5 if whole else (3.74 if e.fractures.is_empty() else 2.24)
	var fracture=frame.cut(at,strength,whole,tick,heading)
	if fracture.is_empty() and e.fractures.is_empty() and not whole:
		# A point inside a hollow room should load its closest wall.
		var closest=frame.base.affine_inverse()*at
		var length=INF
		for q in frame.graph.points:
			var sq=closest.distance_squared_to(q)
			if sq<length:
				length=sq
				at=frame.base*q
		fracture=frame.cut(at,strength,false,tick,heading)
	if fracture.is_empty(): return
	fracture.visible=e.visible
	fracture.tick=tick
	e.fractures.append(fracture)
	if fracture.whole:
		e.hp=.0
		return
	e.next_break=e.hp-.087*e.max_hp
	quarters.remove(self,e.id)
	e.breached=fracture.box
	ground.rebuild(entities)
	if e.visible: events.append({type="breach",pos=Vector2(at.x,at.z),id=e.id,kind=e.kind,yaw=e.yaw})

func blast(p: Vector2, radius: float, source="ground", remains=null, surface_only:bool=false,contact=Vector3.INF,aimed=0,drift=Vector3.ZERO,airfall=false):
	if radius<=0.: return
	var street=ground.street_radius(radius,contact,aimed)
	if street<.12: street=.0
	ground.mark(p, street)
	var cuts = {} if surface_only else ground.strike(self,p,radius,contact,aimed,drift,street)
	var event = {type="blast",pos=p,radius=radius,street=street,source=source,plots=cuts}
	if street>.0: event.field=ground.field.impact(ground,p,street,drift)
	if aimed and contact.is_finite(): event.contact=contact
	if airfall: event.airfall=true
	# Keep unobserved scenery with the same deferred ground change. Never
	# retain a full entity, its orders, or the live formation in the fog.
	if remains!=null: event.remains=remains
	if visible_at(p):
		events.append(event)
		return event
	else:
		event.quiet=true
		unseen_cuts.append(event)

# [FICTIONAL] Publish sandbox edits at the current instant. Movement,
# production and the normal match still advance exclusively through step.
func flush_sandbox() -> bool:
	if not sandbox: return false
	if not _dead.is_empty(): _purge()
	return not events.is_empty()

func _purge():
	var rebuild = false
	var eliminated = false
	for e in _dead:
		if e.building: quarters.remove(self,e.id)
		else:
			quarters.cancel(e)
			if e.room: quarters.leave(self,e,true)
		var lost={type="lost",id=e.id,owner=e.owner,pos=e.pos,kind=e.kind,
			building=e.building,design=e.design,faction=e.faction,yaw=e.yaw,
			air=e.air,strikes=e.get("strikes",0)}
		if e.has("foot_contact"):
			lost.foot_contact=e.foot_contact
			lost.foot_direction=e.foot_direction
		if e.has("fractures"):
			lost.fractures=e.fractures
			lost.stage=e.progress
		# [FICTIONAL] Stop issuing orders on the loss tick. A moving hull
		# changes the ground once, when its flight ends. Hidden losses keep
		# just the same compact appearance record as a deferred ground cut.
		var falling=not e.building and e.kind in [7,8]
		if falling:
			var arc=Drop.new().launch(e,half)
			flights.append(arc)
			if e.visible: lost.drop=arc
			else:
				lost.pos=arc.stop
				lost.landing=arc.ending()
				arc.abandoned=lost
		if e.visible: events.append(lost)
		if not falling and (e.building or e.kind > 1):
			var effect = "vehicle" if not e.building else ("structure" if e.kind<=4 else "cover")
			blast(e.pos, (6.5 if e.kind<=4 else 2.1) if e.building else (1.35 if e.air and e.kind<7 else 3.),effect,null if e.visible else lost)
		if e.building:
			_sites.erase(e)
			rebuild = rebuild or Ground.hard(e.kind)
			if not sandbox and e.kind == 0:
				eliminated = true
		entities.erase(e.id)
	_dead.clear()
	if eliminated:
		for id in entities.keys():
			var e = entities[id]
			if not players[e.owner].alive:
				if e.building: quarters.remove(self,e.id)
				else:
					quarters.cancel(e)
					if e.room: quarters.leave(self,e,true)
				if e.building:
					_sites.erase(e)
				entities.erase(id)
		# A free-for-all can end for the player with several other teams
		# still standing. Do not name one of those teams as a false winner.
		var remaining = -1
		var multiple = false
		defeated = true
		for player in players:
			if not player.alive:
				continue
			if player.team == 0:
				defeated = false
			if remaining >= 0 and remaining != player.team:
				multiple = true
			remaining = player.team
		winner = -1 if multiple else remaining
		if defeated or winner >= 0:
			events.append({type="finish", pos=starts[0], winner=winner, defeated=defeated})
	if rebuild:
		ground.rebuild(entities)
	if eliminated:
		front.update(self)
		intel.refresh(self)
		Territory.update(self)

# One fixed 1/30 second tick. Expensive decisions use staggered six-tick
# phases; movement and production advance on every tick, including 4x play.
func step(dt: float):
	# Publish previously unobserved ground changes only on discovery.
	if tick%12==0 and not unseen_cuts.is_empty():
		var pending = []
		for cut in unseen_cuts:
			if visible_at(cut.pos): events.append(cut)
			else: pending.append(cut)
		unseen_cuts=pending
	if defeated or winner >= 0 or dt <= 0.0:
		return
	tick += 1
	time = tick / 30.0
	if not smoke.charges.is_empty(): smoke.advance(self)
	for i in range(flights.size()-1,-1,-1):
		var arc=flights[i]
		if arc.step():
			blast(arc.stop,arc.radius,"vehicle",arc.abandoned,false,Vector3.INF,0,Vector3.ZERO,arc.abandoned==null)
			flights.remove_at(i)
	if not sandbox: _contest(dt)
	for site in _sites:
		if site.hp>0.: Production.step(self, site)
	if not sandbox:
		if tick % 6 == 0:
			intel.refresh(self)
			Territory.update(self)
	Port.step(self)
	for id in entities:
		var e = entities[id]
		if e.hp <= 0.0 or not players[e.owner].alive:
			continue
		if not sandbox and (tick + id) % 6 == 0:
			Encounters.consider(self, e)
		if not e.building and e.hp > 0.0:
			if not e.room: Motion.step(self, e, dt)
			if e.entering or e.room: quarters.advance(self,e)
	ground.crossing.flush(self)
	if not _dead.is_empty():
		_purge()

func _contest(dt:float):
	for player in players:
		if not player.alive:
			continue
		var payment=player.income*dt
		player.credits+=payment
		if player.id==0: earnings.deposit(player,payment)
		if player.id != 0 and tick >= player.think:
			Commanders.think(self, player)
			player.think = tick + 87 + player.id
