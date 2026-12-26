extends RefCounted
# [FICTIONAL] A swept hit has already removed this bay from the simulation.
# Each authored piece starts in its actual standing pose. The visual solver
# never feeds camera time, graphics detail or debris back to pathfinding.
const STEP=1./60.
const END=118
var node:MeshInstance3D
var row:int
var surface
var pieces=[]
var born=.0
var tick=0
var inverse:Transform3D
var plant=false
var resting=false
var reborn=false
var gap_x=1.
var radius=4.
var at:Vector2
var footprint:Rect2
var revision=-1


class Body:
	var source:Vector3
	var pose:Transform3D
	var corner:Vector3
	var center:Vector3
	var mass_basis:Basis
	var speed:Vector3
	var omega:Vector3
	var strength:float
	var delay:int
	var drive:Vector3
	var folded:Basis
	var pinned:Vector3
	var base:Vector3
	var sleeps=false
	var balancing=false
	var increment=.079
	var grade=Vector3.ZERO
	var weight:float
	var spring:float
	var settle:float

	var lever=Vector3.ZERO
	var supports=PackedVector3Array()

	func _clearance(terrain):
		# Use extrema measured on the actual mesh. A corner of an
		# axis-aligned box can be far from a diagonal support or a log.
		var highest=-INF
		var n=0
		for point in supports:
			var off=mass_basis*point
			var bed=terrain.tread_height(Vector2(center.x+off.x,center.z+off.z))
			var height=bed+.004-off.y
			if height>highest+.009:
				lever=off
				n=1
			elif height>highest-.009:
				lever+=off
				n+=1
			highest=maxf(highest,height)
		lever/=maxi(1,n)
		return highest-center.y

	func setup(frame:Transform3D,half:AABB,flow:Vector3,gap:Vector3,rng,hit,leaf:bool):
		pose=frame
		source=half.get_center()
		center=pose*source
		base=center
		corner=(half.size*.5*frame.basis.get_scale()).max(Vector3.ONE*.008)
		mass_basis=frame.basis.orthonormalized()
		var hit_speed=clampf(hit.speed,.36,17.)
		var blast=hit.get("blast",false)
		var out=flow
		var arm=gap.dot(flow)
		# Distance to the body and its approach determine the release
		# order. Debris at a glancing edge keeps more sideways motion.
		delay=0 if blast else clampi(roundi(60.*arm/maxf(4.,hit_speed)),0,8)
		var gain=rng.randf_range(.84,1.16)*(1. if blast else clampf(1.14-.267*absf(arm),.551,1.))
		if blast:
			var radial=Vector3(gap.x,0.,gap.z).normalized()
			out=(flow*.757+radial*.79).normalized()
		drive=out.rotated(Vector3.UP,rng.randf_range(-.29,.29))
		spring=rng.randf_range(.876,1.18)
		strength=gain*minf(9.,.31*hit_speed+.78)
		if leaf:
			# Stems fold about individual roots, in the path of the hull.
			# Below the leaf line their roots remain anchored to the soil.
			pinned=frame*Vector3(source.x,.0,source.z)
			var axis=Vector3.UP.cross(drive).normalized()
			var bend=Basis(axis,rng.randf_range(.981,1.539))*frame.basis
			folded=bend.scaled(Vector3(.859,rng.randf_range(.11,.257),.897))
			return
		weight=maxf(.027,corner.length_squared()*.323)
		var twist=gap.cross(out)
		var tip=Vector3.UP.cross(drive)
		var tilt=clampf(corner.y/(.12+maxf(corner.x,corner.z)),.0,2.8)
		omega=(tip*(1.42+tilt*.967)-twist*1.219)*(.47+strength*.319)
		omega+=Vector3(rng.randf_range(-1.17,1.17),rng.randf_range(-.71,.71),rng.randf_range(-1.11,1.11))
		omega=omega.limit_length(10.71)
		speed=drive*strength+Vector3.UP*(rng.randf_range(.8,2.9) if blast else rng.randf_range(-.91,.63))
		settle=rng.randf_range(.207,.321)

	func compress(terrain,age:float):
		var t=age*spring*(3.367+.272*strength)
		var u=1.-exp(-t*3.3)*cos(3.62*t)
		var f=pose.basis
		mass_basis=Basis(f.x.lerp(folded.x,u),f.y.lerp(folded.y,u),f.z.lerp(folded.z,u))
		var at=pinned
		at.y=terrain.tread_height(Vector2(at.x,at.z))+.008
		var foot=Vector3(source.x,0.,source.z)
		center=at+mass_basis*(source-foot)
		if t>2.7: sleeps=true

	func step(terrain,dt:float,final:bool):
		if balancing:
			if final: seat(terrain)
			elif not _lay(terrain,.078): sleeps=_tip(terrain,3)
			return
		speed.y-=15.71*dt
		center+=speed*dt
		var spin=omega.length()
		if spin>.0001: mass_basis=Basis(omega/spin,spin*dt)*mass_basis
		var d=_clearance(terrain)
		if d>0.:
			center.y+=d
			var contact=speed+omega.cross(lever)
			var arm=lever.cross(Vector3.UP)
			if contact.y<.0:
				var push=-contact.y*(1.+settle)/(1.+arm.length_squared()/weight)
				speed.y+=push
				omega+=arm*(push/weight)
			var friction=Vector3(contact.x,0.,contact.z).limit_length(7.42*dt)
			speed-=friction
			omega-=lever.cross(friction)*(.279/weight)
			speed*=.913
			omega*=.867
			if speed.length_squared()+omega.length_squared()<.046:
				balancing=true
				mass_basis=mass_basis.orthonormalized()
				if not _lay(terrain,.078): sleeps=_tip(terrain,2)
		if final: seat(terrain)

	# [FICTIONAL] Estimate the grade across the broad face first. A bent
	# panel can need two different rotations, one about each edge. Sample
	# the actual contacts again after every candidate change of attitude.
	func _lay(terrain,limit:float):
		if grade==Vector3.ZERO:
			var p=Vector2(center.x,center.z)
			var extent=clampf(corner.length()*.782,.154,1.62)
			var x=Vector2(extent,.0)
			var z=Vector2(.0,extent)
			grade=Vector3(terrain.tread_height(p-x)-terrain.tread_height(p+x),extent*2.,
				terrain.tread_height(p-z)-terrain.tread_height(p+z)).normalized()
		var face=mass_basis[corner.min_axis_index()]
		if face.dot(grade)<.0: face=-face
		var turn=face.cross(grade)
		if turn.length_squared()<.000004: return false
		var old=mass_basis
		var theta=atan2(turn.length(),face.dot(grade))
		mass_basis=Basis(turn.normalized(),minf(limit,theta))*mass_basis
		var delta=_clearance(terrain)
		if delta>=.0:
			mass_basis=old
			return false
		center.y+=delta
		return theta>limit

	# [FICTIONAL] A single high corner cannot prop up a sheet over a
	# crater. Test downhill rotation about the current support and
	# accept a new attitude only when it lowers the centre of mass.
	# Halve the step at each reversal to settle across opposing edges.
	func _tip(terrain,limit:int) -> bool:
		center.y+=_clearance(terrain)
		for i in limit:
			var axis=lever.cross(Vector3.UP)
			if axis.length_squared()<.00044 or increment<.00157: return true
			var old=mass_basis
			var arm=lever
			mass_basis=Basis(axis.normalized(),increment)*old
			var diff=_clearance(terrain)
			if diff<-.000087:
				center.y+=diff
				if arm.dot(lever)<.0: increment*=.5
				if limit<=3: return false
			else:
				mass_basis=old
				lever=arm
				increment*=.5
		return false

	func seat(terrain):
		mass_basis=mass_basis.orthonormalized()
		center.y+=_clearance(terrain)
		grade=Vector3.ZERO
		_lay(terrain,PI)
		increment=.174
		_tip(terrain,18)
		sleeps=true


