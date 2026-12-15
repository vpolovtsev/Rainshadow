extends Node3D
# [FICTIONAL] Presentation rig, movement and surface response use game values.

# The owning scene moves this root. The imported scene carries all secondary motion.
var _shell: Node3D
var _optic: MeshInstance3D
var _hanger: Vector3
var _rest: Vector3
var _rotors: Array[MeshInstance3D] = []
var _images: Array[MeshInstance3D] = []
var _wing: bool
var _compact: bool
var _sample: float
var _yaw: float
var _velocity: Vector2
var _turn = 0.0
var _tilt = Vector2.ZERO
var _spring = Vector2.ZERO
var _heave = 0.0
var _altitude: float
var _drift = Vector2.ZERO
var _spin = 0.0
var _phase_bias = 0.0
var _near = true
var _detail_range: float
var _rebase = true
var _sweep = 0.34
var _displayed_sweep = 0.34

func _notification(what:int):
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_rebase = true

func setup(e: Dictionary, form: Node3D, shell: ShaderMaterial, plane: PlaneMesh):
	_shell = form
	add_child(form)
	_wing = e.kind == 5
	_compact = e.kind == 6
	_sample = fposmod(e.id * 17.719 + e.faction * 193.57 + e.kind * 61.21, 3617.0)
	_spin = fposmod(e.id * 1.618 + e.faction * 2.4, TAU)
	_detail_range = 110.0 if _compact else 190.0
	form.get_node("Body").set_surface_override_material(0, shell)
	_optic = form.get_node_or_null("Optic")
	if _optic:
		_optic.set_surface_override_material(0, shell)
		_rest = _optic.position
		_hanger = Vector3.UP * _optic.get_aabb().end.y
	for i in range(1 if _wing else 4):
		var rotor: MeshInstance3D = form.get_node("Rotor%d" % i)
		_rotors.append(rotor)
		rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		var image = MeshInstance3D.new()
		image.mesh = plane
		image.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# All blades start at +X. A three-bladed propeller isn't symmetric about X=0.
		image.scale = Vector3.ONE * (rotor.get_aabb().end.x * 2.0)
		image.set_instance_shader_parameter(&"triplet", _compact)
		image.set_instance_shader_parameter(&"fade_end", _detail_range)
		image.set_instance_shader_parameter(&"sweep_sign", _spin_sign(i))
		if _wing:
			image.rotation.x = PI * 0.5
		rotor.add_child(image)
		_images.append(image)
	_rotate()

func _spin_sign(index: int) -> float:
	return 1.0 if index == 0 or index == 3 else -1.0

func _rotate():
	if _wing:
		_rotors[0].rotation.z = _spin
	else:
		for i in _rotors.size():
			var phase = _spin + (i - 1.5) * _phase_bias
			_rotors[i].rotation.y = _spin_sign(i) * phase + i * 1.113

