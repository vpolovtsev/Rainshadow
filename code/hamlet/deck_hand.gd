extends RefCounted
# [FICTIONAL] The platform worker climbs, plants both feet and guides a
# bundle. All targets are local to the bay. Replaying a build, advancing
# it while distant, or viewing it on a rotated site gives the same grip.
const DECK=1.853
const STEP=DECK/7.
const TURN=-PI*.5
const SOLE=Vector3(0.,-.0896,-.045)
const TOP=[Vector3(-.989,DECK,.714),Vector3(-.637,DECK,.981),
	Vector3(-.315,DECK,.577),Vector3(.132,DECK,.712),Vector3(-.127,DECK,.604)]
const FACING=[TURN,TURN,-.63,.091,-.137]
var actor
var phase=.0
var step=.0
var on_load=.0
var foot=[Vector3.ZERO,Vector3.ZERO]
var toe=[0.,0.]
var weight=[false,false]
var support=[0,0]
var grip=[Vector3.ZERO,Vector3.ZERO]
var reach=[0.,0.]
var look=.0

static func access(t:float):
	return 11.*minf(clampf((t-.106)/.318,.0,1.),clampf((.914-t)/.234,.0,1.))

static func rail(y:float):
	return -1.428+.203*clampf(y/DECK,.0,1.)

func _touch(i:int,n:int):
	var z=.851+float(2*i-1)*.121
	if n==0: return Vector3(-1.741-.058*i,0.,z)
	if n<7: return Vector3(rail(n*STEP)-.072,n*STEP,z)
	return TOP[n-7]

func _angle(n:int):
	return TURN if n<7 else FACING[n-7]

func _stride(i:int):
	# Feet trade support. A shoe moves back from the rung before
	# rising past its neighbor. Each contact survives a reversed pass.
	var next=1+i
	var last=0
	while next<=step:
		last=next
		next+=2
	var start=_touch(i,last)
	support[i]=last
	foot[i]=start
	toe[i]=_angle(last)
	weight[i]=true
	if next>11 or step<=next-1.: return
	var t=step-next+1.
	var f=t*t*(3.-2.*t)
	var arc=4.*f*(1.-f)
	var goal=_touch(i,next)
	weight[i]=false
	var p=start.lerp(goal,f)
	var retract=smoothstep(.0,.249,t)*(1.-smoothstep(.62,1.,t))
	if next<=6: p.x-=.163*retract
	if next>=7:
		p.y=lerpf(start.y,goal.y,smoothstep(.082,.737,t))+.104*arc
		if next<=8:
			# The first and trailing boots both have to crest the last
			# rung before moving over the decking, in either direction.
			p.x=lerpf(start.x,goal.x,smoothstep(.497,1.,t))-.168*retract
	else:
		p.y=lerpf(start.y,goal.y,smoothstep(.077,.829,t))+.058*arc
	foot[i]=p
	toe[i]=lerp_angle(_angle(last),_angle(next),f)

func _hips(time:float,step_up:float,turn:float):
	var mid=(foot[0]+foot[1])*.5
	var lift=minf(foot[0].y,foot[1].y)
	var low=smoothstep(.02,.98,absf(foot[0].y-foot[1].y)/STEP)
	var settle=sin(time*1.676)
	var entry=smoothstep(.0,1.43,step)
	var x=rail(lift)-.363-entry*.091
	var follow=lerpf(x,mid.x,smoothstep(6.03,7.97,step))
	var side=(.032*sin(step*PI)+.018*cos(step*PI))*step_up
	var pos=Vector3(follow,lift,lerpf(.851,mid.z,smoothstep(6.53,9.46,step))+side)
	var angle=lerp_angle(TURN,.0,turn)
	actor.transform=Transform3D(Basis(Vector3.UP,angle).scaled_local(actor.build),pos)
	actor.waiting=false
	actor.heading=actor.global_rotation.y
	actor.ground=actor.global_position.y
	actor.location=Vector2(actor.global_position.x,actor.global_position.z)
	actor.inverse_basis=actor.global_basis.inverse()
	# Retain the idle performance underneath the climb and reach.
	actor.sample(actor.idle,fposmod(time*actor.idle_rate,1.),1.,1.)
	var posture=Quaternion.IDENTITY.slerp(actor.q(1),.173)
	posture*=Quaternion(Vector3.UP,.094*sin(PI*step)*step_up)
	var rig:Skeleton3D=actor.rig
	rig.set_bone_pose_rotation(actor.bones[0],posture)
	var root=Vector3((.012*settle-.021*cos(step*PI))*step_up,
		.879-.021*low+.008*sin(time*3.28)-.037*on_load,.013)
	for i in 2:
		var leg=actor.left if i==0 else actor.right
		leg.socket=posture*leg.base
		leg.swivel=Quaternion(Vector3.UP,toe[i]-angle)
		leg.roll=Quaternion.IDENTITY
		leg.bearing=weight[i]
		leg.target=actor.transform.affine_inverse()*foot[i]-leg.swivel*SOLE
		leg.landing=actor.get_parent().global_transform*foot[i]
		leg.foot=Vector2(leg.landing.x,leg.landing.z)
		leg.yaw=actor.heading+toe[i]-angle
		leg.pitch=.0
		leg.clearance=.0 if weight[i] else .13
		var d=leg.target-leg.socket-root
		var l=leg.upper+leg.lower-.002
		var ceiling=leg.target.y-leg.socket.y+sqrt(maxf(.01,l*l-d.x*d.x-d.z*d.z))
		root.y=minf(root.y,ceiling)
	actor.hip_height=root.y
	rig.set_bone_pose_position(actor.bones[0],root)
	var open=.43*smoothstep(.0,.673,step)*(1.-smoothstep(6.06,7.316,step))
	actor.left.bend(rig,root,posture,open)
	actor.right.bend(rig,root,posture,open)

