extends RefCounted
# [FICTIONAL] A visible performer keeps the pose, scale and equipment from
# the last displayed step. Nothing here participates in match resolution.
const Support=preload("res://code/people/fall_support.gd")
const Equipment=preload("res://code/people/spilled.gd")
const DATA=Support.DATA
const STEP=1./60.
const CHANNELS=Support.WIDTH+1
const TAKES=["slip","pitch","seat","sink","knee","roll","flank","stride"]
const GROUPS=[[0,1,2,5,6,9,13,16],[7,8,14,15],[10,17],[11,12,18,19]]
const CUES=["weight","sleeve","knees","heel"]
signal touch(at:Vector3,cue:String,rate:float)
var actor
var detail=0
var range_sq=.0
var uniform:Mesh
var pack:Mesh
var support=Support.new()
var gear
var start:Array[Transform3D]=[]
var incoming_pose:Array[Quaternion]=[]
var pack_size=Vector3.ONE
var rest=PackedVector3Array()
var take=0
var flipped=false
var data:PackedVector4Array
var last=0
var pace=1.
var twist=.0
var bearing=.0
var time=.0
var debt=.0
var duration=.0
var settle_age=.0
var quiet=false
var finished=false
var motion=Vector3.ZERO
var drift=Vector3.ZERO
var phase=.0
var previous=PackedFloat32Array()
var fired=0
var next_cue=.0
var final_pose=false
var regrade=false
var channel
var threshold
var turn=.0
var landing=PackedVector2Array()
var space=Vector3.ZERO


static func choose(actor,direction:Vector3,salt:int):
	var v=actor.global_basis.orthonormalized().transposed()*direction
	v.y=.0
	var low=actor.rig.get_bone_pose_position(actor.bones[0]).y<.802
	var run=actor.speed>1.7
	var style=posmod(salt,7)
	if low and style<5: return 4 if style<3 else 3
	if v.length_squared()>.01:
		if absf(v.x)>absf(v.z)*.91: return 6 if style!=1 else 5
		if v.z>.0: return [0,5,2,0,5,2,0][style]
		return 7 if run or style==6 else (1 if style<4 else 3)
	if run: return [7,6,1,7,5,7,3][style]
	return [6,0,5,1,3,2,4][style]


func begin(person,field,travel:Vector2,incoming:Vector3,salt:int,entry=-1,reflect=-1,passage=null,porch=false):
	actor=person
	support.bind(person,field)
	pack_size=person.rig.get_bone_pose_scale(support.index[Support.PACK])
	for j in support.WIDTH:
		incoming_pose.append(person.rig.get_bone_pose_rotation(support.index[j]))
		start.append(support.pose[j])
		rest.append(person.rig.get_bone_rest(support.index[j]).origin)
	var basis=support.origin.basis.orthonormalized()
	var direction=incoming if incoming.is_finite() else Vector3.ZERO
	direction.y=.0
	direction=direction.normalized()
	var axis=basis.transposed()*direction
	take=choose(actor,direction,salt) if entry<0 else entry
	flipped=axis.x>.0 if absf(axis.x)>.46 and take==6 else posmod(salt,2)==1
	# [FICTIONAL] In an open revetment, the crosswise fall meets a
	# wall almost immediately. Pick the nearest of a side fall or a
	# seated one, then let the shoulders rotate along the channel.
	if passage and passage.inside:
		var station=(person.location-passage.center).rotated(passage.yaw)
		if absf(station.x)<4.17 and absf(station.y)<.632:
			channel={at=passage.center,yaw=passage.yaw}
			turn=wrapf(passage.yaw-atan2(-basis.x.z,basis.x.x),-PI*.5,PI*.5)
			take=6 if absf(turn)<.86 else 0
			if take==0: turn-=signf(turn)*PI*.5
			else:
				# Bias each side of the channel outwards to give adjacent
				# losses space. A very narrow cut still permits overlap.
				var towards=Vector3.RIGHT.rotated(Vector3.UP,passage.yaw)
				flipped=basis.x.dot(towards)*station.x>.0
	if porch:
		threshold=field
		if (person.location-field.door).dot(field.outward)<1.26:
			take=6 if absf(basis.x.x*field.outward.x+basis.x.z*field.outward.y)<.67 else 0
	if reflect>=0: flipped=reflect!=0
	data=DATA.get_meta(TAKES[take]+str(maxi(0,person.load_size)))
	last=data.size()/CHANNELS-1
	pace=.981+.069*sin(float(salt)*1.063)+.029*minf(2.,person.speed)
	duration=last*STEP/pace
	twist=.092*sin(float(salt)*2.834)+.162*axis.x
	bearing=.116*cos(float(salt)*.937)
	phase=sin(float(salt)*3.862)
	var v=Vector3(travel.x,.0,travel.y).limit_length(4.5)
	motion=v*(.48 if take==7 else .83)+direction*(.41+.18*phase)
	previous.resize(support.WIDTH)
	for j in support.WIDTH:
		support._probe(j)
		previous[j]=support.clearances[j]
	for mesh in person.find_children("*","MeshInstance3D",true,false):
		mesh.extra_cull_margin=maxf(mesh.extra_cull_margin,3.16)
	gear=Equipment.new().attach(person,support,salt)
	gear.touch.connect(_sound)
	return self


