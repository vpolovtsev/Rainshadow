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
	if entry.has("shove"):
		var push=Vector3(entry.shove.x,.0,entry.shove.y)
		body.speed=push+body.speed*Vector3(.287,.241,.287)
		body.spin=Vector3.UP.cross(body.speed)*1.37+body.spin*.329
		entry.erase("shove")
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

# [FICTIONAL] Keep a short contact island awake while a visible vehicle
# rolls over it. Bodies sample the oriented hull, not a sphere around
# the turret. Reversing into a settled bale can wake it again.
const Crossing=preload("res://code/sim/crossing.gd")
var hulls=[]
var until=ceili(DURATION*HZ)
var shoves=0

static func vehicles(sim,vehicles_by_id=null)->Array:
	var out=[]
	if not sim: return out
	for e in sim.entities.values():
		if e.building or not e.visible or e.hp<=.0 or e.kind not in [2,3,9]: continue
		var frame=Crossing.frame(e)
		var right=Vector3(cos(e.yaw),.0,-sin(e.yaw))
		var back=Vector3(-right.z,.0,right.x)
		var force={center=Vector3(e.pos.x,.0,e.pos.y),vel=Vector3(e.vel.x,.0,e.vel.y),
			x=right,z=back,w=frame.x,h=frame.y-.119}
		if e.kind==2 and vehicles_by_id and vehicles_by_id.has(e.id):
			var mount=vehicles_by_id[e.id].get("mount")
			if mount:
				force.tip=mount.mouth()
				force.pin=mount.tube.to_global(mount.hinge)
		out.append(force)
	return out

func watch(clock:float,vehicles_near:Array):
	hulls.clear()
	var contact=false
	for hull in vehicles_near:
		var nearby=false
		for a in live:
			if a.dead: continue
			var q=a.centre-hull.center
			if absf(q.x)>9. or absf(q.z)>9.: continue
			nearby=true
			if _cradle(a,hull,.0,false) or _arm(a,hull,.0,false):
				contact=true
				break
		if nearby: hulls.append(hull)
	if step>=until and contact:
		origin=clock-STEP
		step=0
		until=ceili(DURATION*HZ)
	return step<until

func _reach(a:Drum,n:Vector3)->float:
	var along=absf(n.dot(a.basis.z))
	return a.radius*sqrt(maxf(.0,1.-along*along))+a.half*along

func _arm(a:Drum,hull,time_left:float,react:bool)->bool:
	if not hull.has("tip"): return false
	var sample=a.centre+hull.vel*time_left
	var displacement=sample-Geometry3D.get_closest_point_to_segment(sample,hull.pin,hull.tip)
	if displacement.length_squared()>1.95: return false
	var distance=displacement.length()
	var normal=displacement/maxf(.0001,distance)
	if distance<.0001: normal=hull.x
	var depth=_reach(a,normal)+.127-distance
	if depth<.0001: return false
	if not react: return depth>.026 and hull.vel.length_squared()>.04
	a.centre+=normal*(depth*.92+.001)
	var arm=-normal*a.radius
	var closing=normal.dot(a.speed-hull.vel+a.spin.cross(arm))
	if closing<-.05:
		a.push(arm,normal*(-1.068*closing))
		until=maxi(until,step+ceili(1.24*HZ))
	return true

func _cradle(a:Drum,hull,time_left:float,react:bool)->bool:
	var q=a.centre-hull.center+hull.vel*time_left
	var x=q.dot(hull.x)
	var z=q.dot(hull.z)
	if absf(x)>hull.w+1.31 or absf(z)>hull.h+1.31: return false
	var side=hull.w+_reach(a,hull.x)-absf(x)
	var end=hull.h+_reach(a,hull.z)-absf(z)
	var depth=minf(side,end)
	if depth<=.00001: return false
	if not react: return hull.vel.length_squared()>.04 or depth>.047
	var n:Vector3
	if side<end: n=hull.x*(1. if x>=.0 else -1.)
	else: n=hull.z*(1. if z>=.0 else -1.)
	a.centre+=n*(depth*.983+.001)
	var arm=-n*a.radius+Vector3.UP*(a.radius*.156)
	var relative=a.speed+a.spin.cross(arm)-hull.vel
	var closing=relative.dot(n)
	if closing<-.012:
		var normal=-closing*1.093/(1.+a.inertia_inv*arm.cross(n).length_squared())
		var tangent=relative-closing*n
		var kick=normal*n-(tangent*.25).limit_length(normal*.61)
		a.push(arm,kick)
		# Outer rolls deflect along the fender and separate from the stack.
		if end<=side:
			a.speed+=hull.x*clampf(x/hull.w,-1.,1.)*normal*.483
		shoves+=1
		if closing<-.27: until=maxi(until,step+ceili(1.69*HZ))
	return true

func advance(clock:float):
	# Close the last fractional step at exactly the authored duration,
	# including when a contact has extended the life of this group.
	var finish=origin+DURATION+(until-ceili(DURATION*HZ))*STEP
	var goal=until if clock>=finish else maxi(0,floori((clock-origin)*HZ+.0001))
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
				for hull in hulls:
					_arm(a,hull,(goal-step)*STEP,true)
					_cradle(a,hull,(goal-step)*STEP,true)
	for a in live:
		if not a.dead: a.show_roll(field)