func _trunk(time:float,step_up:float,turn:float):
	var rise=smoothstep(.26,.478,phase)
	var release=smoothstep(.651,.696,phase)
	var sweep=smoothstep(6.08,9.91,step)
	var twist=.071*sin(step*PI)*step_up
	var breath=sin(time*2.161)
	var nod=.041*sin(time*1.876)
	look=lerpf(.229-.16*sweep,lerpf(-.529,-.137,rise)-.187*on_load+.33*release,turn)
	var guiding=.18*(smoothstep(.483,.52,phase)-smoothstep(.534,.587,phase))
	var lean=.432*step_up+.042+.136*on_load+guiding
	var turn_head=-.27*sin(PI*sweep)+.059*cos(time*.91)
	var poses=[
		Quaternion.from_euler(Vector3(-lean+.016*breath,twist,.043*cos(step*PI)*step_up)),
		Quaternion.from_euler(Vector3(-.067-.025*on_load,.046*sin(time*1.3)-twist*.33,.028*breath)),
		Quaternion.from_euler(Vector3(.45*(look+lean),turn_head*.421,.0)),
		Quaternion.from_euler(Vector3(.55*(look+lean)+nod,turn_head*.579,.043*sin(time*2.7))),
		Quaternion.IDENTITY]
	for i in poses.size():
		var q=Quaternion.IDENTITY.slerp(actor.q(i+2),.126 if i<=1 else .054)
		actor.rig.set_bone_pose_rotation(actor.bones[i+1],q*poses[i])

func _rung(i:int):
	# Advance each glove once per two footholds, offset from its boot.
	var s=clampf(step+.61-i,.0,7.)
	var whole=floorf(s*.5)*2.
	var u=clampf((s-whole)/.94,.0,1.)
	var lift=whole+2.*smoothstep(.0,1.,u)
	var y=clampf(.963+1.65*(actor.build.y-1.024)+STEP*(lift+i),.91,2.641)
	var x=rail(y)
	var pad=.079+(.095+.052*i)*(actor.build.y-.985)+.0051*i
	return Vector3(x-pad-.094*sin(u*PI),y,.851+(2*i-1)*.292)

func _arms(i:int,time:float,load_pose:Transform3D):
	var side=2*i-1.
	var hook=1.-smoothstep(6.343+.116*i,7.986+.11*i,step)
	hook*=smoothstep(.069,.109,phase)*(1.-smoothstep(.915,.955,phase))
	var gesture=smoothstep(.404,.457,phase)*(1.-smoothstep(.469,.521,phase))
	var sway=sin(time*2.22+.86*i)
	var wave=gesture if i==1 else .061*gesture
	var local=Vector3(side*(.289+.044*wave),1.045+.552*wave+.026*sway,-.314+.094*wave)
	var aim=actor.transform*local
	var ladder=_rung(i)
	var rest=actor.transform.basis.orthonormalized()*Vector3(side*.045,-.42+.91*wave,-.91).normalized()
	aim=aim.lerp(ladder,hook)
	if step>6.28 and hook>0.:
		var slide=1.-hook
		aim.y+=.359*4.*slide*hook
		aim.z+=side*.089*4.*slide*hook
	var axis=rest.lerp(Vector3(1.,.05,.0),hook).normalized()
	# Land on the edge before the clamp opens. Leaving the panel, the
	# palm draws back up and toward the chest instead of passing through.
	# Stagger the gloves across two different ribs. Each offset includes
	# the fingers below the palm center in this character's hand mesh.
	var palm_height=.0551+.052*(actor.build.y-.985)-.0115*i
	var place=load_pose*Vector3(side*(.264+.026*i),palm_height,.184-.022*i)
	var u=smoothstep(.506+.009*i,.575+.003*i,phase)*(1.-smoothstep(.648+.005*i,.679+.007*i,phase))
	aim=aim.lerp(place,u)
	aim.y+=.181*4.*u*(1.-u)
	axis=axis.lerp(load_pose.basis*Vector3(.0,-.274,-.962),u).normalized()
	grip[i]=aim
	var arm=actor.gear
	var rig:Skeleton3D=actor.rig
	var chest=actor.transform*rig.get_bone_global_pose(actor.bones[2])
	var hand=actor.bones[8+i*3]
	var rest_axis=Vector3(side*.048,-.055,-.031).normalized()
	var wrist=aim-.082*axis
	var wrist_local=chest.affine_inverse()*wrist
	reach[i]=(arm.sockets[i][0]-wrist_local).length()
	arm._reach(actor,i,wrist_local,.621,.0)
	var facing=actor.transform.basis.orthonormalized()
	var basis=Basis(Quaternion(rest_axis,(facing.inverse()*axis).normalized()))
	var parent=rig.get_bone_global_pose(rig.get_bone_parent(hand)).basis
	rig.set_bone_pose_rotation(hand,(parent.inverse()*basis).orthonormalized().get_rotation_quaternion())

func perform(stage:float,time:float,load_pose:Transform3D):
	phase=stage
	step=access(phase)
	on_load=smoothstep(.51,.574,phase)*(1.-smoothstep(.647,.682,phase))
	var turn=smoothstep(7.998,10.337,step)
	var step_up=smoothstep(.1,1.4,step)*(1.-smoothstep(7.9,10.82,step))
	_stride(0)
	_stride(1)
	time+=actor.offset_time
	_hips(time,step_up,turn)
	_trunk(time,step_up,turn)
	actor.expression(.0,true)
	for i in 2: _arms(i,time,load_pose)