func _sound(at:Vector3,cue:String,rate:float):
	if not quiet and not regrade: touch.emit(at,cue,rate)


func _contacts():
	if time>.049 and (fired & 16)==0:
		fired|=16
		_sound(support.frame[2].origin,"shift",.85+motion.length()*.106)
	for k in GROUPS.size():
		var bit=1<<k
		if (fired & bit) or time<.19 or (k==3 and time<.49): continue
		if time<next_cue and k!=0: continue
		var rate=.0
		var point=Vector3.ZERO
		for j in GROUPS[k]:
			var gap=support.clearances[j]
			var speed=(previous[j]-gap)/STEP
			if gap<.035 and speed>rate:
				rate=speed
				point=support.lowest[j]
		if rate<.27 and not (k==0 and time>.61*duration and rate>.029): continue
		fired|=bit
		_sound(point,CUES[k],clampf(rate,.47,5.2))
		next_cue=time+.078
	previous=support.clearances.duplicate()


func _motion(dt:float,force=false):
	var s=minf(last,time*pace/STEP)
	var j=min(last-1,floori(s))
	var f=s-j
	var a=j*CHANNELS
	var b=a+CHANNELS
	var ratio=time/duration
	var blend=smoothstep(.0,.235,time)
	var arc=smoothstep(.0,.66,ratio)
	var offset:Vector4=data[a].lerp(data[b],f)
	var base=Vector3(offset.x,offset.y,offset.z)
	if flipped: base.x=-base.x
	var spin=(twist+bearing*arc)*arc
	if channel: spin=spin*.55+turn*smoothstep(.0,.472,ratio)
	var swivel=Quaternion(Vector3.UP,spin)
	base=swivel*base
	base=start[0].origin.lerp(base,blend)
	if time<duration:
		var damping=3.9+7.2*smoothstep(.17,.63,ratio)
		var retain=exp(-dt*damping)
		drift+=motion*(1.-retain)/damping
		motion*=retain
	base+=support.origin.basis.inverse()*(drift+space*smoothstep(.03,.74,ratio))
	var foot=support.origin*base
	if channel:
		var q=(Vector2(foot.x,foot.z)-channel.at).rotated(channel.yaw)
		var center=preload("res://code/terrain/trench.gd").bend(q.x)
		var floor_z=center+clampf(q.y-center,-.037,.165)
		q.y=lerpf(q.y,floor_z,smoothstep(.012,.39,ratio))
		var seat=channel.at+q.rotated(-channel.yaw)
		foot=Vector3(seat.x,foot.y,seat.y)
		base=support.origin.affine_inverse()*foot
	if threshold:
		var ahead=threshold.outward.dot(Vector2(foot.x,foot.z)-threshold.door)
		var separation=maxf(.467-ahead,.0)*smoothstep(.0,.18,ratio)
		foot+=Vector3(threshold.outward.x,.0,threshold.outward.y)*separation
		base=support.origin.affine_inverse()*foot
	support.grade(foot,dt,force)
	var low=smoothstep(.16,.74,ratio)
	var incline=Quaternion.IDENTITY.slerp(support.pitch,low)
	base.y*=(incline*Vector3.UP).y
	base.y+=(support.floor_y-support.origin.origin.y)/support.origin.basis.y.length()*blend
	for k in support.WIDTH:
		var idx=(Support.OTHER[k] if flipped else k)+1
		var u:Vector4=data[a+idx]
		var v:Vector4=data[b+idx]
		var pose=Quaternion(u.x,u.y,u.z,u.w).normalized().slerp(Quaternion(v.x,v.y,v.z,v.w).normalized(),f)
		if flipped: pose=Quaternion(pose.x,-pose.y,-pose.z,pose.w)
		if k==0: pose=incline*swivel*pose
		var hand=k in [6,7,8,13,14,15]
		var amount=blend if not hand else smoothstep(gear.delay*.72,gear.delay+.184,time)
		if amount<1.:
			var first=start[k].basis.orthonormalized().get_rotation_quaternion()
			pose=first.slerp(pose,amount)
		var rotation=Basis(pose)
		if k==support.PACK:
			rotation=rotation.scaled_local(Vector3(1.,1.,lerpf(1.,offset.w,amount)))
		var location=base if k==0 else start[k].origin.lerp(rest[k],amount)
		support.pose[k]=Transform3D(rotation,location)
	support.drape=smoothstep(.70,.977,ratio)
	support.project(dt,low,force,regrade)


