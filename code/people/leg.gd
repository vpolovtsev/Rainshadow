extends RefCounted
# [FICTIONAL] Presentation rig, movement and surface response use game values.

# The support point is the centre of the *level* sole. Neither the ankle
# marker nor a point halfway up a rolling shoe is stationary during push-off.
const SOLE = Vector3(0., -.0896, -.045)
const HEEL = Vector3(0., -.0896, .077)
const BALL = Vector3(0., -.0896, -.1574)
const TOE_ANGLE = atan2(.0376,.071)
const TOE_SINE = sin(TOE_ANGLE)
var hip: int
var knee: int
var boot: int
var toe: int
var side: float
var base: Vector3
var thigh: Vector3
var shin: Vector3
var upper: float
var lower: float
var bearing = false
var travelling = false
var desired: Vector2
var direction: float
var incline: float
var lift: float
var confidence: float
var forward: bool
var last_phase = 0.
var strikes = 0
var contact: Vector3
var contact_yaw=0.
var foot: Vector2
var arriving = false
var yaw: float
var pitch: float
var clearance: float
var release: Vector2
var twist: float
var recovery = 0.
var progress = 1.
var start: Vector2
var start_yaw: float
var start_pitch: float
var start_height: float
var target: Vector3
var swivel: Quaternion
var roll: Quaternion
var socket: Vector3
var landing: Vector3

func _init(rig: Skeleton3D, prefix: String):
	side = -1.0 if prefix == "L" else 1.0
	hip = rig.find_bone(prefix + "Hip")
	knee = rig.find_bone(prefix + "Knee")
	boot = rig.find_bone(prefix + "Boot")
	toe = rig.find_bone(prefix + "Toe")
	base = rig.get_bone_rest(hip).origin
	thigh = rig.get_bone_rest(knee).origin
	shin = rig.get_bone_rest(boot).origin
	upper = thigh.length()
	lower = shin.length()

func plan(actor, path: Vector4, orientation: Quaternion, rest: float):
	var angle = orientation.get_euler()
	var local = Vector2(path.x, path.z)
	var lead = 0.
	if actor.stepping:
		local.y *= actor.stride
		local.x += side * .026 * rest
	else:
		local.x += side * actor.spread * rest
		local.y += side * actor.stagger * rest
		lead = clampf(actor.turn_rate*.115, -.64,.64)
	desired = actor.location + (local * Vector2(actor.build.x,actor.build.z)).rotated(-actor.heading-lead)
	direction = actor.heading + lead + angle.y
	incline = angle.x * minf(1., actor.stride*1.18)
	lift = path.y * minf(1.,actor.stride*1.32)
	confidence = path.w
	forward = path.z < 0.

func reach() -> float:
	return maxf(foot.distance_squared_to(desired)/.0169, absf(angle_difference(yaw,direction))/.68)

func gather():
	progress = 0.
	start = foot
	start_yaw = yaw
	start_pitch = pitch
	start_height = clearance
	bearing = false

func load_share() -> float:
	return 1.-smoothstep(.0,.096,clearance)

func land():
	arriving = true

func advance(actor, dt: float, first: bool):
	# A coarse step can cross heel strike and already be behind the hip.
	# Only a new cycle may replant there: slowing to a walk also lengthens
	# support, but must not catch a recovering shoe a second time.
	var phase: float = actor.cycle if side < 0. else fposmod(actor.cycle + .5, 1.)
	var strike = not first and travelling and actor.stepping and phase < last_phase
	last_phase = phase
	var planted = confidence >= .5 and (first or bearing or forward or strike)
	if first:
		foot = desired
		yaw = direction
		bearing = planted
		clearance = 0. if bearing else lift
		pitch = incline
		recovery = 0.
		arriving = false
		progress = 1.
	elif actor.stepping:
		arriving = false
		if planted:
			if not bearing or strike:
				foot = desired
				yaw = direction
			# Retain the last correction to carry through toe release.
			release = foot - desired
			twist = angle_difference(direction,yaw)
			recovery = 1.
		else:
			if not travelling:
				release = foot - desired
				twist = angle_difference(direction,yaw)
				recovery = 1.
			recovery = maxf(0., recovery - dt*7.5)
			var carry = smoothstep(0.,1.,recovery)
			foot = desired + release*carry
			yaw = direction + twist*carry
		bearing = planted
		clearance = 0. if bearing else move_toward(clearance,lift,dt*2.15)
		pitch = move_toward(pitch,incline,dt*10.5)
	elif arriving:
		clearance = maxf(0.,clearance-dt*1.3)
		bearing = clearance == 0.
		arriving = not bearing
	else:
		if travelling and not bearing:
			gather()
		if bearing:
			pitch = move_toward(pitch,0.,dt*4.6)
		else:
			# Keep the loaded foot down and step the other one into its
			# new stance. A stop in mid-flight starts at the measured height.
			progress = minf(1., progress+dt*(5.7-actor.burden*.62))
			var t = smoothstep(0.,1.,progress)
			var arc = 4.*progress*(1.-progress)
			foot = start.lerp(desired,t)
			yaw = lerp_angle(start_yaw,direction,t)
			pitch = start_pitch*(1.-t) - arc*.16
			clearance = start_height*(1.-t) + arc*maxf(0.,.062-start_height)
			bearing = progress >= 1.
	travelling = actor.stepping
	return strike

