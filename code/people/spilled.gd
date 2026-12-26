extends RefCounted
# [FICTIONAL] A hand load takes the velocity of the old attachment.
# Free bags drop. Slung kit also has a moving tether and body contact.
const Impact=preload("res://code/flight/impact_body.gd")
const Retainer=preload("res://code/people/retainer.gd")
const DATA=preload("res://assets/units/people/groundfall.tres")
signal touch(at:Vector3,cue:String,rate:float)
var piece:MeshInstance3D
var body=Impact.new()
var tag:String
var delay=.12
var mount:Transform3D
var before:Transform3D
var size:Vector3
var loop
var free=false
var side=1.
var axis_offset=Vector3.ZERO
var long_axis=.0
var radius=.0
var contact_time=-1.
var since=.0
var reported=0
var limit=.04
var pressure=.0
var escape=Vector3.ZERO
var sliding=Vector3.ZERO
var roll=.0


func attach(person,support,salt:int):
	piece=person.gear.model
	tag=person.gear.kit
	mount=piece.transform
	var chest=support.frame[2]
	var initial=chest*mount
	before=initial
	size=initial.basis.get_scale()
	var points:PackedVector3Array=DATA.get_meta("kit_"+tag).duplicate()
	var bounds=AABB(points[0]*size,Vector3.ZERO)
	for i in points.size():
		points[i]*=size
		bounds=bounds.expand(points[i])
	side=1. if mount.origin.x>.0 else -1.
	delay=.086+posmod(salt*41,71)*.001
	if tag.begins_with("carry"):
		loop=Retainer.new()
		side=1.
		delay+=.015
	radius=.043 if loop else (.048 if tag=="folio" else .137)
	long_axis=maxf(.0,bounds.size.x*.5-radius)
	body.fit(points)
	if loop:
		axis_offset.y=([.010,.03,.0,.005][int(tag.right(1))])*size.y-body.centre.y
		long_axis=bounds.size.x*.5-.014
	body.clearance=.003
	body.friction=.668
	body.restitution=.208 if loop else (.074 if tag=="aid" else .146)
	body.damping=.264
	piece.extra_cull_margin=maxf(piece.extra_cull_margin,3.6)
	return self


func _release(chest:Transform3D,now:Transform3D,step:float,travel:Vector3,phase:float):
	var a=before.basis.orthonormalized()
	var b=now.basis.orthonormalized()
	var change=(b*a.transposed()).get_rotation_quaternion()
	if change.w<.0: change=-change
	var spin=Vector3.ZERO
	if change.get_angle()>.0002: spin=change.get_axis()*(change.get_angle()/step)
	var velocity=(now.origin+b*body.centre-before.origin-a*body.centre)/step
	var outward=chest.basis.orthonormalized().x*side
	velocity=velocity.limit_length(3.6)+outward*((.94 if loop else .58)+.202*phase)+travel*.15
	var tumble=chest.basis.orthonormalized()*Vector3(.42+phase*1.04,-.71*phase,1.44*side)
	now.basis=b
	body.place(now,velocity,spin.limit_length(4.6)+tumble)
	if loop: loop.fit(piece,now,chest,size)
	piece.top_level=true
	free=true


# Resolve the barrel, stock, receiver and corners in their own frame.
# The centre of the bounding box can be well below the long axis.
func _avoid(center:Vector3,extent:float):
	var local=body.basis.transposed()*(center-body.point)
	var r=axis_offset
	r.x=clampf(local.x,-long_axis,long_axis)
	var diff=r-local
	var gap=diff.length()
	var span=gap-radius
	if loop:
		if gap>extent+.262: return
		for p in body.probe:
			var separation=(p-body.centre)-local
			if separation.length_squared()>=maxf(.0,span)*maxf(.0,span): continue
			span=separation.length()
			diff=separation
			r=p-body.centre
	if span>=extent or diff.length_squared()<=.0000001: return
	var lever=body.basis*r
	var normal=body.basis*diff.normalized()
	if body.on_ground and normal.dot(body.last_normal)<-.037:
		# When pinned, slide out tangentially. A downward correction
		# would be undone by the surface on the very next step.
		var tangent=normal.slide(body.last_normal)
		if tangent.length_squared()<.001: tangent=body.basis.z.slide(body.last_normal)
		normal=tangent.normalized()
	var depth=extent-span
	if depth>pressure:
		pressure=depth
		escape=normal
	var shift=minf(depth*.54,limit)
	body.point+=normal*shift
	var inward=-body.velocity_at(body.point+lever).dot(normal)
	if inward>.0: body.impulse(lever,normal,minf(3.6,inward*.92))
	body.spin+=lever.cross(normal)*(7.2*shift)
	body.spin=body.spin.limit_length(10.6)


