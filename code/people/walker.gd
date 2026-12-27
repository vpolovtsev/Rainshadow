extends Node3D
# [FICTIONAL] Presentation rig, movement and surface response use game values.

const Leg = preload("res://code/people/leg.gd")
const Takes = preload("res://assets/units/people/performance.tres")
const TRACKS = 23
const BODY = [&"Hips", &"Belt", &"Chest", &"Neck", &"Head", &"Load", &"LArm", &"LElbow", &"LHand", &"RArm", &"RElbow", &"RHand"]
const GAIT_STYLES = [&"open", &"high", &"jog", &"open", &"high"]
const CARRY_ROLL = [-.035, .041, -.019, .028, -.045]
const GLANCE = [.40, .75, .58, .66, .49]
var carriage: int
var gear = preload("res://code/people/load.gd").new()
var jog: PackedVector4Array
var walk: PackedVector4Array
var attention: PackedVector4Array = Takes.get_meta(&"attention")
var rig: Skeleton3D
var body: MeshInstance3D
var rucksack: MeshInstance3D
var load_size=-1
var transfer = preload("res://code/people/transitions.gd").new()
var swing=Vector4.ZERO
var swing_speed=Vector4.ZERO
# [FICTIONAL] Apply skin motion in the same head frame as the lid margins.
const EYE_LINE=Vector3(.00274,1.70849,-.13975)
var rest_head:Transform3D
# [FICTIONAL] A flexible boom responds to the wearer's steps. Positions
# are sampled in rig space to exclude the camera and world origin.
const PICKUP=Vector3(-.024,1.6388,-.184)
var last_pickup=Vector3.INF
var pickup_velocity=Vector3.ZERO
var flex=Vector2.ZERO
var flex_rate=Vector2.ZERO
var effort=.0
# [FICTIONAL] Left and right water heights in garment space and the two
# last soak times. Motion can leave a wake between successive plant events.
var water_marks=Vector4(0.,0.,-100.,-100.)
var wake_left=Vector2.INF
var wake_right=Vector2.INF
var bones = PackedInt32Array()
var left
var right
var offset: Vector2
var location: Vector2
var heading: float
var speed = 0.0
var short_walk=false
var height_scale: float
var build: Vector3
var burden: float
var spread: float
var stagger: float
var step_scale: float
var scan: float
var offset_time: float
var idle_rate: float
var lead_hand: bool
var elapsed = 0.0
var pose_slot = 0.0
var pose_period = 0.0
var waiting = true
var cycle = 0.0
var pivot = 0.0
var turning = 0.0
var turn_left = false
var gait = 0.0
var gait_mix = 0.0
var sway = 0.0
var startle
var toss_age=-1.
var posture
var turn_rate = 0.0
var look_ahead = 0.0
var push = 0.0
var impulse = 0.
var hip_height = 0.
var grade = 0.
var ground = 0.
var stepping = false
var stride = 1.0
var inverse_basis: Basis
var frames = PackedVector4Array()
var idle: PackedVector4Array = Takes.get_meta(&"idle")
var turn_l: PackedVector4Array = Takes.get_meta(&"left")
var turn_r: PackedVector4Array = Takes.get_meta(&"right")

func fit(model: Node3D, material: Material, slot: Vector2, load_index: int, shades: bool, heavy: bool, rng: RandomNumberGenerator):
	set_meta(&"member", true)
	add_child(model)
	rig = model.find_child("Skeleton3D", true, false)
	var pack: StringName = [&"Day", &"Haul", &"Expedition"][load_index] if load_index>=0 else &""
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.name == &"Walker" or mesh.name == pack or (shades and mesh.name == &"Shades"):
			mesh.material_override = material
			if mesh.name == &"Walker": body = mesh
			if mesh.name==pack:
				rucksack=mesh
				load_size=load_index
			if mesh.name == &"Shades": mesh.set_instance_shader_parameter(&"tint_glass",1.)
			mesh.extra_cull_margin = 0.7
		else:
			mesh.free()
	for bone in BODY:
		bones.append(rig.find_bone(bone))
	load_rest=rig.get_bone_rest(bones[5]).origin
	rest_head=rig.get_bone_global_rest(bones[4]).affine_inverse()
	left = Leg.new(rig, "L")
	right = Leg.new(rig, "R")
	frames.resize(TRACKS)
	jog = Takes.get_meta(GAIT_STYLES[carriage])
	walk = Takes.get_meta(&"passing" if carriage % 2 == 0 else &"walk")
	offset = slot
	build_variant(load_index,heavy,rng)
	# Static instance data. Eye lead, blinks and lip motion use field_time;
	# no per-frame material edits or extra animation player per person.
	body.set_instance_shader_parameter(&"cadence", Vector3(offset_time, idle_rate, 1. if lead_hand else -1.))

