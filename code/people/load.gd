extends RefCounted
# [FICTIONAL] Two-arm pose constraints for decorative props. These are
# anchored in chest space and remain continuous over a change of stride.
const Props = preload("res://code/fieldwork.gd")
const Joinery = preload("res://code/people/joinery.gd")
const CREW = -1
const LABOURER = -2
const PORTER = -3
const RECEIVER = -4
var crouch=0.
var lean:float = 0.
var handling = true
var station:Node3D
var model
var variant = 0
var costume=0
var style = 0
var kit
var job
var accessories=[]
var reader:MeshInstance3D
var focus=0.
var sockets = []

func _mount(rig,bone):
	var node = BoneAttachment3D.new()
	rig.add_child(node)
	node.bone_name = bone
	return node

static func workwear(design:int) -> bool:
	return design in [CREW,LABOURER,RECEIVER]

func fit(actor,design:int,faction:int):
	variant = design
	costume=faction
	style = actor.carriage
	var rig = actor.rig
	var chest = _mount(rig,&"Chest")
	if design==CREW: job=Joinery.new()
	if workwear(design):
		accessories.append(Props.attach(_mount(rig,&"Head"),"helmet",120.))
		accessories.append(Props.attach(chest,"vest",120.))
		accessories[0].position.y=.012
		accessories[0].rotation.x=.158
		var deck=design==RECEIVER
		var cap=Vector3(.89,3.73,18.6) if deck else (Vector3(1.05,2.41,.57) if style==0 else Vector3.ONE)
		var bib=Vector3(.946,1.72,.81) if deck else (Vector3(.96,1.41,.84) if style==0 else Vector3(1.,.91,.74))
		accessories[0].set_instance_shader_parameter(&"pigment",cap)
		accessories[1].set_instance_shader_parameter(&"pigment",bib)
		kit = "toolbox" if design==LABOURER else ("timber" if style==0 else "mallet")
		if design==RECEIVER: kit="rigging_vest"
		# Only the bench worker keeps this tool in hand. The same rig is
		# shared by the carrier, the hoist receiver and workers in transit.
		if kit=="timber":
			actor.short_walk=true
			job.shape=actor.body.find_blend_shape_by_name(&"TimberGrip")
		if kit=="mallet":
			var grip=actor.body.find_blend_shape_by_name(&"BenchGrip")
			if grip>=0: actor.body.set_blend_shape_value(grip,1.)
	elif design==PORTER:
		kit="sack%d"%style
		job=preload("res://code/people/porter.gd").new()
		job.fit(actor)
	elif design==10 and style==0:
		kit = "folio"
		reader = rig.find_child("Walker",true,false)
	elif design==1:
		kit = "case" if style==0 else "carry%d"%faction
	elif design==12: kit = "aid"
	elif design==11 and style<2: kit = "toolbox"
	else: kit = "carry%d"%faction
	model = Props.attach(chest,kit)
	if kit.begins_with("carry"):
		model.set_instance_shader_parameter(&"loop_a",model.mesh.get_meta(&"loop_a"))
		model.set_instance_shader_parameter(&"loop_b",model.mesh.get_meta(&"loop_b"))
		model.extra_cull_margin=.39
		actor.body.mesh=load("res://assets/fieldwork/sleeves%d.res"%faction)
		var delta=actor.body.mesh.get_meta("tailoring")
		cuffs=[CUFF[0]+delta[0],CUFF[1]+delta[1]]
		palm=cuffs[0]
		var dyes=[Vector3.ONE,Vector3(1.18,1.11,.891),Vector3(.824,.897,.934),Vector3(1.033,.964,.883),Vector3(.896,.915,.84)]
		model.set_instance_shader_parameter(&"cloth_tint",dyes[style])
	for bone in [6,9]:
		var pivot = rig.get_bone_rest(actor.bones[bone]).origin
		var a = rig.get_bone_rest(actor.bones[bone+1]).origin
		var b = rig.get_bone_rest(actor.bones[bone+2]).origin
		sockets.append([pivot,a,b,a.length(),b.length()])

