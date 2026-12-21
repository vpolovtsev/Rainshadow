extends RefCounted
# [FICTIONAL] Clothed support points. Retargeted captures have one flat
# floor. The displayed field can have a different slope at each limb.
const DATA=preload("res://assets/units/people/groundfall.tres")
const WIDTH=20
const ROOT=0
const BELT=1
const CHEST=2
const HEAD=4
const PACK=5
const ARM=[6,13]
const HIP=[9,16]
const BOOT=[11,18]
const ENDS=[6,9,13,16]
const OTHER=[0,1,2,3,4,5,13,14,15,16,17,18,19,6,7,8,9,10,11,12]
var rig:Skeleton3D
var index=PackedInt32Array()
var parents=PackedInt32Array()
var probes=[]
var origin:Transform3D
var frame:Array[Transform3D]=[]
var pose:Array[Transform3D]=[]
var lowest=PackedVector3Array()
var clearances=PackedFloat32Array()
var ground=Vector3.UP
var floor_y=.0
var pitch=Quaternion.IDENTITY
var surface
var rise=.0
var planted=0
var lift_speed=.0
var follow=PackedVector3Array()
var drape=.0
var rough=.0
var tangent=PackedFloat32Array()
var sampled=false
var depth=.0


func bind(person,field):
	surface=field
	rig=person.rig
	origin=rig.global_transform
	var parts:PackedStringArray=DATA.get_meta(&"skeleton")
	var pack=DATA.get_meta(&"packs")[maxi(0,person.load_size)]
	for name in parts:
		var bone=rig.find_bone(name)
		var parent=rig.get_bone_parent(bone)
		parents.append(index.find(parent))
		index.append(bone)
		probes.append(DATA.get_meta("probe_"+(pack if name=="Load" else name)))
		var xform=Transform3D(Basis(rig.get_bone_pose_rotation(bone)).scaled_local(
			rig.get_bone_pose_scale(bone)),rig.get_bone_pose_position(bone))
		pose.append(xform)
		frame.append(origin)
	lowest.resize(WIDTH)
	clearances.resize(WIDTH)
	follow.resize(WIDTH)
	tangent.resize(WIDTH)
	_forward()
	return self


# Estimate an orientation from the footprint, not the normal of a
# single triangle. The individual joints still sample the actual grade.
func grade(at:Vector3,dt:float,force:bool):
	var xy=Vector2(at.x,at.z)
	var u=Vector2(.55,.0)
	var v=Vector2(.0,.55)
	var y=surface.height(xy)
	var left=surface.height(xy-u)
	var right=surface.height(xy+u)
	var near=surface.height(xy-v)
	var far=surface.height(xy+v)
	var normal=Vector3(left-right,1.10,near-far).normalized()
	var curve=maxf(absf(left+right-2.*y),absf(near+far-2.*y))
	curve=maxf(curve,absf(surface.height(xy+u+v)-right-far+y))
	rough=clampf(curve*2.3,.0,.47)
	if normal.y<.765: normal=normal.lerp(Vector3.UP,.43).normalized()
	var k=1. if force or not sampled else 1.-exp(-dt*18.)
	ground=ground.lerp(normal,k).normalized()
	rough+=.46*normal.distance_to(ground)
	floor_y=lerpf(floor_y,y,k)
	var up=origin.basis.transposed()*ground
	pitch=Quaternion(Vector3.UP,up.normalized())
	sampled=true


func _forward():
	for j in WIDTH:
		var parent=parents[j]
		frame[j]=(frame[parent] if parent>=0 else origin)*pose[j]


func _probe(j:int):
	var tr=frame[j]
	var a=tr.basis.transposed()*ground
	var pts:PackedVector3Array=probes[j]
	var best=INF
	var offset=Vector3.ZERO
	for p in pts:
		var dot=a.dot(p)
		if dot<best:
			best=dot
			offset=p
	# The lowest point against the mean normal can miss a lip beneath
	# the other end of a boot. Check possible competitors in relief.
	tangent[j]=ground.dot(tr.origin-frame[0].origin)+best
	var point=tr*offset
	var gap=point.y-surface.height(Vector2(point.x,point.z))
	if rough>.009:
		for p in pts:
			if a.dot(p)>best+rough or p==offset: continue
			var candidate=tr*p
			var height=candidate.y-surface.height(Vector2(candidate.x,candidate.z))
			if height<gap:
				gap=height
				point=candidate
	lowest[j]=point
	clearances[j]=gap
	return gap