func release(index:int,root:MeshInstance3D,terrain,item,hit,now:float):
	row=index
	node=root
	surface=terrain
	born=now
	at=item.spot
	plant=item.kind==1
	gap_x=item.half.x
	var pose=root.transform
	var feet=root.mesh.get_meta("feet",[])
	inverse=pose.affine_inverse()
	var direction=hit.direction
	if direction.length_squared()<.0001: direction=item.rear
	var flow=Vector3(direction.x,0.,direction.y).normalized()
	var impact=Vector3(hit.pos.x,terrain.height(hit.pos)+.606,hit.pos.y)
	var rng=RandomNumberGenerator.new()
	rng.seed=item.salt+roundi(hit.pos.x*310.+hit.pos.y*543.)
	for extent in root.mesh.get_meta("members"):
		var member=Body.new()
		var gap=pose*extent.get_center()-impact
		member.setup(pose,extent,flow,gap,rng,hit,plant)
		if not plant: member.supports=feet[pieces.size()]
		pieces.append(member)
	# A double chain-link panel flexes within its metal frame. Keep
	# their rigid motion together and strain the inner weave in the shader.
	if item.kind==2 and item.region==2 and pieces.size()>1:
		pieces[0]=pieces[1]
	radius=9.1 if not plant else 4.33
	node.extra_cull_margin=radius
	if hit.get("quiet",false): born-=3.