func _contacts(rig):
	var chest=rig.frame[2]
	var start=body.point
	pressure=.0
	limit=.038
	if body.on_ground:
		var push=maxf(body.speed.length(),body.spin.length()*.226)
		limit=lerpf(.0045,.038,smoothstep(.0,2.3,push))
	_avoid(chest*Vector3(.0,.10,-.071),.166)
	_avoid(chest*Vector3(.0,.222,-.036),.153)
	_avoid(rig.frame[1]*Vector3(.0,.023,-.052),.155)
	_avoid(rig.frame[0]*Vector3(.0,.031,-.028),.163)
	_avoid(rig.frame[4]*Vector3(.0,.084,-.014),.13)
	for j in [6,13]:
		var out=-1. if j==6 else 1.
		_avoid(rig.frame[j]*Vector3(.066*out,-.058,.0),.082)
		_avoid(rig.frame[j].origin.lerp(rig.frame[j+1].origin,.74),.074)
		_avoid(rig.frame[j+3]*Vector3(out*.026,-.163,-.012),.108)
		_avoid(rig.frame[j+3].origin.lerp(rig.frame[j+4].origin,.84),.094)
	var move=body.point-start
	if loop and body.on_ground and pressure>.026 and body.age>.28 and (loop.tension<.96 or body.age>1.1):
		# With the weight of the vest on it a long piece first skids
		# across its length. Keep the side during this short impulse,
		# even as the deepest contact passes from a pouch to a sleeve.
		if roll<=.0:
			var across=body.basis.x.cross(body.last_normal).normalized()
			var jacket=chest*Vector3(.0,.026,-.043)
			var sideway=body.point-jacket.lerp(rig.frame[0].origin,.248)
			if sideway.dot(across)<.0: across=-across
			sliding=across if absf(across.dot(sideway))>.027 else escape
			roll=.228
		limit=maxf(limit,minf(.033,(pressure-.015)*.41))
		move=move.lerp(sliding*limit,smoothstep(.026,.058,pressure))
	elif pressure>.037 and loop:
		# Do not let opposing jacket and belt corrections pin the barrel
		# through both. Give the deepest contact priority until it clears.
		limit=maxf(limit,minf(.029,(pressure-.029)*.372))
		move=move.lerp(escape*limit,smoothstep(.037,.085,pressure))
	roll-=Impact.DT
	body.point=start+move.limit_length(limit*1.13)
	if loop and body.on_ground and move.length_squared()>.000005:
		# A taut belt can feed a short length over the shoulder when the
		# other end is caught between the vest and the surface.
		loop.slack=minf(.167,loop.slack+minf(move.length(),.0068)*loop.tension)
	return move.length_squared()>.000009 or (loop and pressure>.039)


# [FICTIONAL] Place a silent, already separated load beside the fallen
# carrier. Fit it to the surface and the same shoulder loop as a live fall.
func discover(rig,phase:float):
	var chest=rig.frame[2]
	var field=rig.surface
	var carry=chest*mount
	if loop: loop.fit(piece,carry,chest,size)
	free=true
	piece.top_level=true
	var across=chest.basis.x
	across.y=.0
	if across.length_squared()<.023:
		across=rig.origin.basis.x
		across.y=.0
	if across.is_zero_approx(): across=Vector3.RIGHT
	across=across.normalized()*side
	var axis=Vector3.UP.cross(across).rotated(Vector3.UP,.514*phase+.12)
	body.point=chest.origin+across*(.394+.039*phase)
	body.basis=Basis(axis,Vector3.UP,axis.cross(Vector3.UP))*Basis(Vector3.RIGHT,.5*PI*side)
	body.reseat(field)
	var up=body.last_normal
	body.basis=Basis(Quaternion(Vector3.UP,up))*body.basis
	for i in 5:
		body.reseat(field)
		if loop: loop.pull(body,chest)
		if not _contacts(rig): break
	body.reseat(field)
	if loop:
		for i in 10:
			loop.advance(field,body,chest,chest*Vector3(.0,.091,-.058),1./45.)
	roll=.0
	body.speed=Vector3.ZERO
	body.spin=Vector3.ZERO
	body.sleeping=true
	reported=2
	since=.49


func wake():
	if not free: return
	body.sleeping=false
	body.age=.0
	body.still=.0
	body.support_age=.0
	roll=.0
	since=.0


func advance(dt:float,age:float,rig,travel:Vector3,phase:float):
	var chest=rig.frame[2]
	if not free:
		var current=chest*mount
		if age<delay:
			before=current
			return
		_release(chest,current,dt,travel,phase)
	var field=rig.surface
	if body.sleeping and age<2.14:
		var old=body.point
		if _contacts(rig): wake()
		else:
			body.point=old
			body.spin=Vector3.ZERO
			body.speed=Vector3.ZERO
	if not body.sleeping:
		for i in 2:
			if loop: loop.pull(body,chest)
			_contacts(rig)
			body.step(field)
			if body.on_ground and body.contact_speed>.52 and body.age-contact_time>.18 and reported<2:
				contact_time=body.age
				reported+=1
				var cue="buckle" if tag in ["folio","aid"] else "metal"
				touch.emit(body.touch,cue,minf(5.,body.contact_speed))
			if body.sleeping: break
		if body.age>3.34:
			# A corner can also come to rest against a pack or thigh.
			var pinned=pressure>.0004 and body.speed.length_squared()<.37
			if body.on_ground or pinned:
				body.sleeping=true
				body.speed=Vector3.ZERO
				body.spin=Vector3.ZERO
				if body.on_ground: body.reseat(field)
	if loop and (not body.sleeping or since<.38):
		loop.advance(field,body,chest,chest*Vector3(0.,.091,-.058),dt)
	if body.sleeping:
		since+=dt
		if loop and body.point.distance_to(loop.mount(chest))>(loop.reach+loop.slack)*.66+.183 and age<2.:
			wake()


func asleep():
	return free and body.sleeping and (not loop or since>=.38)


func show_kit():
	if not free: return
	var tr=body.frame()
	tr.basis=tr.basis.scaled_local(size)
	piece.global_transform=tr
	if loop: loop.render(piece,tr)


func restore():
	piece.top_level=false
	piece.transform=mount
	if loop:
		for key in loop.KEYS: piece.set_instance_shader_parameter(key,Vector4.ZERO)