func perform(e: Dictionary, dt: float, clock: float, distance: float, gusts: FastNoiseLite):
	# The catalogue supplies its initial velocity only after setup. Seed
	# from the placed sample, not a fictitious launch from rest.
	var first = _rebase
	if first:
		_rebase = false
		_yaw = e.yaw
		_velocity = e.vel
		_altitude = position.y
		_turn = 0.
		_heave = 0.
		_spring = Vector2.ZERO
		_drift = Vector2.ZERO
	var detailed = distance < _detail_range * (1.12 if _near else 1.0)
	if detailed != _near:
		_near = detailed
		for rotor in _rotors:
			rotor.visible = detailed
		# A paused camera can reveal a rotor whose last visible phase is stale.
		if _near and dt <= 0.0 and not first:
			_rotate()
	if dt <= 0.0 and not first:
		return
	var responsiveness = 12.0 if _compact else (5.3 if _wing else 7.4)
	var blend = 1.0 - exp(-responsiveness * dt)
	var delta = angle_difference(_yaw, e.yaw)
	var yaw_step = clampf(delta * blend, -dt * 6.0, dt * 6.0)
	_yaw += yaw_step
	var acceleration = Vector2.ZERO
	if not first:
		_turn = lerpf(_turn, yaw_step / dt, blend)
		var old_velocity = _velocity
		_velocity = old_velocity.lerp(e.vel, blend)
		acceleration = (_velocity - old_velocity) / dt
	_altitude = lerpf(_altitude, position.y, 1.0 - exp(-dt * (2.1 if _wing else 3.7)))
	var delta_height = _altitude - position.y
	var lag = delta_height / sqrt(1.0 + delta_height * delta_height * (1.7 if _compact else 0.27))
	var heading = Vector2(-sin(_yaw), -cos(_yaw))
	var right = Vector2(-heading.y, heading.x)
	var pace = clampf(_velocity.length() * 0.085, 0.0, 1.0)
	var wake = gusts.get_noise_2d(clock * 0.74, _sample)
	var crosswind = gusts.get_noise_2d(clock * 0.49, _sample + 13.7)
	var lift = gusts.get_noise_2d(clock * 0.39, _sample + 47.2)
	var ripple = gusts.get_noise_2d(clock * (2.37 if _compact else 1.55), _sample - 18.3)
	var pitch: float
	var bank: float
	if _wing:
		bank = atan(_turn * (0.58 + _velocity.length() * 0.063)) - 0.087 * lift
		pitch = 0.035 + 0.082 * absf(bank) + 0.03 * wake - 0.049 * lag
	else:
		# Brake through level before settling; the low flier snaps into a turn faster.
		pitch = clampf(-heading.dot(acceleration) * 0.014, -0.28, 0.32)
		pitch -= pace * (0.31 if _compact else 0.19) + 0.034 * lag
		bank = clampf(_turn * 0.13 - right.dot(acceleration) * 0.02, -0.61, 0.61)
	var buffeting = ripple * (0.051 if _compact else 0.022)
	var target = Vector2(pitch + wake * 0.063 + buffeting, clampf(bank + crosswind * 0.112 - buffeting, -1.06, 1.06))
	if first:
		_tilt = target
	# Analytic critically damped spring, stable when the player changes simulation speed.
	var offset = _tilt - target
	var step = (_spring + offset * responsiveness) * dt
	_tilt = target + (offset + step) * (1.0 - blend)
	_spring = (_spring - step * responsiveness) * (1.0 - blend)
	var slip = crosswind * (0.041 if _wing else 0.107) - wake * 0.039
	_shell.rotation = Vector3(_tilt.x, angle_difference(rotation.y, _yaw) + slip, _tilt.y)
	var amplitude = 0.13 if _compact else (0.62 if _wing else 0.26)
	_heave = lerpf(_heave, amplitude * (lift + ripple * 0.135 - absf(_tilt.y) * 0.3), blend)
	_drift = _drift.lerp(Vector2(crosswind * 0.54, wake * 0.33) * amplitude, blend)
	_shell.position = Vector3(_drift.x, lag + _heave, _drift.y)

	# Keep passage frequency below a half-cycle per frame at 30 Hz. Advance
	# the phase from elapsed time even while out of range. Exposure is not a
	# phase multiplier: half-speed playback shortens the arc, never skips it.
	var cadence = 3.43 if _compact else (5.05 if _wing else 4.72)
	var rate = TAU * (cadence + 0.69 * pace + 0.27 * wake + 0.48 * absf(_tilt.y))
	_spin = fposmod(_spin + dt * rate, TAU)
	if not _wing:
		# A quick change of heading must not push one of the four images
		# through alias reversal. At most 1.5 times this bias reaches a hub.
		var divergence = clampf(0.73 + _turn + crosswind, -0.92, 0.92)
		_phase_bias = fposmod(_phase_bias + dt * divergence, TAU * 2.0)
	if _near:
		_rotate()
		var arc = rate * clampf(dt * 0.78, 0.005, 0.023)
		_sweep = lerpf(_sweep, arc, 1.0 - exp(-dt * 8.0))
		if absf(_displayed_sweep - _sweep) > 0.009:
			_displayed_sweep = _sweep
			for image in _images:
				image.set_instance_shader_parameter(&"shutter_arc", _sweep)
		if _optic:
			var look = gusts.get_noise_2d(clock * 0.27, _sample + 62.8)
			var aim = Vector3(-_tilt.x - 0.14 - lift * 0.17, look * 0.38 - slip, -_tilt.y)
			if _compact:
				aim *= Vector3(0.69, 0.46, 0.63)
			_optic.rotation = aim if first else _optic.rotation.lerp(aim, 1.0 - exp(-dt * 10.0))
			# The bracket hangs from the shell; rotating around the moving
			# pupil would pull the top of the bracket sideways out of its seat.
			_optic.position = _rest + _hanger - _optic.basis * _hanger
