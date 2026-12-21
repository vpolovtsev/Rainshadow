extends RefCounted
# [FICTIONAL] Presentation rig, movement and surface response use game values.

# Root position and heading belong to the match presenter. Only the suspended
# body, disc inclination and shutter phase live in this visual component.
const Surfaces=preload("res://code/flight/surfaces.gd")
const ALLOY=preload("res://code/flight/alloy.gdshader")
const Aviator=preload("res://code/flight/aviator.gd")
const Hangar=preload("res://code/flight/hangar.gd")
const CASTINGS = preload("res://code/flight/castings.gdshader")
const COMBINER=preload("res://code/flight/combiner.gdshader")
const INSTRUMENTS = preload("res://code/flight/instruments.gdshader")
const Lift=preload("res://code/flight/lift.gd")
const Arrival=preload("res://code/flight/arrival.gd")
const Rotor = preload("res://code/flight/rotor.gd")
const LAMINATE = preload("res://code/flight/laminate.gdshader")
const ENAMEL = preload("res://code/flight/enamel.gdshader")
const DISC_SIZE = Rotor.SIZE
const LOBES = Rotor.COUNT
# [FICTIONAL] Strokes per second in the edited audio. The short
# exposure lets a blade strobe in either direction on slower cameras.
const CADENCE = [19.24,20.78,20.12,10.44]

class Airframe extends Node3D:
	var body = Node3D.new()
	var rotary: bool
	var initialized = false
	var stream: float
	var old_heading: float
	var turn = 0.0
	var lag_speed: Vector2
	var lag_height: float
	var attitude = Vector3.ZERO
	var rate = Vector3.ZERO
	var crown: Node3D
	var fin: Node3D
	var tilt = Vector3.ZERO
	var main: Rotor
	var tail: Rotor
	var lift=.85
	var rehearsal:Lift
	var spool: float
	var phase: Vector2
	var sweep = 0.011
	var buoyancy = 0.0
	var drift = Vector2.ZERO
	var deck: MeshInstance3D
	var pilots=[]
	var jet:Surfaces
	var retired=false
	var descent:Arrival

	func rest_on(ground):
		if descent: descent.settle(ground)

	func vacate():
		for pilot in pilots: pilot.free()
		if not pilots.is_empty(): set_meta(&"changed_geometry",true)
		pilots.clear()

	func _notification(what: int):
		if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
			# Hidden actors can cross the map before their next sample.
			# Seed heading, altitude and velocity from the next placed pose;
			# keep the shutter phase, not inertia from the last sighting.
			initialized = false
			turn = 0.0
			rate = Vector3.ZERO
			tilt = Vector3.ZERO
			buoyancy = 0.0
			drift = Vector2.ZERO
			sweep = 0.011

var humidity=.957
var _weather = FastNoiseLite.new()
var _fans = {}
var _wardrobe={}
var _coatings = {}

func _init():
	_weather.seed = 8429
	_weather.frequency = 0.34
	_weather.fractal_octaves = 2

func spawn(e: Dictionary) -> Node3D:
	var a = Airframe.new()
	a.rotary = e.kind == 8
	a.stream = float((int(e.id) * 4093 + e.faction * 457 + e.kind * 113) % 2029)
	a.body.name = "Carriage"
	a.add_child(a.body)
	var style: int = e.faction
	var scene=Hangar.acquire(e.kind,style)
	a.body.add_child(scene.instantiate())
	_glaze(a, style)
	if a.rotary:
		a.crown = a.body.find_child("CrownHub", true, false)
		a.fin = a.body.find_child("FinHub", true, false)
		a.main=Rotor.new()
		a.main.fit(a.crown,style,false,_fans)
		a.tail=Rotor.new()
		a.tail.fit(a.fin,style,true,_fans)
		a.spool = 0.87 + fmod(a.stream * 0.117, 0.08)
		a.phase = Vector2(fmod(a.stream, TAU), fmod(a.stream * 1.91, TAU))
		_spin(a, style, 0.0, a.spool)
	else:
		a.jet=Surfaces.new().fit(a,style)
	return a

func release(root: Airframe, e:Dictionary, ground, wear, arc, quiet=false, study=false, barriers=null):
	wear.apply(root,e,true)
	root.descent=Arrival.new()
	root.descent.body.barriers=barriers
	return root.descent.start(root,e,ground,arc,CADENCE[e.faction],quiet,study)