# [FICTIONAL] A discovered subset draws through the same variation
# stream. Skipping an already accounted-for member consumes no mesh.
func build_variant(load_index:int,heavy:bool,rng:RandomNumberGenerator):
	height_scale = rng.randf_range(0.938, 1.028)
	var width = height_scale * rng.randf_range(0.938, 1.078)
	build = Vector3(width, height_scale, height_scale)
	burden = (0.65 if heavy else 0.0) + maxi(0,load_index)*0.175
	spread = rng.randf_range(-0.027, 0.041) + 0.016*burden
	stagger = rng.randf_range(-0.032, 0.102)
	step_scale = rng.randf_range(0.952, 1.033) - burden*0.059
	scan = rng.randf_range(-0.34, 0.34) if load_index>=0 else 0.
	offset_time = rng.randf_range(0.0, 23.0)
	idle_rate = rng.randf_range(0.079, 0.117)
	lead_hand = rng.randf() < 0.61
	cycle = rng.randf()

func sync_performance(phase:float):
	offset_time=phase
	body.set_instance_shader_parameter(&"cadence",Vector3(offset_time,idle_rate,1. if lead_hand else -1.))

func wade(rain,clock:float):
	if waiting or not rain or rain.nearby.is_empty(): return
	var dirty=false
	for i in 2:
		var leg=left if i==0 else right
		var level:float=rain.depth_at(leg.foot)/height_scale-leg.clearance
		if level<.008: continue
		var hem=minf(.54,level+.025)
		var age=clock-water_marks[i+2]
		if hem>water_marks[i]+.002 or age>.16 or age<0.:
			# A step into shallower water does not erase the high mark.
			var drop=.024*maxf(0.,age)
			water_marks[i]=maxf(hem,water_marks[i]-drop) if age>=0. else hem
			water_marks[i+2]=clock
			dirty=true
		if leg.bearing or speed<.15: continue
		var last=wake_left if i==0 else wake_right
		if last.distance_squared_to(leg.foot)<.195*.195: continue
		if rain.touch(leg.foot,.28+.20*smoothstep(.01,.14,level)):
			if i==0: wake_left=leg.foot
			else: wake_right=leg.foot
	if dirty: body.set_instance_shader_parameter(&"water_marks",water_marks)

