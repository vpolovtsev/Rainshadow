extends RefCounted
# [FICTIONAL] Presentation rig, movement and surface response use game values.

# Root position and heading belong to the match presenter. Only the suspended
# body, disc inclination and shutter phase live in this visual component.
const WINGS = [
	preload("res://assets/units/flight/falcon.glb"),
	preload("res://assets/units/flight/chengdu.glb"),
	preload("res://assets/units/flight/flanker.glb"),
	preload("res://assets/units/flight/phantom.glb")
]
const ROTARY = [
	preload("res://assets/units/flight/apache.glb"),
	preload("res://assets/units/flight/storm.glb"),
	preload("res://assets/units/flight/hind.glb"),
	preload("res://assets/units/flight/cobra.glb")
]
const SHUTTER = preload("res://code/flight/shutter.gdshader")
const LAMINATE = preload("res://code/flight/laminate.gdshader")
const ENAMEL = preload("res://code/flight/enamel.gdshader")
# Registration against the resculpted display shells, not operating data.
const DISC_SIZE = [Vector2(7.56,1.44), Vector2(6.58,1.2), Vector2(8.36,1.83), Vector2(6.59,1.23)]
const LOBES = [Vector2i(4,4), Vector2i(5,4), Vector2i(5,3), Vector2i(2,2)]
# Perceptual cadence, in painted strokes per second. Keep successive
# silhouettes progressing forward even when the viewer samples at 30 Hz.
const CADENCE = [10.73,10.86,11.42,10.29]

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
	var main: MeshInstance3D
	var tail: MeshInstance3D
	var spool: float
	var phase: Vector2
	var sweep = 0.011
	var buoyancy = 0.0
	var drift = Vector2.ZERO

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

var _weather = FastNoiseLite.new()
var _fans = {}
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
	var scene: PackedScene = ROTARY[style] if a.rotary else WINGS[style]
	a.body.add_child(scene.instantiate())
	_glaze(a.body, a.rotary and style == 1)
	if a.rotary:
		a.crown = a.body.find_child("CrownHub", true, false)
		a.fin = a.body.find_child("FinHub", true, false)
		a.main = _rotor(a.crown, DISC_SIZE[style].x, LOBES[style].x)
		a.tail = _rotor(a.fin, DISC_SIZE[style].y, LOBES[style].y)
		a.tail.rotation.z = PI * 0.5
		a.spool = 0.87 + fmod(a.stream * 0.117, 0.08)
		a.phase = Vector2(fmod(a.stream, TAU), fmod(a.stream * 1.91, TAU))
		_spin(a, style, 0.0, a.spool)
	return a

func _glaze(body: Node3D, polarized: bool):
	# One shared coating per imported material, no per-frame camera uniforms.
	# The GLB itself also carries ordinary alpha glass for offline preview.
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var source = part.mesh.surface_get_material(i) as StandardMaterial3D
			var glass = source.resource_name.ends_with("_glass")
			if not glass and not source.resource_name.ends_with("_skin"):
				continue
			if not _coatings.has(source):
				var film = ShaderMaterial.new()
				film.shader = LAMINATE if glass else ENAMEL
				preload("res://code/aftermath.gd").bind_wear(film)
				film.set_shader_parameter(&"film", source.albedo_texture)
				film.set_shader_parameter(&"response", source.roughness_texture)
				if glass:
					film.set_shader_parameter(&"dichroic", 0.43 if polarized else 0.105)
				else:
					film.set_shader_parameter(&"relief", source.normal_texture)
				_coatings[source] = film
			part.set_surface_override_material(i, _coatings[source])

func pose(node: Node3D, e: Dictionary, _terrain, dt: float, clock: float, distance: float):
	var a: Airframe = node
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
		_spin(a, e.faction, dt, 0.94 + 0.085 * load_factor + 0.026 * wind, distance)
		heave = wind * 0.43 + eddy * 0.125 - load_factor * 0.25 - (1.0 - a.spool) * 0.92
	else:
		# Round out of a bank progressively. A sustained catalogue turn can
		# still vary in steepness as the airstream rises under one wing.
		roll = atan(speed * a.turn * (0.079 + thermal * 0.023)) + 0.093 * eddy
		roll = clampf(roll, -1.19, 1.19)
		pitch = 0.029 + 0.053 * roll * roll - 0.017 * height_error + 0.034 * wind + 0.009 * gust
		slip = clampf(-a.turn * 0.056, -0.074, 0.074) + thermal * 0.026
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

