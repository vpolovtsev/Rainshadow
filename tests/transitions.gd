extends SceneTree
# [FICTIONAL] Measured retarget continuity, sole locks and interruptible transitions.
const Book=preload("res://code/book.gd")
const People=preload("res://code/people.gd")
const Motion=preload("res://code/people/transitions.gd")
var failures=0
var taken={}
var interruptions=0
var holds=0
var slide=.0
var ik=.0
var shape=.0
var slip=.0
var fall=.0
var rotation=.0
var peak=.0
var mirrored=false
var straight=false

func expect(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func height(p:Vector2): return .074*p.x+.041*sin(p.y*.7)

func _initialize(): call_deferred("run")

func _tracks():
	var count=0
	var continuous=true
	var distinct=true
	for key in Motion.Takes.get_meta_list():
		var data:PackedVector4Array=Motion.Takes.get_meta(key)
		var n=data.size()/23
		count+=n
		var motion=.0
		for i in 23:
			motion+=data[i].distance_to(data[(n-1)*23+i])
			for j in n:
				var pose=data[23*j+i]
				if not pose.is_finite(): continuous=false
				if i in [0,13,21]: continue
				if absf(pose.length()-1.)>.0001: continuous=false
				if j>0 and pose.dot(data[23*(j-1)+i])<.84: continuous=false
		distinct=distinct and motion>.25
	expect(count==482 and continuous and distinct,"ten finite non-looping transfers, "+str(count)+" poses")

func _pose(actor):
	var t=actor.transfer
	return [actor.location,actor.heading,actor.rig.get_bone_global_pose(actor.bones[2]),actor.frames.duplicate(),
		actor.gear.model.transform,actor.swing,t.amount,t.shot.time if t.shot else -1.,actor.left.foot,actor.right.foot]

func _course(actor, hz:int, distance:float):
	var dt=1./hz
	var goal=Vector2.ZERO
	var last
	var prior=.0
	actor.waiting=true
	for i in hz*14:
		var t=i*dt
		var pace=3.21*(smoothstep(.32,.88,t)-smoothstep(3.53,4.28,t))
		pace+=1.32*(smoothstep(5.1,5.43,t)-smoothstep(8.,8.58,t))
		if t>9. and t<10.54 or t>10.84 and t<11.93: pace=3.27
		var yaw=1.16*(smoothstep(1.13,1.92,t)-smoothstep(2.27,3.19,t))
		yaw-=1.24*(smoothstep(5.52,6.44,t)-smoothstep(6.73,7.7,t))
		goal+=Vector2.UP.rotated(-yaw)*pace*dt
		var saved=[actor.left.foot,actor.right.foot]
		var locked=[actor.left.bearing,actor.right.bearing]
		var hits=[actor.left.strikes,actor.right.strikes]
		actor.advance(goal,yaw,pace,self,dt,t+1.27,distance)
		var ramp=actor.transfer
		if ramp.shot and ramp.amount>.26:
			taken[ramp.shot.key]=true
			peak=maxf(peak,ramp.amount)
			if ramp.shot.mirror: mirrored=true
			else: straight=true
			if ramp.tail: interruptions+=1
			if i%8==0:
				var frozen=_pose(actor)
				actor.advance(goal+Vector2.ONE,yaw+.67,.0,self,.0,t+3.,distance)
				if _pose(actor)==frozen: holds+=1
				else: failures+=1
		if i%29==0 and ramp.shot and ramp.amount>.5:
			# Verify the retarget actually modifies pose channels. A
			# detached scratch array would pass the clip selection checks.
			var before=actor.frames.duplicate()
			var strength=ramp.shot.weight
			ramp.shot.weight=1.
			ramp.shot.mix(actor)
			for j in 7: shape=maxf(shape,before[j].distance_to(actor.frames[j]))
			actor.frames=before
			ramp.shot.weight=strength
		if distance>46.: continue
		for k in 2:
			var leg=actor.left if k==0 else actor.right
			if leg.bearing:
				var boot=actor.rig.get_bone_global_pose(leg.boot)
				ik=maxf(ik,boot.origin.distance_to(leg.target))
			if i and locked[k] and leg.bearing and leg.strikes==hits[k]:
				slide=maxf(slide,saved[k].distance_to(leg.foot))
		var chest=actor.rig.get_bone_global_pose(actor.bones[2])
		var prop=chest*actor.gear.model.transform
		for k in 2:
			var palm=actor.rig.get_bone_global_pose(actor.bones[8+3*k])
			slip=maxf(slip,palm.origin.distance_to(prop*actor.gear.cuffs[k]))
		if i and hz>=60:
			rotation=maxf(rotation,rad_to_deg(chest.basis.get_rotation_quaternion().angle_to(last)))
			fall=maxf(fall,absf(actor.hip_height-prior))
		prior=actor.hip_height
		last=chest.basis.get_rotation_quaternion()
	expect(actor.transfer.amount==.0 and not actor.transfer.shot and not actor.transfer.tail and
		actor.left.bearing and actor.right.bearing,"finished course at %d Hz / %d m"%[hz,distance])

func run():
	_tracks()
	Book.configure()
	var people=People.new()
	var unit={id=118,design=0,kind=0,spec=Book.unit(0,0),count=5,yaw=0.,faction=0}
	var group=people.spawn(unit)
	root.add_child(group)
	for person in group.members:
		_course(person,60,4.)
	_course(group.members[0],30,155.)
	_course(group.members[1],24,32.)
	_course(group.members[2],30,215.)
	print("Tracks ",taken.keys()," peak ",peak," overlapping ",interruptions," held ",holds)
	print("Measured delta ",shape," ankle gap ",ik)
	expect(shape>.01 and ik<.006,"recorded movement reaches the rig and loaded ankles reach their targets")
	print("Sole motion ",slide," grip ",slip," single-frame hip ",fall," chest degrees ",rotation)
	expect(taken.size()==10 and peak>.72 and mirrored and straight,"both lead legs and all performance choices")
	expect(holds>40 and interruptions>0,"freeze and interrupt during a weight shift")
	expect(slide<.0001 and slip<.002,"planted soles and both palms remain anchored")
	expect(fall<.082 and rotation<12.,"hip and shoulder continuity at 60 Hz")
	group.free()
	print("END failures=",failures)
	quit(1 if failures else 0)