func approach(goal: Vector2, yaw: float, pace: float, dt: float):
	var delta = goal - location
	var gap = delta.length()
	var travelling = gap > .022 or (pace > .05 and gap > .0001)
	var look = atan2(-delta.x, -delta.y) if travelling else yaw + (scan if pace < .05 else 0.)
	var error = angle_difference(heading, look)
	# On an about-turn open the existing stance instead of crossing the
	# knees. Commit to that side even if the goal straddles the antipode.
	if absf(error) > 2.96:
		var shoulder = turn_rate
		if absf(shoulder) < .45:
			shoulder = (left.foot-right.foot).dot(Vector2(sin(heading),cos(heading)))
			if absf(shoulder) < .055:
				shoulder = 1. if lead_hand else -1.
		error = absf(error)*signf(shoulder)
	var limit = (5.64 - 1.03*burden) * (1. + .32*scan)
	turn_rate = move_toward(turn_rate, clampf(error*10.5, -limit, limit), 34.*dt)
	var change = turn_rate*dt
	if change*error >= 0. and absf(change) >= absf(error):
		change = error
		turn_rate = 0.
	heading = wrapf(heading + change, -PI, PI)
	look_ahead = lerpf(look_ahead, clampf(error*.48,-.65,.65), 1.-exp(-dt*8.))
	sway = lerpf(sway, clampf(turn_rate*.031, -.16, .16), 1.-exp(-dt*8.))
	var alignment = smoothstep(.10, .95, cos(look-heading))
	var demand = minf(.73*pace + gap*5.4, 3.94 - burden*.35) if travelling else 0.
	# A short station transfer has no run-up. Avoid a catch-up sprint
	# after turning in place as the next target starts moving.
	if short_walk: demand=minf(2.058,demand)
	var velocity = move_toward(speed, demand*alignment, (11.3 - burden*1.9)*dt)
	var step = minf(gap,velocity*dt*alignment)
	if step > 0.:
		location += delta*(step/gap)
	var previous = speed
	speed = step/dt
	impulse = clampf(impulse*exp(-dt*6.8) + (speed-previous)*.068, -.15,.13)
	push = lerpf(push, impulse, 1.-exp(-dt*15.))
	var target_turn = smoothstep(.67, 3., absf(turn_rate)) * (1.-smoothstep(.18, 1.8, speed))
	if turning < .04:
		pivot = 0.
		turn_left = turn_rate > 0.
	turning = move_toward(turning, target_turn, dt*5.)
	pivot = fposmod(pivot + absf(change)/(PI*.5), 1.)
	gait = move_toward(gait, smoothstep(.05,.89,speed), dt*4.5)
	gait_mix = .0 if short_walk else move_toward(gait_mix, smoothstep(1.36,2.36,speed), dt*4.1)
	var was_moving = stepping
	var moving = speed > (.095 if stepping else .155)
	if moving and not stepping:
		# Leave the weight on one real boot. The other is already free to
		# come through, even if this interrupts an in-place turn.
		var on_left = left.bearing and (not right.bearing or cycle < .5)
		cycle = (.245 if on_left else .745) + scan*.138 + .036*sin(offset_time)
	stepping = moving
	# Shorter downhill contacts let a heel meet the ground without straightening
	# the knee. Ease the stride length, especially on a sudden stop mid-flight.
	var length = .35 + .65*smoothstep(.0,1.12,speed) + .075*maxf(speed-2.8,0.)
	# Both low takes cover about 1.12 m between like heel strikes.
	# Shorten the period and the moving sole by the same proportion.
	if posture:
		length*=lerpf(1.,1.124/1.295,posture.curves.x*(1.-gait_mix))
	var shortening = clampf(absf(grade)*.77,0.,.18)
	stride = move_toward(stride,step_scale*length*(1.-shortening),dt*3.7)
	if stepping:
		var period = lerpf(1.295, 2.08, gait_mix)*stride*height_scale
		cycle = fposmod(cycle + step/period, 1.)
	transfer.update(self, previous, was_moving, dt)

# [FICTIONAL] A whole platoon should not hit the same pose deadline.
# Stagger the distant joint solves, keep any leftover time and pass the
# full elapsed time to the gait. Moving roots still update on each draw.
func pose_due(distance:float, dt:float, first:bool) -> bool:
	if first: elapsed=0.
	elapsed+=dt
	if distance<46.:
		pose_period=.0
		return true
	var step=1./30. if distance<95. else (1./15. if distance<183. else .12)
	if first or pose_period!=step:
		pose_period=step
		pose_slot=fposmod(offset_time*.9847,1.)*step
		if first: return true
	pose_slot+=dt
	if pose_slot+.0000001<step:
		return elapsed>=step*1.64
	pose_slot=fposmod(pose_slot+.0000001,step)
	return true


func advance(goal: Vector2, yaw: float, pace: float, terrain, dt: float, clock: float, distance: float):
	var first = waiting
	if first:
		location = goal
		heading = yaw + (scan if pace < .05 else 0.)
		turn_rate = 0.
		look_ahead = 0.
		push = 0.
		impulse = 0.
		stepping = pace > .155
		grade = 0.
		stride = step_scale*(.35 + .65*smoothstep(.0,1.12,pace))
		speed = pace
		transfer.reset(speed)
		turning = 0.0
		sway = 0.0
		gait = smoothstep(.04, .87, speed)
		gait_mix = .0 if short_walk else smoothstep(1.36, 2.36, speed)
		waiting = false
	elif dt > 0.0:
		approach(goal, yaw, pace, dt)
	else:
		return
	var floor_y: float = terrain.height(location)
	if not first and stepping:
		grade = lerpf(grade,(floor_y-ground)/(speed*dt),1.-exp(-dt*8.))
	ground = floor_y
	anchor()
	if not pose_due(distance,dt,first): return
	inverse_basis = global_basis.inverse()
	act(terrain, clock + offset_time, distance < 93.0, elapsed, first)
	elapsed = 0.0

func eye_line():
	return rig.global_transform*(rig.get_bone_global_pose(bones[4])*(rest_head*EYE_LINE))

