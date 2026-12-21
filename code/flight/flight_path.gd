extends RefCounted
# [FICTIONAL] An inertial release from the last displayed flight pose.
# Carry the caller's actual attitude and drift into the descent. Travel in
# plan and the moment of impact are owned by the fixed match clock.
var origin:Transform3D
var drift:Vector2
var drop
var torque:Vector3
var bias:Vector3
var anchor:float
var shift=Vector2.ZERO
var first=Vector3.INF
var normal=Vector3.UP
var pitch:float


func start(air,arc,rng):
	drop=arc
	origin=air.body.global_transform
	drift=Vector2(origin.origin.x,origin.origin.z)-drop.start
	var pull=clampf(drop.height*.145,.0,1.)
	var yaw=clampf(.241*air.turn,-.263,.263)
	var lean=-drop.bias*rng.randf_range(.764,2.172)
	pitch=rng.randf_range(-.593,.41) if drop.rotor else rng.randf_range(-1.221,-.591)
	torque=Vector3(pitch,drop.turn+yaw,lean)*pull
	bias=air.rate.limit_length(1.4)*pull


func attitude(u:float)->Basis:
	var swing=torque*(u*(.168+.832*u))+bias*(u*(1.-u)*.693)
	return origin.basis*Basis.from_euler(swing)


func align(body,ground,registered:bool):
	# [FICTIONAL] The match already owns the location of the ground
	# edit. Fit the arriving low point rather than dropping the centre
	# of a long jet on that mark. A viewer has no pre-existing target.
	var stop=drop.stop
	var best=INF
	var tilt=attitude(1.)
	for i in 4:
		body.place(Transform3D(tilt,Vector3(stop.x,.0,stop.y)),Vector3.ZERO,Vector3.ZERO)
		var level=body.floor_offset(ground)
		var residual=drop.stop-Vector2(body.touch.x,body.touch.z)
		if residual.length_squared()>=best: break
		best=residual.length_squared()
		anchor=level
		shift=stop-drop.stop
		# [FICTIONAL] Cache the unbroken surface and low pin. The match
		# cuts the crater in the same tick that plays this first contact.
		first=Vector3.INF
		if registered and not body.on_roof:
			first=body.touch+Vector3.UP*level
			normal=body._normal(ground)
		if not registered or best<.0036: break
		var border=Vector2.ONE*drop.half_size
		stop=(stop+residual).clamp(-border,border)


func sample(body,field,t:float):
	var u=clampf(t/drop.duration,.0,1.)
	var p=drop.point(t)+drift*(1.-u)+shift*smoothstep(.0,1.,u)
	var height=lerpf(origin.origin.y,anchor,u*u)
	var turn=attitude(u)
	var fall=(anchor-origin.origin.y)*2.*u/drop.duration
	var motion=drop.speed(t)+(6.*u*(1.-u)*shift-drift)/drop.duration
	var velocity=Vector3(motion.x,fall,motion.y)
	# Angular velocity in world space from consecutive rotations. Take
	# a one-sided derivative at the endpoints, including near vertical.
	var a=maxf(.0,u-.002)
	var b=minf(1.,u+.002)
	var delta=(attitude(b)*attitude(a).transposed()).get_rotation_quaternion().normalized()
	var omega=Vector3(delta.x,delta.y,delta.z)*(2./((b-a)*drop.duration))
	body.place(Transform3D(turn,Vector3(p.x,height,p.y)),velocity,omega)
	body.speed+=omega.cross(body.basis*body.centre)
	if u>.58 or height-field.height(p)<body.distance+1.:
		# A ridge or an early tail strike may pick up one corner before
		# the centre is low enough for the full weight to come down.
		var offset=body.floor_offset(field)
		if offset>.0: body.point.y+=offset
		if u>=1.:
			# The wheel that sinks into the new depression is still the
			# point that hit the original surface. Subsequent steps run
			# on the changed height field, including the crater lip.
			if first.is_finite() and not body.on_roof and offset<=.04 and offset> -2.72:
				body.touch=first
				body.last_normal=normal
				body.on_ground=true
			else: body.reseat(field)