func _set_anchor(amount:float):
	var shift=Vector3.UP*amount
	pose[0].origin+=origin.basis.inverse()*shift
	for j in WIDTH:
		frame[j].origin+=shift
		lowest[j]+=shift
		clearances[j]+=amount


# Rotate each limb as a chain about the original sleeve/hip socket.
# These corrections only answer terrain relief. The earlier tracking
# and the motion of a boot which has yet to land remain in the take.
func _adapt(j:int,base:float,plane:float,blend:float,dt:float,force:bool):
	var end=3 if j in ARM else 4
	var at=frame[j].origin
	var target=INF
	for n in range(j+1,j+end):
		target=minf(target,tangent[n])
	# Preserve any clearance authored into this part of the captured
	# stride. Only the difference in terrain relative to the body pulls
	# a settled arm or leg down.
	var level=base+maxf(.0,target-plane)
	var contact=j+1
	for n in range(j+2,j+end):
		if clearances[n]<clearances[contact]: contact=n
	var torque=(lowest[contact]-at).cross(ground)
	var extent=torque.length()
	var delta=(level-clearances[contact])*ground.y
	var angle=clampf(delta/maxf(.104,extent),-.44,.65)
	var strength=blend*smoothstep(.024,.146,extent)
	var goal=torque.normalized()*angle*strength
	var response=1. if force else 1.-exp(-dt*(45. if delta>.0 else 23.))
	follow[j]=follow[j].lerp(goal,response*(1.-drape*.999))
	var arc=follow[j].length()
	if arc>=.0003:
		var parent=frame[parents[j]].basis.orthonormalized()
		var axis=parent.transposed()*(follow[j]/arc)
		pose[j].basis=Basis(axis.normalized(),arc)*pose[j].basis
		for n in range(j,j+end):
			frame[n]=frame[parents[n]]*pose[n]
			_probe(n)


func _share(j:int,base:float):
	var at=frame[j].origin
	var end=3 if j in ARM else 4
	# A boot which starts on a rim can end up resting on the toe
	# instead of the heel. Use the new contact to feed the next pass.
	var anchor=j+1
	for n in range(j+2,j+end):
		if clearances[n]<clearances[anchor]: anchor=n
	var residual=(base-clearances[anchor])*ground.y
	var lever=(lowest[anchor]-at).cross(ground)
	var shift=lever*(residual/maxf(.014,lever.length_squared()))
	var change=shift.limit_length(.082)
	follow[j]=(follow[j]+change*(.59*drape)).limit_length(.69)


func project(dt:float,blend:float,force=false,disturbed=false):
	var old_height=frame[0].origin.y
	_forward()
	var axle=INF
	var center=INF
	var plane=INF
	for j in WIDTH:
		var gap=_probe(j)
		if j<6:
			center=minf(center,gap)
			plane=minf(plane,tangent[j])
		axle=minf(axle,gap)
	if blend>.01:
		var hips=center
		for j in ENDS: hips=minf(hips,clearances[j])
		var base=lerpf(axle,hips,blend)
		for j in ENDS: _adapt(j,base,plane,blend,dt,force)
		if drape>.0:
			for j in ENDS: center=minf(center,clearances[j])
			for j in ENDS: _share(j,center)
		axle=clearances[0]
		for gap in clearances: axle=minf(axle,gap)
	# Tracks carry the motion of the pelvis. When the ground is cut
	# after landing, preserve its last world height and integrate the
	# unsupported drop independently of the new local reference plane.
	var need=-axle
	if not force:
		if disturbed: rise=old_height-frame[0].origin.y
		lift_speed-=dt*(10.8 if disturbed else 16.4)
		rise+=lift_speed*dt
		if rise<=need:
			lift_speed=.0
			rise=need
		if not disturbed: rise=minf(rise,need+.158)
	else:
		rise=need
		lift_speed=.0
	_set_anchor(rise)
	planted=0
	depth=0.
	for gap in clearances:
		depth=minf(depth,gap)
		if gap<.021: planted+=1


func write():
	# Only root/pack translations change. Preserve shoulder offsets of
	# a stance already in progress during the first fraction of a second.
	for j in WIDTH:
		var tr=pose[j]
		var q=tr.basis.orthonormalized().get_rotation_quaternion()
		rig.set_bone_pose_rotation(index[j],q)
		if j==0 or j==PACK or j in ARM:
			rig.set_bone_pose_position(index[j],tr.origin)
	rig.set_bone_pose_scale(index[PACK],pose[PACK].basis.get_scale())


func mark():
	return frame[0].origin.lerp(frame[CHEST].origin,.46)
