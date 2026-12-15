extends RefCounted
# [FICTIONAL] Short-lived contact islands for the loose rolls. Sample the
# live grade at the two rims. Step four times per field tick and use the
# same solver for a quiet edit, a held frame and the visible motion.
const HZ=120.
const STEP=1./HZ
const DURATION=1.89

class Drum:
	var node
	var pivot:Vector3
	var centre:Vector3
	var basis:Basis
	var radius:float
	var half:float
	var mass_inv:float
	var inertia_inv:float
	var speed=Vector3.ZERO
	var spin=Vector3.ZERO
	var dead=false
	var ground_y=.0

	func _init(pose:Transform3D,box:AABB,draw):
		node=draw
		pivot=box.get_center()
		centre=pose*pivot
		basis=pose.basis
		radius=(box.size.x+box.size.y)*.242
		half=box.size.z*.486
		mass_inv=1. if node else 0.
		inertia_inv=mass_inv/(.58*radius*radius)

	func push(arm:Vector3,impulse:Vector3):
		speed+=impulse*mass_inv
		spin+=arm.cross(impulse)*inertia_inv

	func drift():
		speed.y-=10.7*STEP
		speed*=.996
		spin*=.994
		centre+=speed*STEP
		if spin.length_squared()>.000001:
			basis=(Basis(spin.normalized(),spin.length()*STEP)*basis).orthonormalized()

	func show_roll(field):
		ground_y=field.height(Vector2(centre.x,centre.z))
		node.transform=Transform3D(basis,centre-basis*pivot)

var live:Array[Drum]=[]
var fixed:Array[Drum]=[]
var field
var origin:float
var step=0

func loose(entry,p:Vector2,r:float):
	if entry.has("drum"): entry.drum.dead=true
	var body=Drum.new(entry.node.transform,entry.node.mesh.get_aabb(),entry.node)
	var delta=Vector2(body.centre.x,body.centre.z)-p
	var direction=delta.normalized()
	var away=Vector3(direction.x,0.,direction.y)
	var salt=sin(body.centre.x*2.721+body.centre.y*17.92+body.centre.z*5.8)
	var gain=clampf(.758+r*.366-delta.length()*.147,.46,1.937)
	# Most of the initial motion is across the cylinder, with smaller
	# variations along the axis. The lower course constrains the upper.
	var side=body.basis.x
	var sign_x=signf(away.dot(side)+.081*salt)
	body.speed=gain*(away*1.46+side*sign_x*(1.41+.36*salt)+Vector3.UP*(1.876+.361*salt))
	body.spin=(Vector3.UP.cross(side)*sign_x*2.836+body.basis.y*.51*salt)*gain
	entry.drum=body
	entry.batch=self
	entry.at=origin
	entry.duration=DURATION
	live.append(body)

func standing(items):
	for item in items:
		if not item.key in ["bales","silage"]: continue
		var near=false
		for body in live:
			if item.spot.distance_squared_to(Vector2(body.centre.x,body.centre.z))<82.:
				near=true
				break
		if not near: continue
		for k in item.slices.size():
			if item.standing&(1<<k): fixed.append(Drum.new(item.node.transform,item.slices[k].bounds,null))

func _surface(a:Drum,side:float):
	var axis=a.basis.z
	var rim=axis*a.half*side
	var low=a.centre+rim
	var drift=axis.y*axis
	var under=(drift-Vector3.UP).normalized()*a.radius
	var sample=Vector2(low.x+under.x,low.z+under.z)
	var y=field.height(sample)
	if low.y+under.y>y+.086: return
	var x=Vector2(.148,0.)
	var z=Vector2(0.,.148)
	var normal=Vector3(field.height(sample-x)-field.height(sample+x),.296,
		field.height(sample-z)-field.height(sample+z)).normalized()
	var radial=(axis*normal.dot(axis)-normal).normalized()
	var arm=rim+radial*a.radius
	var floor_point=Vector3(sample.x,y,sample.y)
	var depth=(floor_point-a.centre-arm).dot(normal)
	if depth<=.0: return
	a.centre+=normal*depth*.819
	var vel=a.speed+a.spin.cross(arm)
	var closing=vel.dot(normal)
	if closing>=0.: return
	var bounce=.158 if closing<-.86 else 0.
	var normal_push=-(1.+bounce)*closing/(1.+a.inertia_inv*arm.cross(normal).length_squared())
	a.push(arm,normal*normal_push)
	var next=a.speed+a.spin.cross(arm)
	var tangent=next-normal*next.dot(normal)
	var grip=1./(1.+a.inertia_inv*arm.cross(tangent.normalized()).length_squared())
	a.push(arm,(-tangent*grip).limit_length(normal_push*.783))
	# Yield at the bottom of the bale dissipates rolling energy.
	a.spin*=.971
	a.speed*=.982

func _pair(a:Drum,b:Drum):
	var delta=a.centre-b.centre
	if delta.length_squared()>4.3: return
	# For a stack the axes remain almost parallel. Separate on either
	# the common axis or its circular section, whichever needs less travel.
	var axis=(a.basis.z+signf(a.basis.z.dot(b.basis.z))*b.basis.z).normalized()
	var shift=delta.dot(axis)
	var radial=delta-axis*shift
	var side=a.radius+b.radius-radial.length()
	var end=a.half+b.half-absf(shift)
	if minf(side,end)<=.0: return
	var normal=axis*signf(shift) if end<side else radial.normalized()
	if normal.length_squared()<.01: normal=a.basis.x
	var inv=a.mass_inv+b.mass_inv
	var correction=normal*(minf(end,side)/inv*.831)
	a.centre+=correction
	if b.node: b.centre-=correction
	var arm_a=-normal*a.radius
	var arm_b=normal*b.radius
	var relative=a.speed+a.spin.cross(arm_a)-b.speed-b.spin.cross(arm_b)
	var rate=relative.dot(normal)
	if rate>=0.: return
	var hit=-(1.13 if rate<-.31 else 1.)*rate/inv
	var drag=relative-normal*rate
	var impulse=normal*hit-((.14/inv)*drag).limit_length(.45*hit)
	a.push(arm_a,impulse)
	if b.node: b.push(arm_b,-impulse)

func advance(clock:float):
	var goal=ceili(DURATION*HZ) if clock>=origin+DURATION else maxi(0,floori((clock-origin)*HZ+.0001))
	if goal<=step: return
	while step<goal:
		step+=1
		for a in live:
			if not a.dead: a.drift()
		for pass_id in 2:
			for i in live.size():
				var a=live[i]
				if a.dead: continue
				_surface(a,1. if step%2 else -1.)
				_surface(a,-1. if step%2 else 1.)
				for b in fixed: _pair(a,b)
				for j in range(i+1,live.size()):
					var b=live[j]
					if not b.dead: _pair(a,b)
	for a in live:
		if not a.dead: a.show_roll(field)