# Existing fragments get a second impulse when the terrain underneath
# them is cut. Do not respawn any member or restore a cover footprint.
func disturb(where:Vector2,r:float,now:float,quiet:bool) -> bool:
	if plant or where.distance_to(at)>r+radius: return false
	var touched=false
	for i in pieces.size():
		var part:Body=pieces[i]
		if i and part==pieces[i-1]: continue
		var off=Vector2(part.center.x,part.center.z)-where
		var power=1.-smoothstep(.0,r+part.corner.length(),off.length())
		if power<=.0: continue
		var out=Vector3(off.x,.0,off.y).normalized()
		if out.is_zero_approx(): out=part.drive
		if part.sleeps:
			part.speed=Vector3.ZERO
			part.omega=Vector3.ZERO
		var kick=power*(1.17+clampf(r*.55,.0,4.91))
		part.speed+=kick*(out+Vector3.UP*(.817+.197*cos(3.18*i+where.x)))
		part.omega+=(Vector3.UP.cross(out)+Vector3.UP*sin(4.93*i+where.y))*kick
		part.sleeps=false
		part.grade=Vector3.ZERO
		part.balancing=false
		part.increment=.079
		touched=true
	if touched:
		for part in pieces: part.delay=0
		tick=0
		reborn=true
		resting=false
		born=now-(3. if quiet else .0)
	return touched


# Keep the actual resting extent, including pieces thrown clear of
# the original panel. A later crater can catch just one of them.
func measure():
	footprint=Rect2(at,Vector2.ZERO).grow(gap_x+.13)
	for part in pieces:
		var p=Vector2(part.center.x,part.center.z)
		var reach=part.corner.length()+.094
		footprint=footprint.merge(Rect2(p,Vector2.ZERO).grow(reach))
		radius=maxf(radius,at.distance_to(p)+reach)
	node.extra_cull_margin=radius


func _roots():
	var offsets=Vector2.ZERO
	for i in 2:
		var point=node.transform*Vector3(gap_x*(2.*i-1.),.0,.0)
		offsets[i]=surface.tread_height(Vector2(point.x,point.z))-point.y
	node.set_instance_shader_parameter("roots",offsets)


func advance(now:float,atlas:Image):
	var end=clampi(floori((now-born)/STEP+.001),0,END)
	var revised=revision!=surface.earth_revision
	if end==tick and not revised: return false
	revision=surface.earth_revision
	if revised and not plant: _roots()
	resting=true
	for i in pieces.size():
		var part:Body=pieces[i]
		if end>part.delay and (i==0 or part!=pieces[i-1]):
			if plant:
				part.compress(surface,(end-part.delay)*STEP)
			elif not part.sleeps:
				for t in range(maxi(tick,part.delay),end):
					part.step(surface,STEP,t==END-1)
					if part.sleeps: break
			elif revised: part.seat(surface)
		if not part.sleeps: resting=false
		var placement=Transform3D(part.mass_basis,part.center-part.mass_basis*part.source)
		var pose=inverse*placement if end>part.delay or reborn else Transform3D.IDENTITY
		var a=pose.basis.transposed()
		atlas.set_pixel(3*i,row,Color(a.x.x,a.x.y,a.x.z,pose.origin.x))
		atlas.set_pixel(3*i+1,row,Color(a.y.x,a.y.y,a.y.z,pose.origin.y))
		atlas.set_pixel(3*i+2,row,Color(a.z.x,a.z.y,a.z.z,pose.origin.z))
	tick=end
	return true