func _glaze(a: Airframe, style:int):
	var polarized=style==1 if a.rotary else style==0
	# One shared coating per imported material, no per-frame camera uniforms.
	# The GLB itself also carries ordinary alpha glass for offline preview.
	for part: MeshInstance3D in a.body.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var source = part.mesh.surface_get_material(i) as StandardMaterial3D
			var glass = source.resource_name.ends_with("_glass")
			var paint=source.resource_name.ends_with("_skin")
			var panel=source.resource_name.ends_with("_instruments")
			if panel: a.deck=part
			if not _coatings.has(source):
				var film = ShaderMaterial.new()
				if glass or paint:
					film.shader = LAMINATE if glass else ENAMEL
					film.set_shader_parameter(&"film", source.albedo_texture)
					film.set_shader_parameter(&"response", source.roughness_texture)
					if glass:
						film.set_shader_parameter(&"dichroic", 0.243 if polarized else 0.105)
					else:
						film.set_shader_parameter(&"relief", source.normal_texture)
				elif source.resource_name.ends_with("_alloy"):
					film.shader=ALLOY
					film.set_shader_parameter(&"tube",Surfaces.DATA.get_meta("engine%d"%style))
					film.set_shader_parameter(&"lip_radius",Surfaces.DATA.get_meta("ring%d"%style))
				elif source.resource_name.ends_with("_combiner"):
					film.shader=COMBINER
				elif panel:
					film.shader=INSTRUMENTS
					film.set_shader_parameter(&"consoles",load("res://assets/units/flight/consoles.png"))
				else:
					film.shader=CASTINGS
					if source.resource_name.ends_with("_cabin"):
						film.set_shader_parameter(&"enclosed",1.)
					elif source.resource_name.ends_with("Hub"):
						film.set_shader_parameter(&"pivot",1.)
				preload("res://code/aftermath.gd").bind_wear(film)
				_coatings[source] = film
			part.set_surface_override_material(i, _coatings[source])

func pose(node: Node3D, e: Dictionary, _terrain, dt: float, clock: float, distance: float):
	var a: Airframe = node
	if not a.retired:
		if distance>Aviator.EXIT and not a.pilots.is_empty():
			a.vacate()
		elif distance<Aviator.ENTER and a.pilots.is_empty():
			_board(a,e,clock)
	var first = not a.initialized
	if dt <= 0.0 and not first:
		return
	var heading = a.rotation.y
	var velocity: Vector2 = e.vel
	var speed = velocity.length()
	if first:
		# The viewer assigns velocity only after spawning. Seed from the
		# first placed sample, even when entering the catalogue on Freeze.
		a.lag_speed = velocity
		a.lag_height = a.position.y
		a.initialized = true
	else:
		# Unwrap before filtering. A heading wrap is not an impulse.
		var change = wrapf(heading - a.old_heading, -PI, PI)
		a.turn = lerpf(a.turn, change / dt, 1.0 - exp(-8.8 * dt))
	a.old_heading = heading
	var lift_lag = 0.46 if a.rotary else 0.84
	a.lag_height = lerpf(a.lag_height, a.position.y, 1.0 - exp(-dt / lift_lag))
	# Inertial height, not a hard clamp that suddenly follows every ripple
	# in the ground. The follow lens tracks this carriage in world space.
	var lag = a.lag_height - a.position.y
	var height_error = lag / sqrt(1.0 + lag * lag * (0.067 if a.rotary else 0.028))
	var wind = _weather.get_noise_2d(clock, a.stream)
	var eddy = _weather.get_noise_2d(clock * 1.61, a.stream + 113.7)
	var thermal = _weather.get_noise_2d(clock * 0.58, a.stream + 37.2)
	var gust = _weather.get_noise_2d(clock * 3.42, a.stream - 64.5)
	var pitch: float
	var roll: float
	var slip: float
	var heave: float
	if a.rotary:
		var right = Vector2(cos(heading), -sin(heading))
		var forward = Vector2(right.y, -right.x)
		# Average over this sample interval. A derivative at the start of
		# the frame overstates the load (and phase) at lower frame rates.
		var delta_v = (velocity - a.lag_speed) * (1.0 - exp(-dt / 0.38))
		a.lag_speed += delta_v
		var acceleration = delta_v / dt if dt > 0.0 else Vector2.ZERO
		var drive = clampf(velocity.dot(forward) * 0.052, -1.0, 1.0)
		var surge = clampf(acceleration.dot(forward) * 0.009, -0.083, 0.083)
		var sway = clampf(acceleration.dot(right) * 0.016, -0.206, 0.206)
		pitch = 0.009 - drive * 0.069 - surge - height_error * 0.018 + 0.045 * wind + 0.012 * gust
		roll = -sway + clampf(a.turn * 0.097, -0.11, 0.11) + 0.078 * eddy - 0.041 * thermal
		slip = clampf(-a.turn * 0.143, -0.19, 0.19) + thermal * 0.054 - eddy * 0.025
		var load_factor = minf(1.0, absf(surge) * 2.1 + absf(sway) + absf(drive) * 0.36)
		# The lighter disc leads the suspended cabin into acceleration, then
		# returns towards level as the cabin swings through the stop.
		var lead = Vector3(-surge * 0.41 + gust * 0.017, 0.0, -sway * 0.28 - eddy * 0.024)
		a.tilt = a.tilt.lerp(lead, 1.0 - exp(-dt * 9.8))
		a.lift=clampf(.724+load_factor*.31-.063*height_error+wind*.093,.403,1.)
		if not a.rehearsal:
			_spin(a,e.faction,dt,.94+.085*load_factor+.026*wind,distance)
		heave = wind * 0.43 + eddy * 0.125 - load_factor * 0.25 - (1.0 - a.spool) * 0.92
	else:
		# Round out of a bank progressively. A sustained catalogue turn can
		# still vary in steepness as the airstream rises under one wing.
		roll = atan(speed * a.turn * (0.079 + thermal * 0.023)) + 0.093 * eddy
		roll = clampf(roll, -1.19, 1.19)
		pitch = 0.029 + 0.053 * roll * roll - 0.017 * height_error + 0.034 * wind + 0.009 * gust
		slip = clampf(-a.turn * 0.056, -0.074, 0.074) + thermal * 0.026
		if a.jet.course:
			# The private F4 flight uses the local path tangent. Keep the
			# same inertia and airstream variation as the match presenter.
			roll=a.jet.course.bank+.039*eddy
			pitch=a.jet.course.climb+.031+.032*roll*roll+.022*wind
			height_error*=.08
		heave = wind * 0.52 + thermal * 0.42 - roll * roll * 0.39
	# Critically damped body inertia. Analytic update remains continuous under
	# time acceleration and high render rates; pausing advances no state.
	var frequency = 6.2 if a.rotary else 4.35
	var target = Vector3(pitch, slip, roll)
	if first:
		a.attitude = target
	var offset = a.attitude - target
	var momentum = a.rate + offset * frequency
	var decay = exp(-frequency * dt)
	a.attitude = target + (offset + momentum * dt) * decay
	a.rate = (a.rate - momentum * (frequency * dt)) * decay
	a.body.rotation = a.attitude
	a.buoyancy = lerpf(a.buoyancy, heave, 1.0 - exp(-dt * 6.4))
	var displacement = Vector2(thermal * 0.62 + eddy * 0.24, wind * 0.32)
	a.drift = a.drift.lerp(displacement, 1.0 - exp(-dt * 3.1))
	a.body.position = Vector3(a.drift.x, height_error + a.buoyancy, a.drift.y)

	if a.rehearsal:
		a.rehearsal.adjust(a)
		a.lift=a.rehearsal.load_factor
		_spin(a,e.faction,dt,a.rehearsal.power,distance)
	if a.jet:
		a.jet.clock=clock
		a.jet.follow(a,velocity,dt,first,wind,eddy,humidity)
	if a.deck:
		a.deck.set_instance_shader_parameter(&"aviation_pose",Vector3(a.body.rotation.x,a.body.rotation.z,a.spool))
	for pilot in a.pilots: pilot.advance(a,clock)