func _headset(head:Transform3D,dt:float,first:bool):
	if dt<=0. and not first: return
	var at=head*PICKUP
	if first or dt>.111 or not last_pickup.is_finite():
		last_pickup=at
		pickup_velocity=Vector3.ZERO
		flex=Vector2.ZERO
		flex_rate=Vector2.ZERO
	else:
		var v=(at-last_pickup)/dt
		var change=head.basis.transposed()*(v-pickup_velocity)
		last_pickup=at
		pickup_velocity=v
		# The wire is stiffer sideways. Carry the velocity impulse
		# through one damped step and keep the tip away from the cheek.
		var impulse=Vector2(change.x*.131,change.y*.247).limit_length(.142)
		var motion=_flutter(flex,flex_rate-impulse,Vector2.ZERO,39.6,dt)
		flex=Vector2(motion.x,motion.y).limit_length(.0039)
		flex_rate=Vector2(motion.z,motion.w).limit_length(.211)
	body.set_instance_shader_parameter(&"boom_follow",flex)

func expression(dt:float,nearby:bool,first=false):
	var target=clampf(gait*(.317+.566*gait_mix+.116*burden)+gear.lean*.21,.0,1.)
	if dt>.0:
		effort=lerpf(effort,target,1.-exp(-dt*(.331 if effort<target else .096)))
	if not nearby:
		last_pickup=Vector3.INF
		return
	var local=rig.get_bone_global_pose(bones[4])*rest_head
	if rucksack: _headset(local,dt,first)
	var q=local.basis.orthonormalized().get_rotation_quaternion()
	body.set_instance_shader_parameter(&"head_frame",Vector4(q.x,q.y,q.z,q.w))
	body.set_instance_shader_parameter(&"effort",effort)

func anchor():
	global_transform = Transform3D(Basis(Vector3.UP, heading).scaled_local(build), Vector3(location.x, ground, location.y))

func sample(data: PackedVector4Array, phase: float, weight: float, foot_weight: float):
	if weight <= .0001 and foot_weight <= .0001:
		return
	var f = phase * float(data.size() / TRACKS - 1)
	var idx = floori(f) * TRACKS
	var fraction = f - floorf(f)
	for i in TRACKS:
		var blend = foot_weight if i == 13 or i == 14 or i >= 21 else weight
		var v = data[idx+i].lerp(data[idx+i+TRACKS], fraction)
		frames[i] = v if blend == 1.0 else frames[i].lerp(v, blend)

func q(i: int) -> Quaternion:
	var v = frames[i]
	return Quaternion(v.x, v.y, v.z, v.w).normalized()

func glance(clock: float) -> Quaternion:
	var f = fposmod(clock*idle_rate + carriage*.191, 1.0) * (attention.size()-1)
	var k = floori(f)
	var v = attention[k].lerp(attention[k+1], f-float(k))
	var focus = lerpf(.83, GLANCE[carriage]*.65, gait) * (1.-.76*turning)
	var gaze = Quaternion.IDENTITY.slerp(Quaternion(v.x, v.y, v.z, v.w).normalized(), focus)
	# Two deliberate changes of focus over the free-running look track. The
	# eye saccade in cloth.gdshader starts just before each turn of the head.
	var t = fposmod(clock*(.83+1.8*idle_rate), 12.8)
	var near = smoothstep(.53,1.01,t)-smoothstep(1.79,2.16,t)
	var far = smoothstep(6.14,6.75,t)-smoothstep(7.95,8.42,t)
	var side = 1. if lead_hand else -1.
	var weight = (1.-turning*.81)*(1.-.41*gait_mix)
	var yaw = side*weight*(near*.117-far*.159)
	var tilt = weight*(near*.031-far*.042)
	return Quaternion(Vector3.UP,yaw) * Quaternion(Vector3.RIGHT,tilt) * gaze

func arms(index: int, channel: int, hold: float, side: float, draw: float):
	for i in 3:
		var pose = q(channel+i)
		# A small independent elbow carry, not an oscillator driving the arm.
		# The entire stroke, including the wrist reversal, comes from the take.
		if i == 0:
			pose = Quaternion(Vector3.RIGHT, draw - push*.36) * pose
		elif i == 1:
			pose = Quaternion(Vector3.RIGHT, draw*.72 + side*scan*.14) * pose
		if hold > 0.0:
			pose = pose.slerp(q(channel+i+3), hold)
		rig.set_bone_pose_rotation(bones[index+i], pose)

