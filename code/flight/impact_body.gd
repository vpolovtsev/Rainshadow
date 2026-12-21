extends RefCounted
# [FICTIONAL] Small rigid pieces. Inertia and drag are visual parameters.
# Use one fixed integration step for the fuselage, torn panels and blades.
const Barriers=preload("res://code/flight/barriers.gd")
const DT=1./120.
const GRAVITY=12.27
var basis=Basis.IDENTITY
var centre=Vector3.ZERO
var point=Vector3.ZERO
var speed=Vector3.ZERO
var spin=Vector3.ZERO
var probe=PackedVector3Array()
var inv_moment=Vector3.ONE
var distance=1.
var damping=.12
var friction=.606
var restitution=.181
var floor_set=PackedFloat32Array()
var still=.0
var age=.0
var sleeping=false
var clearance=.0
var touch=Vector3.ZERO
var contact_speed=.0
var contacts=0
var on_ground=false
var scrape_length=.0
var tangent=Vector2.ZERO
var last_normal=Vector3.UP
var barriers
var on_roof=false
var wall_hits=0
var support_age=.0
var rest_center=Vector3.INF
var rest_orientation=Basis.IDENTITY


func fit(samples:PackedVector3Array,origin=Vector3.INF):
	var box=AABB(samples[0],Vector3.ZERO)
	for p in samples: box=box.expand(p)
	centre=origin if origin.is_finite() else box.get_center()
	var d=box.size*box.size
	inv_moment=Vector3(
		10./maxf(.51,d.y+d.z),10./maxf(.51,d.x+d.z),10./maxf(.51,d.x+d.y))
	distance=box.size.length()*.59+.42
	probe=samples
	return self


func place(xform:Transform3D,linear:Vector3,angular:Vector3):
	basis=xform.basis.orthonormalized()
	point=xform*centre
	speed=linear
	spin=angular
	return self


func frame()->Transform3D:
	return Transform3D(basis,point-basis*centre)


func floor_offset(field):
	var at=point-basis*centre
	var best=-INF
	var near=barriers.around(self) if barriers else []
	var mid=Vector2(point.x,point.z)
	on_roof=false
	if floor_set.size()!=probe.size(): floor_set.resize(probe.size())
	for k in probe.size():
		var v=at+basis*probe[k]
		var h=field.height(Vector2(v.x,v.z))-v.y
		var raised=false
		for roof in near:
			if roof.roof-v.y>h and Barriers.ledge(roof,v,mid):
				h=roof.roof-v.y
				raised=true
		floor_set[k]=h
		if h>best:
			best=h
			on_roof=raised
			touch=v
	return best+clearance


func refit(field):
	if on_roof and floor_offset(field)<-.32:
		sleeping=false
		on_ground=false
		still=.0
		age=.0
		support_age=.0
		return
	reseat(field)


func reseat(field):
	var offset=floor_offset(field)
	point.y+=offset
	touch.y+=offset
	last_normal=_normal(field)
	on_ground=true


func _normal(field):
	if on_roof: return Vector3.UP
	var at=Vector2(touch.x,touch.z)
	var dx=Vector2(.364,.0)
	var dz=Vector2(.0,.364)
	var q=Vector3(field.height(at-dx)-field.height(at+dx),.728,field.height(at-dz)-field.height(at+dz))
	q=q.normalized()
	if q.y<.57: q=q.lerp(Vector3.UP,.43).normalized()
	return q


func _inertia(moment:Vector3):
	return basis*(inv_moment*(moment*basis))


func velocity_at(world:Vector3):
	return speed+spin.cross(world-point)


func impulse(r:Vector3,direction:Vector3,magnitude:float):
	var axis=r.cross(direction)
	var amount=magnitude/(1.+axis.dot(_inertia(axis)))
	speed+=direction*amount
	spin+=_inertia(axis*amount)
	return amount


# Near rest there is a contact patch. Distribute the remaining load to
# the other low points instead of rocking back and forth on one corner.
func _support(best:float):
	for k in probe.size():
		if best-floor_set[k]>.014: continue
		var r=basis*(probe[k]-centre)
		var contact=speed+spin.cross(r)
		var closing=-contact.dot(last_normal)
		if closing<=.0: continue
		var amount=impulse(r,last_normal,closing)
		var drift=(speed+spin.cross(r)).slide(last_normal)
		var length=drift.length()
		if length<.0001: continue
		var axis=drift/length
		var lever=r.cross(axis)
		var cap=friction*amount*(1.+lever.dot(_inertia(lever)))
		impulse(r,-axis,minf(length,cap))