func _spin(a: Airframe, style: int, dt: float, drive: float, distance: float = 0.0):
	# Integrate the spool curve exactly; exposure must not control phase.
	var response = 1.0 - exp(-dt * 1.73)
	var arc = TAU * CADENCE[style] * (drive * dt + (a.spool - drive) * response / 1.73)
	a.spool = lerpf(a.spool, drive, response)
	var blades: Vector2i = LOBES[style]
	a.phase.x = fposmod(a.phase.x + arc / blades.x, TAU)
	a.phase.y = fposmod(a.phase.y + arc * 1.18 / blades.y, TAU)
	a.crown.basis = Basis.from_euler(a.tilt) * Basis(Vector3.UP, a.phase.x)
	a.fin.rotation.x = a.phase.y
	# Short exposure for the tracking lens. Isolated slow frames shouldn't
	# turn the silhouettes into a continuous disc. Broaden at map scale.
	var opening = clampf(dt * 0.62, 0.0045, 0.022) + 0.006 * smoothstep(88.0, 255.0, distance)
	a.sweep = lerpf(a.sweep, opening, 1.0 - exp(-dt * 8.0))
	var span = TAU * CADENCE[style] * a.spool * a.sweep
	var width = 0.097 if style == 3 else 0.074
	a.main.set_instance_shader_parameter(&"exposure", Vector3(width, span / blades.x, 0.0))
	a.tail.set_instance_shader_parameter(&"exposure", Vector3(0.14, span * 1.18 / blades.y, 1.0))

func _rotor(parent: Node3D, radius: float, count: int) -> MeshInstance3D:
	if not _fans.has(count):
		_fans[count] = _make_fan(count)
	var rotor = MeshInstance3D.new()
	rotor.mesh = _fans[count]
	rotor.scale = Vector3.ONE * radius
	rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(rotor)
	return rotor

func _make_fan(count: int) -> ArrayMesh:
	# Two crossed strips per stroke. The shallow edge survives a grazing
	# camera where a planar annulus projects to virtually no pixels.
	const STATIONS = [0.039, 0.108, 0.15, 0.41, 0.70, 0.86, 0.935, 0.981, 1.0]
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat = ShaderMaterial.new()
	mat.shader = SHUTTER
	surface.set_material(mat)
	var index = 0
	for blade in count:
		var angle = blade * TAU / count
		var radial = Vector3(cos(angle), 0, sin(angle))
		var across = Vector3(-radial.z, 0, radial.x)
		for edge in 2:
			# Curve the shutter arc rather than stretching the tips into
			# rectangles. The narrow vertical return needs only two columns.
			var columns = 2 if edge else 5
			for r in STATIONS:
				var rise = 0.049 * (r - 0.039) - 0.016 * r * r
				var centre = radial * r + Vector3.UP * rise
				var half_span = Vector3.UP * 0.01 if edge else across * 0.04
				for j in columns:
					var side = 2.0 * j / (columns - 1) - 1.0
					surface.set_uv(Vector2(r, side))
					surface.set_uv2(Vector2(edge, float(blade) / count))
					surface.set_normal(across if edge else Vector3.UP)
					surface.add_vertex(centre + half_span * side)
					if r != STATIONS[0] and j > 0:
						surface.add_index(index - columns - 1)
						surface.add_index(index - columns)
						surface.add_index(index - 1)
						surface.add_index(index - 1)
						surface.add_index(index - columns)
						surface.add_index(index)
					index += 1
	var mesh = surface.commit()
	# Position expansion happens in the vertex shader, including the edge.
	mesh.custom_aabb = AABB(Vector3(-1.2, -0.05, -1.2), Vector3(2.4, 0.15, 2.4))
	return mesh