func place(actor, terrain, pelvis: Quaternion, close: bool, dt: float, first: bool):
	var loaded = bearing
	var previous_foot = foot
	var previous_yaw = yaw
	var previous_phase = last_phase
	var catching=actor.startle and actor.startle.recovery_boot==self
	var strike=actor.startle.plant(self) if catching else advance(actor,dt,first)
	socket = pelvis * base
	var center: Vector3 = actor.global_position
	var y = center.y
	var slope = 0.
	if close:
		var half_length: float = .124 * actor.height_scale
		var span = Vector2(sin(yaw),cos(yaw))*half_length
		var fore: float = terrain.height(foot-span)
		var aft: float = terrain.height(foot+span)
		y = (fore + aft)*.5
		if fore != aft and clearance < .12:
			slope = clampf(atan2(fore-aft, 2.*half_length), -.38,.38)*(1.-smoothstep(.01,.12,clearance))
	landing = Vector3(foot.x,y,foot.y)
	target = actor.inverse_basis * (landing-center)
	target.y = clampf(target.y,-.18,.18) + clearance
	# A long loaded leg extends onto the ball before the heel can pull
	# the hip downward. The toe hinge compensates for its own height over
	# the ground, so flexion keeps the tip level with the ball.
	var rocker = minf(pitch,-.81*smoothstep(.17,.50,target.z))
	var grade = Quaternion(Vector3.UP, yaw-actor.heading) * Quaternion(Vector3.RIGHT, slope)
	swivel = grade * Quaternion(Vector3.RIGHT, rocker)
	var flex = 0.
	if rocker < 0. and clearance < .10:
		flex = (-rocker + TOE_ANGLE - asin(TOE_SINE*cos(rocker))) * (1.-smoothstep(.01,.10,clearance))
	roll = Quaternion(Vector3.RIGHT, flex)
	var pivot = HEEL if rocker > 0. else BALL
	target += grade*(pivot-SOLE) - swivel*pivot
	if (strike or (bearing and not loaded)) and not first and (catching or actor.stepping and actor.speed > .45):
		contact = landing
		contact_yaw=yaw
		if not bearing:
			# Throttled poses can span the entire stance. Locate the missed
			# strike in world space without planting the now airborne boot.
			var until_strike = 1. - previous_phase
			var weight=until_strike/maxf(.00001,until_strike+last_phase)
			var at = previous_foot.lerp(foot,weight)
			contact_yaw=lerp_angle(previous_yaw,yaw,weight)
			contact = Vector3(at.x, terrain.height(at), at.y)
		strikes += 1

func limit_height(root: Vector3) -> float:
	if not bearing and (not forward or clearance > .085): return INF
	var delta = target - root - socket
	var reach = upper + lower - 0.002
	return target.y - socket.y + sqrt(maxf(0.02, reach*reach - delta.x*delta.x - delta.z*delta.z))

func bend(rig: Skeleton3D, root: Vector3, pelvis: Quaternion, splay: float = .0):
	var span = target - socket - root
	var length = clampf(span.length(), 0.10, upper + lower - 0.0005)
	var axis = span.normalized()
	var along = (upper*upper - lower*lower + length*length) / (2.0*length)
	var pole = Vector3(side*.14,0.,-1.).lerp(swivel*Vector3.FORWARD,.32)
	# [FICTIONAL] A climbing knee opens slightly as the boot clears
	# the next rung. On the ground, retain the foot-led bend plane.
	pole.x += side*splay
	var plane = (pole - axis * pole.dot(axis)).normalized()
	var a = axis * along + plane * sqrt(maxf(0.0, upper*upper - along*along))
	var b = axis * length - a
	var q1 = Quaternion(thigh / upper, a.normalized())
	var q2 = Quaternion(shin / lower, b.normalized())
	rig.set_bone_pose_rotation(hip, pelvis.inverse() * q1)
	rig.set_bone_pose_rotation(knee, q1.inverse() * q2)
	rig.set_bone_pose_rotation(boot, q2.inverse() * swivel)
	rig.set_bone_pose_rotation(toe, roll)