# [FICTIONAL] Project the low points on four axes in the horizontal
# plane. Gravity should keep turning the body while its weight falls
# outside this support region. A nose or one wing tip is no brake.
func _balance(best:float) -> float:
	var lo=Vector4(INF,INF,INF,INF)
	var hi=-lo
	for i in probe.size():
		if best-floor_set[i]>.047: continue
		var r=basis*(probe[i]-centre)
		var p=Vector4(r.x,r.z,.7071*(r.x+r.z),.7071*(r.x-r.z))
		lo=lo.min(p)
		hi=hi.max(p)
	var gap=lo.max(-hi)
	var over=maxf(maxf(gap.x,gap.y),maxf(gap.z,gap.w))
	return 1.-smoothstep(.067,.313,over)


func step(field):
	if sleeping: return
	age+=DT
	speed.y-=GRAVITY*DT
	speed*=exp(-DT*damping)
	spin*=exp(-DT*(.237+damping))
	point+=speed*DT
	var angle=spin.length()
	if angle>.0001: basis=(Basis(spin/angle,angle*DT)*basis).orthonormalized()
	var had_contact=on_ground
	on_ground=false
	contact_speed=.0
	var level=field.height(Vector2(point.x,point.z))
	if barriers:
		var near=barriers.around(self)
		Barriers.sides(self,near)
		if near.is_empty() and point.y-level>distance+5.: return
	elif point.y-level>distance+5.: return
	# The low point can move across the whole object between two steps.
	# Correct the new support before computing its normal impulse and slip.
	var gap=floor_offset(field)
	if gap<-.009:
		support_age=.0
		still=.0
		return
	on_ground=true
	if gap>.0:
		point.y+=gap
		touch.y+=gap
	var r=touch-point
	last_normal=_normal(field)
	var inward=maxf(.0,-velocity_at(touch).dot(last_normal))
	contact_speed=maxf(inward,contact_speed)
	if not had_contact and inward>.31: contacts+=1
	var bounce=restitution if inward>2.1 else .0
	var force=impulse(r,last_normal,(1.+bounce)*inward)
	var drag=velocity_at(touch).slide(last_normal)
	if drag.length_squared()>.000001:
		var along=drag.normalized()
		var torque=r.cross(along)
		var limit=force*friction*(1.+torque.dot(_inertia(torque)))
		impulse(r,-along,minf(drag.length(),limit))
	if inward<2.1:
		# A single pass leaves the last supporting corner carrying the
		# weight, especially on a light, broad sheet. Iterate the patch
		# at low speed so the opposing sides can share the impulse.
		var passes=3 if speed.length_squared()<.417 else 1
		for i in passes: _support(gap-clearance)
	tangent=Vector2(speed.x,speed.z)
	scrape_length+=tangent.length()*DT
	# Broad panels plough into the surface. Reduce residual rolling when
	# the cap and the trailing shoulder alternately pick up the load.
	var slow=1.-smoothstep(.26,3.7,speed.length())
	var supported=_balance(gap-clearance)
	spin*=exp(-DT*(.18+supported*(2.28+slow*5.75)))
	speed*=exp(-DT*(.237+supported*(.327+slow*2.73)))
	if supported>.452 and speed.length_squared()<.044 and spin.length_squared()<maxf(.004,.047/maxf(1.,distance*distance)):
		still+=DT
	else:
		still=.0
	# A corner can alternate its angular impulse every tick with no
	# measurable net travel. Test the whole span over a sustained contact.
	if support_age<=.0 or point.distance_squared_to(rest_center)>.000244 or \
			(basis.x.distance_squared_to(rest_orientation.x)+basis.y.distance_squared_to(rest_orientation.y))*distance*distance>.000683:
		rest_center=point
		rest_orientation=basis
		support_age=.0
	support_age+=DT
	if still>.187 or support_age>.542 or age>7.86:
		sleeping=true
		speed=Vector3.ZERO
		spin=Vector3.ZERO
		reseat(field)