func _show():
	support.write()
	actor.expression(STEP,true)
	actor.body.set_instance_shader_parameter(&"quiet_face",smoothstep(.016,.207,time))
	if actor.rucksack:
		actor.rucksack.set_instance_shader_parameter(&"strap_swing",actor.swing*(1.-smoothstep(.0,.73,time)))
	gear.show_kit()


func advance(dt:float):
	if dt<=.0 or finished: return
	debt+=dt
	var changed=false
	var wrote=false
	while debt>=STEP-.00000001:
		debt-=STEP
		changed=true
		time+=STEP
		if not final_pose:
			_motion(STEP)
			_contacts()
			wrote=true
			# Do not sleep while dropping into freshly cut soil.
			if time>=duration and absf(support.lift_speed)<.0001:
				settle_age+=STEP
				if settle_age>.36: final_pose=true
			else: settle_age=.0
		gear.advance(STEP,time,support,motion,phase)
		if final_pose and gear.asleep():
			finished=true
			break
	if wrote: _show()
	elif changed: gear.show_kit()


# [FICTIONAL] The observer reaches this scene after the contact.
# Project the end of the same take on today's ground without playing
# old impacts, sounds or a burst of catch-up physics on discovery.
func discover():
	quiet=true
	time=duration+.53
	drift=motion*.177
	motion=Vector3.ZERO
	for i in 3: _motion(STEP,true)
	gear.discover(support,phase)
	final_pose=true
	finished=true
	_show()


func settle():
	if not final_pose: return
	final_pose=false
	finished=false
	regrade=true
	settle_age=.0
	gear.wake()


# The viewer can replay the exact entry pose without advancing a gait.
func rewind():
	gear.restore()
	# Reconstructing an input quaternion through a rotation matrix would
	# add tiny changes at each replay and feed them to the kit contacts.
	for j in support.WIDTH:
		var bone=support.index[j]
		actor.rig.set_bone_pose_rotation(bone,incoming_pose[j])
		actor.rig.set_bone_pose_position(bone,start[j].origin)
	actor.rig.set_bone_pose_scale(support.index[Support.PACK],pack_size)
	actor.body.set_instance_shader_parameter(&"quiet_face",.0)
	actor.expression(.0,true,true)
	if actor.rucksack:
		actor.rucksack.set_instance_shader_parameter(&"strap_swing",actor.swing)


func center():
	return support.mark()