func _board(a:Airframe,e:Dictionary,clock:float):
	var style=e.faction
	var slot=style if a.rotary else style+4
	if not _wardrobe.has(slot):
		_wardrobe[slot]=Aviator.wardrobe(style,not a.rotary)
	var count=2 if a.rotary or style==3 else 1
	for i in count:
		var pilot=Aviator.new()
		a.body.add_child(pilot)
		pilot.seat(e.id,style,i,_wardrobe[slot])
		a.pilots.append(pilot)
		pilot.advance(a,clock)
	a.set_meta(&"changed_geometry",true)


func _spin(a: Airframe, style: int, dt: float, drive: float, distance: float = 0.0):
	# Integrate the spool curve exactly; exposure must not control phase.
	var response = 1.0 - exp(-dt * 1.73)
	var arc = TAU * CADENCE[style] * (drive * dt + (a.spool - drive) * response / 1.73)
	a.spool = lerpf(a.spool, drive, response)
	var blades: Vector2i = LOBES[style]
	a.phase.x = fposmod(a.phase.x + arc / blades.x, TAU)
	a.phase.y = fposmod(a.phase.y + arc * 1.18 / blades.y, TAU)
	if a.rehearsal:
		var amount=a.rehearsal.phase*CADENCE[style]
		a.phase=a.rehearsal.initial+Vector2(amount/blades.x,amount*1.18/blades.y)
		a.phase=a.phase.posmod(TAU)
		a.spool=drive
	a.crown.basis = Basis.from_euler(a.tilt) * Basis(Vector3.RIGHT,Rotor.RAKE[style]) * Basis(Vector3.UP,a.phase.x)
	a.fin.rotation.x = a.phase.y
	# Short exposure for the tracking lens. Isolated slow frames shouldn't
	# turn the silhouettes into a continuous disc. Broaden at map scale.
	var opening = clampf(dt * 0.62, 0.0045, 0.022) + 0.006 * smoothstep(88.0, 255.0, distance)
	a.sweep = lerpf(a.sweep, opening, 1.0 - exp(-dt * 8.0))
	var span = TAU * CADENCE[style] * a.spool * a.sweep
	var wind=Vector2(cos(a.phase.x),sin(a.phase.x)).rotated(a.stream)
	a.main.sweep(span/blades.x,a.spool,a.lift,wind)
	a.tail.sweep(span*1.18/blades.y,a.spool,.0,Vector2.ZERO)
