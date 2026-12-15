extends RefCounted
# [FICTIONAL] Two-arm pose constraints for decorative props. These are
# anchored in chest space and remain continuous over a change of stride.
const Props = preload("res://code/fieldwork.gd")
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
var style = 0
var kit
var accessories=[]
var reader:MeshInstance3D
var focus=0.
var sockets = []

func _mount(rig,bone):
	var node = BoneAttachment3D.new()
	rig.add_child(node)
	node.bone_name = bone
	return node

func fit(actor,design:int,faction:int):
	variant = design
	style = actor.carriage
	var rig = actor.rig
	var chest = _mount(rig,&"Chest")
	if design in [CREW,LABOURER,RECEIVER]:
		accessories.append(Props.attach(_mount(rig,&"Head"),"helmet",120.))
		accessories.append(Props.attach(chest,"vest",120.))
		kit = "toolbox" if design==LABOURER else ("timber" if style==0 else "mallet")
		if design==RECEIVER: kit="rigging_vest"
	elif design==PORTER: kit="sack%d"%style
	elif design==10 and style==0:
		kit = "folio"
		reader = rig.find_child("Walker",true,false)
	elif design==1:
		var roll = Props.attach(_mount(rig,&"Load"),"roll",135.)
		roll.position = Vector3(0.,.072,.269)
		accessories.append(roll)
		kit = "case" if style==0 else "carry%d"%faction
	elif design==12: kit = "aid"
	elif design==11 and style<2: kit = "toolbox"
	else: kit = "carry%d"%faction
	model = Props.attach(chest,kit)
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
	[Vector3(-.232,-.108,.213),Vector3(.232,-.090,.213)],
	[Vector3(-.232,-.084,.213),Vector3(.232,-.092,.213)]
]
func _support(actor,carry):
	var rig=actor.rig
	var frame=rig.get_bone_global_pose(actor.bones[2]).basis*carry.basis.orthonormalized()
	for i in 2:
		_reach(actor,i,carry*SEAMS[style][i],.69,0.)
		var s=1.-2.*i
		var palm=Basis(Vector3(.317,.637*s,.702*s),Vector3(-.823*s,.553,-.130),
			Vector3(-.471*s,-.537,.700)).orthonormalized()
		var bone=actor.bones[8+3*i]
		var arm=rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis
		rig.set_bone_pose_rotation(bone,(arm.inverse()*frame*palm).orthonormalized().get_rotation_quaternion())

func _read(actor,clock,rise,walk,pitch):
	var t=fposmod(clock,6.4)
	var weight=(1.-.96*actor.turning)*(1.-.84*actor.gait_mix*actor.gait)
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
const ROLL=[Vector3(1.5745,.5442,1.9779),Vector3(.8285,1.39,-.626)]
var contact_orientations=[]
var cloth_delta=Vector4.ZERO

func _pose_load(actor,carry:Transform3D,lag:Vector3,close:bool):
	# Keep both wrists inside the reach of their own arm. A short return
	# toward the torso avoids the fully straight elbow on a sharp turn.
	for i in 2:
		var arm=sockets[i]
		var ray=carry*CUFF[i]-arm[0]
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
		var q=_reach(actor,i,carry*CUFF[i],.62+.15*actor.gait+.07*sin(actor.offset_time+i),.0)
		actor.rig.set_bone_pose_rotation(actor.bones[8+3*i],q.inverse()*pose*contact_orientations[i])
	# Pull the woven arch toward the same shoulder even when the hands dip.
	# The two sewn ends inherit the prop's full transform, independently.
	if close:
		var pin=Vector3(.11,.268,-.113)
		var offset=carry.affine_inverse()*pin-Vector3(.045,.204,.176)
		offset=offset.limit_length(.24)
		cloth_delta=Vector4(offset.x,offset.y,offset.z,clampf(-lag.x*.6+lag.y*.42,-.029,.029))
		model.set_instance_shader_parameter(&"webbing",cloth_delta)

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
		model.visible=handling
		if not handling and lean<.02: return
		var carry=Transform3D(Basis.from_euler(Vector3(.047+walk*.03,.061*walk,.028*rise)),
			Vector3(.013*walk,-.049+rise*.017,-.359))
		var turn=Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
		if station and lean>0.:
			var chest=actor.rig.global_transform*actor.rig.get_bone_global_pose(actor.bones[2])
			var endpoint=chest.affine_inverse()*station.global_transform*turn
			carry=endpoint if lean>.99999 else carry.interpolate_with(endpoint,lean)
			# Lift over the lip while bending, before the load descends.
			carry.origin.y+=.144*lean*(1.-lean)
		model.transform=carry*turn.affine_inverse()
		_support(actor,carry)
	elif kit=="timber":
		model.visible = handling
		if not handling and lean<.12: return
		var board = Transform3D(Basis.from_euler(Vector3(.012+lean*.286,(-.11+.076*walk)*(1.-lean),(.072+rise*.029)*(1.-lean))),
			Vector3(0.,-.121+rise*.019-.089*lean,-.347-.067*lean))
		if station and lean>0.:
			var chest = actor.rig.global_transform*actor.rig.get_bone_global_pose(actor.bones[2])
			var rest_pose = station.global_transform.rotated_local(Vector3.UP,PI)
			board=board.interpolate_with(chest.affine_inverse()*rest_pose,lean)
		model.transform = board
		for i in 2: _reach(actor,i,board*Vector3((i*2-1)*.243,.078,.103),.53,-.33)
	elif kit=="mallet":
		var t = clock*5.41+sin(clock*.924)*.54
		var strike = (cos(t)*.5+.5)*(1.-smoothstep(.6,.99,sin(clock*1.76)))
		var hand = Vector3(.199,-.126+strike*.279,-.381+.097*strike)
		var hold = Vector3(-.176,-.186,-.415+.011*sin(t+.42))
		var action = Basis.from_euler(Vector3(-PI*.5+strike*1.98,-.143,.024))
		if station:
			var chest = actor.rig.global_transform*actor.rig.get_bone_global_pose(actor.bones[2])
			var table = chest.affine_inverse()*station.global_transform
			hand = table*Vector3(.247,.977+strike*.264,.339+strike*.062)
			action = table.basis*action
			hold = table*Vector3(-.121,1.021,.142+.011*sin(t+.42))
		model.transform = Transform3D(action,hand)
		_reach(actor,1,hand+Vector3(.016,.065,.068),.8,-.11)
		_reach(actor,0,hold,.69,-.12)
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
		_pose_load(actor,carry,lag,close)
