extends RefCounted
# [FICTIONAL] Non-periodic movement retarget. This observes an actor's
# travel. No clip changes speed, a waypoint, strike time or support position.
const Takes = preload("res://assets/units/people/transitions.tres")
const TRACKS = 23

# If an order cuts off a performance, let it die out under the incoming
# pose. Never queue input or wait for the end of a captured animation.
class Passage:
	var key: StringName
	var data: PackedVector4Array
	var time = .0
	var length = .0
	var strength = .0
	var mirror = false
	var weight = .0
	var launch = false
	var corner = false
	var last_phase = .0
	var travel = .0
	var cut = .0

	func advance(actor, dt: float, retiring: bool):
		time += dt
		# The first approaching sole on both starts is the performer's
		# right. Match its arrival to the new step under variable speed.
		travel += fposmod(actor.cycle-last_phase, 1.)
		last_phase = actor.cycle
		if retiring:
			cut += dt
			weight = minf(weight, strength*(1.-smoothstep(.0,.16,cut)))
			return
		var t = minf(1., time/length)
		var ramp = smoothstep(.0,.19,t)*(1.-smoothstep(.64,1.,t))
		if launch:
			ramp *= .31+.69*smoothstep(.29,2.13,actor.speed)
		elif corner:
			ramp *= .58+.42*smoothstep(.38,1.5,actor.speed)
		# A low frame rate can span a complete fade. Use a bounded
		# envelope even if another movement interrupts mid-stride.
		weight = move_toward(weight, ramp*strength, dt*8.5)

	func mix(actor):
		if weight <= .0001: return
		var phase = time/length
		if launch:
			var heel = .467 if key==&"push" else .619
			var step = minf(travel,.75)
			var match_phase = heel*minf(1.,step*4.) + (1.-heel)*maxf(0.,(step-.25)*2.)
			phase += clampf((match_phase-phase)*.66,-.17,.17)*smoothstep(.0,.13,phase)
		var last = data.size()/TRACKS - 1
		var pos = clampf(phase,.0,1.)*last
		var k = mini(last-1, floori(pos))
		var t = pos-float(k)
		var frames: PackedVector4Array = actor.frames
		for i in TRACKS:
			var j = i
			if mirror and i>=7: j += 8 if i<15 else -8
			var at = k*TRACKS+j
			var v = data[at].lerp(data[at+TRACKS],t)
			var base = frames[i]
			var w = weight
			var sole = i==13 or i==21
			if mirror:
				if i==0 or sole: v.x = -v.x
				else: v *= Vector4(1.,-1.,-1.,1.)
			if sole or i==14 or i==22:
				# Only shape mid-swing. The field pose decides the heel
				# strike, planted contact, departure and slope, including
				# the extended contacts during slow walking.
				if not actor.stepping: continue
				var track = i if sole else i-1
				var free = smoothstep(.012,.099,frames[track].y)
				if free<=.0: continue
				w *= free
				if sole:
					v.x = clampf(v.x,base.x-.054,base.x+.054)
					v.y = clampf(v.y,base.y-.049,base.y+.082)
					v.z = clampf(v.z,base.z-.092,base.z+.092)
					v.w = base.w
				else: w *= .42
			if not sole and i!=0 and base.dot(v)<.0: v = -v
			frames[i] = base.lerp(v,w)

var shot: Passage
var tail: Passage
var peak = 0.
var speed_drop = 0.
var turn_age = 0.
var last_turn = 0.
var turning = false
var braking = false
var amount = 0.

func reset(speed: float):
	shot = null
	tail = null
	peak = speed
	speed_drop = 0.
	turn_age = 0.
	last_turn = 0.
	turning = false
	braking = false
	amount = .0

func _begin(actor, key: StringName, length: float, scale: float, mirror: bool, offset=.0):
	if shot and shot.weight>.025: tail = shot
	shot = Passage.new()
	shot.key = key
	shot.data = Takes.get_meta(key)
	shot.mirror = mirror
	shot.time = offset
	shot.length = length*(1.+.103*actor.burden+.051*sin(actor.offset_time))
	shot.strength = scale*(.94+.05*cos(actor.offset_time))
	shot.last_phase = actor.cycle
	shot.launch = key==&"drive" or key==&"push"
	shot.corner = key in [&"cut_l",&"cut_r",&"veer_l",&"veer_r"]

func update(actor, prior: float, walking: bool, dt: float):
	if actor.short_walk or actor.gear.variant<0:
		if shot or tail: reset(actor.speed)
		return
	var speed: float = actor.speed
	var rate: float = actor.turn_rate
	_window(actor, prior, walking, dt, speed, rate)
	if tail:
		tail.advance(actor,dt,true)
		if tail.weight<.0001: tail = null
	if shot:
		shot.advance(actor,dt,false)
		if shot.time>=shot.length and shot.weight<.0001: shot = null

func _window(actor, prior: float, walking: bool, dt: float, speed: float, rate: float):
	var choice = posmod(actor.carriage + floori(actor.offset_time), 3)
	# Ignore steering corrections within a lane. One sharp continuous
	# bend gets one take even when a waypoint spans many render frames.
	if absf(rate)<.48:
		turn_age = .0
		turning = false
	elif last_turn*rate<0.:
		turn_age = .0
		turning = false
	else:
		turn_age += dt*absf(rate)
	last_turn = rate
	var brake = maxf(.0,prior-speed)
	speed_drop = speed_drop*exp(-dt*5.5)+brake
	peak = maxf(speed,peak-dt*.42)
	if actor.stepping and not walking:
		braking = false
		speed_drop = .0
		peak = speed
		_begin(actor,&"drive" if choice==0 else &"push",.692 if choice==0 else .816,.91,actor.cycle>=.5)
	elif actor.stepping and not turning and turn_age>.20 and speed>.59 and absf(rate)>1.22:
		turning = true
		var run = maxf(speed,peak)>1.92
		var key = (&"cut_l" if rate>0. else &"cut_r") if run else (&"veer_l" if rate>0. else &"veer_r")
		_begin(actor,key,.624 if run else .83,.82,false,.031)
	elif not braking and walking and peak>.81 and (speed_drop>.39 or (not actor.stepping and prior>.09)) and (not turning or speed<.29):
		braking = true
		var left_support: bool = actor.left.bearing if actor.left.bearing!=actor.right.bearing else actor.cycle<.5
		var light = peak<1.88
		var abrupt = prior-speed>.31 or speed_drop>.66
		var key = &"settle" if light else (&"check" if abrupt or choice==0 else (&"sink" if choice==1 else &"brake"))
		var length = .688 if light else (.61 if key==&"check" else (.98 if key==&"brake" else .84))
		# 16_33 and 143_02 begin with the left leg loaded.
		var mirror: bool = left_support!=(light or key==&"check")
		_begin(actor,key,length,.85,mirror,.067)
	elif braking and speed>prior and speed_drop<.12:
		braking = false
		peak = speed

func pose(actor):
	amount = .0
	if tail:
		tail.mix(actor)
		amount = tail.weight
	if shot:
		shot.mix(actor)
		amount = lerpf(amount,1.,shot.weight)