func _reach(actor,index:int,goal:Vector3,out:float,twist:float):
	var rig = actor.rig
	var first = 6+3*index
	var side = 2.*index-1.
	var socket = sockets[index]
	var span = goal-socket[0]
	if actor.startle: span-=actor.startle.raised[index]
	if actor.posture and actor.posture.displaced: span-=actor.posture.shoulder_delta[index]
	var u:float = socket[3]
	var v:float = socket[4]
	var length = clampf(span.length(),.108,u+v-.002)
	var axis = span.normalized()
	var pole = Vector3(side*out,-1.,.37)
	var normal = (pole-axis*pole.dot(axis)).normalized()
	var along = (u*u-v*v+length*length)/(2.*length)
	var a = axis*along+normal*sqrt(maxf(0.,u*u-along*along))
	var b = axis*length-a
	var q1 = Quaternion(socket[1].normalized(),a.normalized())
	var q2 = Quaternion(socket[2].normalized(),b.normalized())
	rig.set_bone_pose_rotation(actor.bones[first],q1)
	rig.set_bone_pose_rotation(actor.bones[first+1],q1.inverse()*q2)
	rig.set_bone_pose_rotation(actor.bones[first+2],Quaternion(Vector3.RIGHT,twist))
	return q2

# [FICTIONAL] A reader alternates between looking ahead and consulting the
# page. His glance leads the lift, then the wrists settle after he looks up.
# Glove pads in the rest mesh sit forward of the wrist. Fix the palm
# planes in cover space, keeping the supporting hand below the cloth.
const GRIP=[Vector3(-.207,-.082,.055),Vector3(.206,-.116,-.038)]
func _grip(actor,index,folder,clock):
	var side=2*index-1
	var wrist=GRIP[index]
	if index==0:
		wrist.x+=focus*(.028+.019*sin(clock*2.87))
		wrist.y+=focus*(.022+.009*cos(clock*5.21))
	_reach(actor,index,folder*wrist,.49,0.)
	var palm=Basis(Vector3(.35,.36,.86),Vector3(-.44,-.75,.49),Vector3(.83,-.55,-.11)).orthonormalized()
	if index==1:
		palm=Basis(Vector3(-.35,.36,-.86),Vector3(.44,-.75,-.49),Vector3(-.83,-.55,.11)).orthonormalized()
	else:
		palm=Basis(Vector3(palm.x.x,-palm.x.y,-palm.x.z),
			Vector3(-palm.y.x,palm.y.y,palm.y.z),Vector3(-palm.z.x,palm.z.y,palm.z.z))
	palm=Basis(Vector3.BACK,side*(.52 if index==0 else .34))*palm
	var bone=actor.bones[8+3*index]
	var rig=actor.rig
	var chest=rig.get_bone_global_pose(actor.bones[2]).basis
	var arm=rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis
	rig.set_bone_pose_rotation(bone,(arm.inverse()*chest*folder.basis*palm).get_rotation_quaternion())

# [FICTIONAL] Each sewn edge is asymmetric. Keep the palms in cloth space
# while the wrists follow the two ends, even on the narrower porch meshes.
const SEAMS=[
	[Vector3(-.232,-.091,.213),Vector3(.232,-.095,.213)],
	[Vector3(-.232,-.092,.213),Vector3(.232,-.123,.213)]
]
func _support(actor,carry,time:float):
	var rig=actor.rig
	var frame=rig.get_bone_global_pose(actor.bones[2]).basis*carry.basis.orthonormalized()
	for i in 2:
		var s=1.-2.*i
		var release=time-(.009 if i==style else .0)
		var slip=smoothstep(.011,.067,release)
		var free=smoothstep(.037,.104,release)
		var joint=6+3*i
		var old=[]
		if free>.0:
			for k in 3: old.append(rig.get_bone_pose_rotation(actor.bones[joint+k]))
		var target=SEAMS[style][i]+Vector3(-s*.053,.037,.132)*slip
		_reach(actor,i,carry*target,.69+.24*slip,0.)
		var palm=Basis(Vector3(.317,.637*s,.702*s),Vector3(-.823*s,.553,-.130),
			Vector3(-.471*s,-.537,.700)).orthonormalized()
		var bone=actor.bones[joint+2]
		var arm=rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis
		var q=(arm.inverse()*frame*palm).orthonormalized().get_rotation_quaternion()
		rig.set_bone_pose_rotation(bone,q*Quaternion(Vector3.RIGHT,.31*slip))
		if free>.0:
			for k in 3:
				bone=actor.bones[joint+k]
				rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone).slerp(old[k],free))