# [FICTIONAL] A damped follow-through lags the captured hip and chest.
# The same absolute motion drives the hands and pack with different damping.
# Integrate the critically damped response in closed form, including a slow
# frame when a formation comes back into close view.
var travel=[Vector3.ZERO,Vector3.ZERO]
var momentum=[Vector3.ZERO,Vector3.ZERO]
var load_rest=Vector3.ZERO
var carry_lag=Vector3.ZERO
var pack_lag=Vector3.ZERO

func _lag(index:int,step:Vector3,rate:float,dt:float,reset:bool) -> Vector3:
	if reset or dt>.19:
		travel[index]=step
		momentum[index]=Vector3.ZERO
		return Vector3.ZERO
	var error:Vector3=travel[index]-step
	var slope:Vector3=momentum[index]+error*rate
	var decay=exp(-rate*dt)
	travel[index]=step+(error+slope*dt)*decay
	momentum[index]=(momentum[index]-slope*rate*dt)*decay
	return (travel[index]-step).limit_length(.087)

# [FICTIONAL] Two short webbing tails have independent underdamped
# responses. Integrate a constant forcing term over the actual interval.
static func _flutter(a:Vector2,v:Vector2,wanted:Vector2,rate:float,dt:float) -> Vector4:
	var decay=rate*.341
	var hz=sqrt(rate*rate-decay*decay)
	var phase=hz*dt
	var speed=exp(-decay*dt)
	var error=a-wanted
	var c=cos(phase)
	var s=sin(phase)/hz
	var target=wanted+speed*(error*c+(v+error*decay)*s)
	var end=speed*(v*c-(error*rate*rate+v*decay)*s)
	target=target.limit_length(.953)
	return Vector4(target.x,target.y,end.x,end.y)

func _tabs(dt:float,first:bool):
	if first or dt>.19:
		swing=Vector4.ZERO
		swing_speed=Vector4.ZERO
	elif dt<=.0: return
	else:
		# The load bone already follows the chest. Give the loose ends
		# the residual of that movement. Keep both upper seams pinned.
		var force=Vector2(pack_lag.x*10.3+pack_lag.z*1.9,absf(pack_lag.z*5.72)+pack_lag.y*4.2)
		# Foot plants kick the bag. Weight shifts and small posture changes
		# at rest move the cloth with the wearer and leave less free travel.
		force=force.limit_length(.684)*(.297+.703*smoothstep(.04,.88,gait))
		var left=_flutter(Vector2(swing.x,swing.y),Vector2(swing_speed.x,swing_speed.y),
			force*Vector2(1.16,.817),16.38-.67*load_size,dt)
		var right=_flutter(Vector2(swing.z,swing.w),Vector2(swing_speed.z,swing_speed.w),
			force*Vector2(.819,1.18),12.12+.37*load_size,dt)
		swing=Vector4(left.x,left.y,right.x,right.y)
		swing_speed=Vector4(left.z,left.w,right.z,right.w)
	rucksack.set_instance_shader_parameter(&"strap_swing",swing)

func pack_focus() -> Vector3:
	if not rucksack: return global_position+Vector3.UP*1.27
	var joint=rig.get_bone_global_pose(bones[5])
	return rig.global_transform*(joint*Vector3(.0,-.148+.012*load_size,.218+.027*load_size))

func _inertia(root:Vector3,load_pose:Quaternion,first:bool,dt:float):
	var step=root+Vector3(.25*sway+.048*look_ahead,.072*absf(push),-.48*push)
	carry_lag=_lag(0,step,28.6-4.7*burden+carriage*.57,dt,first)
	pack_lag=_lag(1,step,19.4-3.5*burden+carriage*.73,dt,first)
	var weight=.21+.115*burden
	var slip=pack_lag*Vector3(weight,.31+.05*burden,.17)
	var rock=Quaternion(Vector3.RIGHT,clampf(-pack_lag.z*.83-.27*pack_lag.y,-.091,.091))
	rock*=Quaternion(Vector3.BACK,clampf(pack_lag.x*1.31,-.097,.097))
	rig.set_bone_pose_position(bones[5],load_rest+slip)
	rig.set_bone_pose_rotation(bones[5],load_pose*rock)
	if rucksack: _tabs(dt,first)