func _read(actor,clock,rise,walk,pitch):
	var t=fposmod(clock,6.4)
	var weight=(1.-.96*actor.turning)*(1.-.84*actor.gait_mix*actor.gait)
	if actor.startle: weight*=1.-actor.startle.hunch*.73
	var lift=(smoothstep(.18,.97,t)-smoothstep(2.72,3.56,t))*weight
	focus=(smoothstep(.41,1.04,t)-smoothstep(2.42,3.15,t))*weight
	var eyes=(smoothstep(.26,.52,t)-smoothstep(2.27,2.56,t))*weight
	reader.set_instance_shader_parameter(&"page_focus",eyes)
	var angle=-.64-.059*walk-.34*lift
	var tilt=.099+.08*walk-.091*lift
	var roll=.095+pitch-.06*lift+.028*sin(3.51*clock)
	var folder=Transform3D(Basis.from_euler(Vector3(angle,tilt,roll)),
		Vector3(.009+.013*walk,.037+.021*rise+.154*lift,-.359-.043*lift))
	model.transform=folder
	for i in 2: _grip(actor,i,folder,clock)
	if focus<=.001: return
	var rig=actor.rig
	var head=rig.get_bone_global_pose(actor.bones[4])
	var paper=rig.get_bone_global_pose(actor.bones[2])*folder
	var word=paper*Vector3(.057*sin(clock*2.87),.013*cos(clock*5.21),.018)
	var aim=(head.basis.inverse()*(word-head.origin)).normalized()
	var arc=Quaternion(Vector3.FORWARD,aim)
	var bend=focus*minf(.885,.84/maxf(.01,arc.get_angle()))
	for j in [3,4]:
		var id=actor.bones[j]
		var correction=Quaternion.IDENTITY.slerp(arc,bend*(.44 if j==3 else .56))
		rig.set_bone_pose_rotation(id,rig.get_bone_pose_rotation(id)*correction)

# [FICTIONAL] Gloves are skinned to the actor while the decorative prop is
# rigid. Register the two palm frames in prop space, then let the shoulders
# absorb the movement. All four art variants share the contact patches.
const CUFF=[Vector3(-.237,-.059,.0542),Vector3(.1768,-.0976,.0542)]
var palm=Vector3.ZERO
var cuffs=CUFF
const ROLL=[Vector3(1.5745,.5442,1.9779),Vector3(.8285,1.39,-.626)]
var contact_orientations=[]
var cloth_delta=Vector4.ZERO
var wears_tape=false
const SHIRT_AXES=[&"shirt_x",&"shirt_y",&"shirt_z"]

func _pose_load(actor,carry:Transform3D,lag:Vector3,close:bool):
	# Keep both wrists inside the reach of their own arm. A short return
	# toward the torso avoids the fully straight elbow on a sharp turn.
	for i in 2:
		var arm=sockets[i]
		var ray=carry*cuffs[i]-arm[0]
		if actor.startle: ray-=actor.startle.raised[i]
		if actor.posture and actor.posture.displaced: ray-=actor.posture.shoulder_delta[i]
		var length=ray.length()
		var spare=arm[3]+arm[4]-length
		if spare<.027:
			var slack=.027-spare
			carry.origin-=ray*(slack*slack/((slack+.018)*maxf(length,.01)))
	model.transform=carry
	if contact_orientations.is_empty():
		for vector in ROLL:
			contact_orientations.append(Quaternion(vector.normalized(),vector.length()))
	var pose=carry.basis.get_rotation_quaternion()
	for i in 2:
		var opening=.62+.15*actor.gait+.07*sin(actor.offset_time+i)
		if actor.posture: opening+=actor.posture.caution*(.18 if i==0 else 1.12)
		var q=_reach(actor,i,carry*cuffs[i],opening,.0)
		actor.rig.set_bone_pose_rotation(actor.bones[8+3*i],q.inverse()*pose*contact_orientations[i])
	if actor.posture and actor.posture.action>.0: actor.posture.settle(actor,carry)
	# Sweep the centre over the shoulder and in front of the pouches.
	# The same transform works for both drawing levels and every frame.
	if close or not wears_tape:
		var shirt=carry.inverse()
		var p=shirt.origin
		for i in 3:
			var axis=shirt.basis[i]
			model.set_instance_shader_parameter(SHIRT_AXES[i],
				Vector4(axis.x,axis.y,axis.z,p[i]))
		var d=shirt*Vector3(.094,.256,-.24)-Vector3(.045,.204,.092)
		cloth_delta=Vector4(d.x,d.y,d.z,clampf(-lag.x*.57+lag.y*.41,-.029,.029))
		model.set_instance_shader_parameter(&"webbing",cloth_delta)
		wears_tape=true