func clear_startle():
	if not startle: return
	if startle.recovery_boot and not startle.recovery_boot.bearing: startle.recovery_boot.gather()
	startle.shoulders(self,true)
	startle=null
	body.set_instance_shader_parameter(&"startle_time",Vector3(-100.,.0,.0))

func act(terrain, clock: float, close: bool, dt: float, first: bool):
	if gait < 1. or not stepping:
		sample(idle, fposmod(clock*idle_rate, 1.), 1., 1.)
		sample(turn_l if turn_left else turn_r, pivot, turning, turning)
	if gait > 0. or stepping:
		var run = gait_mix*gait
		if gait_mix < 1.:
			sample(walk, cycle, gait*(1.-gait_mix)/(1.-run), 1. if stepping else 0.)
		if gait_mix > 0.:
			sample(jog, cycle, run, gait_mix if stepping else 0.)
	transfer.pose(self)
	if gear.variant==gear.PORTER: gear.job.body(self)
	if posture:
		posture.update(self,dt,first)
		posture.walk(self)
	# The recorded spine already reacts to changes in momentum. Keep
	# only part of the old additive correction during the hand-off.
	var extra = push*(1.-.78*transfer.amount)
	var rest = (1.-gait)*(1.-turning)
	var breath_phase = clock*(1.26 + idle_rate*4.4)
	var breath = (sin(breath_phase) - .21*sin(2.*breath_phase)) * rest
	var beat = fposmod(clock*idle_rate*.82 + carriage*.213, 1.)
	var adjust = smoothstep(.13,.19,beat)*(1.-smoothstep(.25,.32,beat))
	var settle = smoothstep(.46,.55,beat)*(1.-smoothstep(.81,.94,beat))
	var running = gait*gait_mix
	var strap = maxf(adjust*(1.-.28*running),settle*(.55+.45*burden)*(1.-.91*running))
	var near_arm = clampf(strap + burden*(.19-.09*running), 0., 1.)
	var far_arm = settle * burden * (1.-running) * .57
	var tug = (1. if lead_hand else -1.) * (near_arm - far_arm)
	# The rising shoulder leads a turn. Keep a small torso lean through the
	# middle of the run, even after initial acceleration has died away.
	var drive=running*(.055+.045*burden+.023*sin(offset_time))
	drive+=.14*gait*clampf(grade,-.24,.36)
	var pelvis = q(1)
	var spine = q(2) * Quaternion(Vector3.RIGHT, -burden*.084 - drive - extra*.58 + breath*.012 - gear.lean*.32)
	var cant: float = CARRY_ROLL[carriage] * (.64 + .72*burden) - tug*.048
	var twist = look_ahead*.30 + .064*running*sin(cycle*TAU-.67) + scan*rest*.22 + tug*.074
	var chest = q(3) * Quaternion(Vector3.UP, twist) * Quaternion(Vector3.BACK, sway*.70 + cant)
	chest *= Quaternion(Vector3.RIGHT, breath*.021 - extra*.42)
	var gaze = glance(clock)
	if gear.variant==gear.PORTER: gaze=gaze.slerp(Quaternion.IDENTITY,.89*gear.job.bend)
	if posture and posture.action>.0:
		gaze=gaze.slerp(Quaternion.IDENTITY,.74*posture.lift())
	var neck = q(4) * Quaternion(Vector3.UP, look_ahead*.38 + scan*rest*.25) * Quaternion.IDENTITY.slerp(gaze, .39)
	var head = q(5) * Quaternion(Vector3.UP, look_ahead*.32 - tug*.055) * Quaternion.IDENTITY.slerp(gaze, .61)
	head *= Quaternion(Vector3.RIGHT, burden*.059 + drive*.77 + extra*.74 - breath*.023 - gear.lean*.19)
	head *= Quaternion(Vector3.BACK, -sway*.51 - cant*.54)
	# [FICTIONAL] Transfer weight over the planted hip. The sternum
	# unwinds through release. Counter-rotate the neck to keep the sight
	# line steady and leave the recorded lower body on its actual step.
	if toss_age>=.0 and toss_age<.857:
		var wind=smoothstep(.045,.29,toss_age)*(1.-smoothstep(.31,.461,toss_age))
		var follow=smoothstep(.306,.512,toss_age)*(1.-smoothstep(.542,.847,toss_age))
		var sweep=.272*follow-.236*wind
		spine*=Quaternion.from_euler(Vector3(.061*wind-.108*follow,sweep*.382,-sweep*.143))
		chest*=Quaternion.from_euler(Vector3(.047*wind-.039*follow,sweep*.618,-wind*.083))
		neck*=Quaternion(Vector3.UP,-.582*sweep)
		head*=Quaternion(Vector3.RIGHT,.072*follow)
	if posture and (posture.down>.0 or posture.caution>.0):
		var angles=posture.body(self,pelvis,spine,chest,neck,head)
		pelvis=angles[0]
		spine=angles[1]
		chest=angles[2]
		neck=angles[3]
		head=angles[4]
	if startle:
		if not startle.sample(clock-offset_time,gait,running):
			clear_startle()
		else:
			var reaction=startle
			if reaction.recovery_boot and (stepping or turning>.119):
				if not reaction.recovery_boot.bearing: reaction.recovery_boot.gather()
				reaction.recovery_boot=null
			reaction.shoulders(self)
			pelvis*=reaction.pelvis
			# Share the recorded trunk and neck deltas across both
			# joints in each chain. The load rides the rib cage.
			var fold=Quaternion.IDENTITY.slerp(reaction.spine,.5)
			spine*=fold
			chest*=fold
			neck*=Quaternion.IDENTITY.slerp(reaction.glance,.45)
			head*=Quaternion.IDENTITY.slerp(reaction.glance,.55)
	if posture: posture.shoulders(self)
	var load_pose = q(6) * Quaternion(Vector3.UP, -sway*.93) * Quaternion(Vector3.BACK, -cant*.72)
	rig.set_bone_pose_rotation(bones[0], pelvis)
	rig.set_bone_pose_rotation(bones[1], spine)
	rig.set_bone_pose_rotation(bones[2], chest)
	rig.set_bone_pose_rotation(bones[3], neck)
	rig.set_bone_pose_rotation(bones[4], head)
	var draw = scan*.16 + .047*sin(clock*(.61 + idle_rate)) + .066*push
	arms(6,7,near_arm if lead_hand else far_arm, -1., draw)
	arms(9,15,far_arm if lead_hand else near_arm, 1., -draw*.81)
	left.plan(self, frames[13], q(14), rest)
	right.plan(self, frames[21], q(22), rest)
	if not stepping and not first and not left.bearing and not right.bearing and left.travelling:
		# An interrupted flight must land before the gathering step.
		if left.clearance < right.clearance: left.land()
		else: right.land()
	elif not stepping and not first and left.bearing and right.bearing and not (startle and startle.recovery_boot):
		# In-place turn or the last gathering step at a stop. Never drag both
		# supports along with the body or lift both to recover a stance.
		var l: float = left.reach()
		var r: float = right.reach()
		if maxf(l,r) > 1.:
			if l > r: left.gather()
			else: right.gather()
	left.place(self, terrain, pelvis, close, dt, first)
	right.place(self, terrain, pelvis, close, dt, first)
	var h = frames[0]
	var weight: float = right.load_share() - left.load_share()
	var root = Vector3(h.x + weight*.022, h.y - burden*.022 - absf(extra)*.29 + breath*.004 - gear.lean*.064-gear.crouch*.215, h.z - extra*.22)
	if posture and posture.down>.0: root+=posture.shift(self)
	if startle: root+=startle.shift
	# A fixed worktop is the same height for every build and every grade.
	if (gear.kit=="mallet" or gear.variant==gear.PORTER) and gear.station:
		rig.set_bone_pose_position(bones[0],root)
		root.y-=gear.job.dip(self)
	# Rise out of a shortened stance over several frames. The support leg
	# sets the ceiling, never a boot still crossing the air behind the hip.
	root.y = minf(root.y,minf(left.limit_height(root),right.limit_height(root)))
	if not first:
		root.y = minf(root.y,hip_height + 1.05*dt)
	hip_height = root.y
	rig.set_bone_pose_position(bones[0], root)
	_inertia(root,load_pose,first,dt)
	gear.move(self,clock,rest,breath,carry_lag,close)
	if toss_age>=.0: gear.toss(self,toss_age)
	expression(dt,close,first)
	var open_knee=posture.curves.x*.174+posture.settle_depth*.374 if posture else .0
	if gear.variant==gear.PORTER: open_knee=gear.job.bend*.235
	left.bend(rig, root, pelvis,open_knee)
	right.bend(rig, root, pelvis,open_knee)