# [FICTIONAL] The left arm takes the load as the right wrist travels
# over the shoulder. Solve in current chest space through a turn or jog.
func toss(actor,t:float):
	var engagement=smoothstep(.0,.174,t)*(1.-smoothstep(.581,.857,t))
	if engagement<=.0: return
	var saved:Array[Quaternion]=[]
	var rig=actor.rig
	for i in [9,10,11]: saved.append(rig.get_bone_pose_rotation(actor.bones[i]))
	var load=Vector3(.298,.022,-.268)
	var raised=load.lerp(Vector3(.446,.284,.029),smoothstep(.036,.294,t))
	var over=raised.lerp(Vector3(.374,.519,-.046),smoothstep(.247,.395,t))
	var toss=over.lerp(Vector3(.227,.29,-.531),smoothstep(.353,.485,t))
	var forward=toss.lerp(Vector3(.163,.013,-.523),smoothstep(.438,.605,t))
	var twist=smoothstep(.251,.461,t)
	var pose=_reach(actor,1,forward,1.12,.0)
	var palm_pose=Quaternion.from_euler(Vector3(1.295-1.083*twist,1.571,-.465+.718*twist))
	rig.set_bone_pose_rotation(actor.bones[11],pose.inverse()*palm_pose)
	for j in 3:
		var joint=actor.bones[9+j]
		rig.set_bone_pose_rotation(joint,saved[j].slerp(rig.get_bone_pose_rotation(joint),engagement))


func move(actor,clock:float,rest:float,breath:float,lag=Vector3.ZERO,close=true):
	var rhythm = actor.cycle*TAU
	var rise = sin(2.*rhythm+.74)*actor.gait
	var walk = cos(rhythm+.29)*actor.gait
	var settle = sin(clock*1.29+float(style))*.016*rest
	var pitch = actor.sway*.43+actor.push*.48
	if kit=="folio":
		_read(actor,clock,rise,walk,pitch)
	elif kit=="case":
		var loadout = Transform3D(Basis.from_euler(Vector3(.021,-.142+.077*walk,.067+rise*.032)),Vector3(.0,-.068+rise*.019,-.369))
		model.transform = loadout
		for i in 2: _reach(actor,i,loadout*Vector3((i*2-1)*.264,-.09,.058),.78,.121)
	elif variant==PORTER:
		job.carry(actor)
	elif kit=="timber":
		job.carry(actor,rise,walk,lag)
	elif kit=="mallet":
		job.bench(actor)
	elif kit=="toolbox" or kit=="aid":
		var sign_x = -1. if style%2==0 else 1.
		var at = Vector3(sign_x*.373,-.249+.053*absf(walk),-.098+.169*walk*sign_x)
		model.transform = Transform3D(Basis.from_euler(Vector3(.069*walk,-sign_x*1.51,.081*rise+pitch)),at)
		_reach(actor,1 if sign_x>0 else 0,at+Vector3(-sign_x*.012,.068,.027),.37,0.)
	else:
		# Weight transfers between the shoulders as the stride opens. A
		# settled hold changes with the person's resting posture and pack.
		var running=actor.gait_mix*actor.gait
		var adjust=rest*(.5+.5*sin(clock*(.49+actor.idle_rate)+float(style)))
		var y=[.21,.453,.292,.53,.16][style]+.046*walk+settle-actor.turning*.13
		y+=lag.y*.74+actor.sway*.28+.029*adjust-.031*running
		var shift=.015*breath+.005*rise+.5*lag.y-.019*adjust+.032*running
		var near=-.287-.021*float(style%2)+lag.z*.32
		var carry=Transform3D(Basis.from_euler(Vector3(-.073+pitch-.067*running+lag.y,
			-.21-.179*float(style%2)+.069*walk+.29*actor.sway+.47*lag.x,y)),
			Vector3(.021+.025*walk+lag.x*.32,-.012-.036*float(style%3)+shift,near))
		cuffs[0]=palm
		if actor.posture and actor.posture.caution>.0:
			carry=actor.posture.hands(actor,carry,lag)
		_pose_load(actor,carry,lag,close)
