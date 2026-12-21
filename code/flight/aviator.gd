extends "res://code/column/occupant.gd"
# [FICTIONAL] Two independent CMU seated performances. The mocap supplies
# correlated upper-body gestures. Grip and pedal contact, seat positions,
# the way a head follows a turn, and the controls are game animation.
const AIR=preload("res://assets/units/people/aircrew.tres")
const Hose=preload("res://code/flight/hose.gd")
const JETS=preload("res://assets/units/flight/pilots.tres")
const PLACES=preload("res://assets/units/flight/tandem.tres")
# [FICTIONAL] Contacts in the rest frames of the eight actual gloves.
# Each point and rotation was fitted to palm vertices and triangle samples.
const PALMS=[
	[Vector3(-0.0232053,-0.0563548,-0.0416613),Vector3(0.0463506,-0.0616999,-0.0429146)],
	[Vector3(-0.0234392,-0.0556282,-0.0401871),Vector3(0.0481532,-0.0638873,-0.0429745)],
	[Vector3(-0.0226823,-0.0545330,-0.0414375),Vector3(0.0278514,-0.0599691,-0.0412686)],
	[Vector3(-0.0218054,-0.0583967,-0.0434342),Vector3(0.0264648,-0.0587486,-0.0475102)]
]
const FRAMES=[
	[Quaternion(0.3223294,-0.2716204,0.4315967,0.7975277),
	 Quaternion(0.5375662,0.3951641,-0.2332786,0.7074242)],
	[Quaternion(0.3205149,-0.2885306,0.4055827,0.8059299),
	 Quaternion(0.5135217,0.3984013,-0.2290568,0.7246412)],
	[Quaternion(0.3354466,-0.2810871,0.4190754,0.7955133),
	 Quaternion(0.3870494,0.2689350,-0.4424988,0.7629296)],
	[Quaternion(0.3586029,-0.2638783,0.4474460,0.7756057),
	 Quaternion(0.3272480,0.2513906,-0.4620093,0.7850216)]
]
const HELMET=preload("res://code/flight/kit.gdshader")
const SHIELD=preload("res://code/flight/visor.gdshader")
const ENTER=52.
const EXIT=63.
const BASES=[Vector3(.0,-.328,-.066),Vector3(.0,-.477,-.096)]
const HANDS=[Vector3(-.259,.151,-.245),Vector3(.069,.246,-.333)]
var seat_index:int
var oxygen:Hose
var hips:Vector3
var helmet:MeshInstance3D
var screen:MeshInstance3D
var straps:MeshInstance3D
var control=[]
var gaze_yaw=0.
var elbow=Vector2.ZERO
var boot_targets=[]
var pivots=[]


static func wardrobe(style:int,fixed=false):
	var garment="jetcrew" if fixed else "aviator"
	var scene=load("res://assets/units/flight/%s%d.glb"%[garment,style]).instantiate()
	var set={}
	for part:MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		set[part.name]=part.mesh
	scene.free()
	var finish=ShaderMaterial.new()
	finish.shader=HELMET
	finish.set_shader_parameter(&"canvas",People.Weave.pattern("canvas"))
	var shade=ShaderMaterial.new()
	shade.shader=SHIELD
	set.surface=finish
	set.lens=shade
	if fixed: set.rubber=Hose.tube()
	return set


func _mount(key:StringName):
	var socket=BoneAttachment3D.new()
	rig.add_child(socket)
	socket.bone_name=key
	return socket


func _place(parent:Node,inventory:Dictionary,part:StringName):
	var art=MeshInstance3D.new()
	art.name=part
	art.mesh=inventory[part]
	art.material_override=inventory.lens if part==&"Shield" else inventory.surface
	art.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	art.extra_cull_margin=.4
	art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(art)
	return art


func seat(number:int,style:int,index:int,inventory:Dictionary):
	seat_index=index
	name="Observer" if index else "Pilot"
	var fixed=inventory.has("rubber")
	var p:Vector4=(JETS if fixed else PLACES).get_meta("s%d%d"%[style,index])
	hips=Vector3(p.x,p.y,p.z)
	suit(number*2+index,{donor=80+style,faction=style,size_m=p.w,aviator=true},false,hips)
	body.visibility_range_end=.0
	tape=AIR.get_meta(&"observer" if index else &"pilot")
	phase+=3.81*index
	tempo*=.964 if index else 1.031
	var socket=_mount(&"Head")
	helmet=_place(socket,inventory,&"Crown")
	screen=_place(socket,inventory,&"Shield")
	screen.set_instance_shader_parameter(&"tint",(.734 if index else .816) if fixed else (.411 if index else .677))
	straps=_place(_mount(&"Chest"),inventory,&"Straps")
	straps.set_instance_shader_parameter(&"webbing",1.)
	control=[_place(self,inventory,&"Lever"),_place(self,inventory,&"Stick")]
	if fixed:
		oxygen=Hose.new()
		oxygen.fit(self,inventory.rubber)
	for i in 2:
		var side=-1. if i==0 else 1.
		var key="L" if i==0 else "R"
		var raise_knee=.108 if style==3 else (.082 if style==2 else .0)
		var boot=Vector3(side*.148,-.327+raise_knee,-.574+.057*index)
		var turn=Quaternion(Vector3.RIGHT,-.291)
		var joint=bones[key+"Hip"]
		var target=sockets[bones[&"Hips"]]+boot
		_chain(joint,target,Vector3(.147*side,.372,-.92),Quaternion.IDENTITY,turn)
		boot_targets.append(person.transform*target)
		var grasp=HANDS[i]
		if fixed and style==0 and i==1: grasp=Vector3(.281,.228,-.295)
		if index and i==1: grasp+=Vector3(.019,.003,.024)
		pivots.append(hips+(grasp+BASES[i])*size)


func _grip(i:int,lever:Basis,chest:Quaternion):
	var side=-1. if i==0 else 1.
	var centre:Vector3=pivots[i]-lever*BASES[i]*size
	control[i].transform=Transform3D(lever.scaled(Vector3.ONE*size),centre)
	grips[i]=centre
	var basis=lever*Basis(FRAMES[profile.faction][i].normalized())
	var offset=PALMS[profile.faction][i]*size
	var wrist=person.transform.affine_inverse()*(centre-basis*offset)
	var bend=Vector3(side*(.398+elbow[i]*.165),-.861,.271+elbow[i]*.14)
	var first=bones["LArm" if i==0 else "RArm"]
	misses[i]=_chain(first,wrist,bend,chest,basis.get_rotation_quaternion())*size


func advance(craft,clock:float):
	if clock==previous_clock: return
	previous_clock=clock
	var t=phase+clock
	sample(t)
	elbow=Vector2(waist.w,spine.w) if handed>.0 else Vector2(spine.w,waist.w)
	var pitch=clampf(craft.attitude.x,-.16,.16)
	var bank=clampf(craft.attitude.z,-.24,.24)
	var yaw=clampf(craft.turn,-.98,.98)
	var sway=clampf(-.154*bank-.056*craft.rate.z,-.057,.057)
	var forward=clampf(.104*pitch-.049*craft.rate.x,-.048,.048)
	var back=Quaternion.from_euler(Vector3(.026+forward*.497+waist.y,waist.x*handed,sway*.573+waist.z*handed))
	var shoulder=Quaternion.from_euler(Vector3(.027+forward+spine.y,spine.x*handed,sway+spine.z*handed))
	gaze_yaw=clampf(gaze.x*handed+yaw*(.25 if seat_index else .43),-.973,.973)
	var nod=gaze.y-.083+.051*gaze.w-.388*pitch
	if oxygen:
		# [FICTIONAL] Lead a bank with the eyes and head. The recorded
		# glance and counter-lean continue under the larger movement.
		var ahead=craft.jet.focus*.484+yaw*.13
		gaze_yaw=clampf(gaze_yaw+ahead,-.957,.957)
		nod+=clampf(.181*absf(ahead)+.036*absf(bank),.0,.113)
	var head=Quaternion.from_euler(Vector3(nod,gaze_yaw,gaze.z*handed-bank*.386))
	pose_spine(back,shoulder,head)
	# Both levers rotate about pivots in the floor. A separately phased
	# elbow shift remains visible without displacing the contact patches.
	var lift=.04*sin(t*.937)+.021*elbow.x+forward+.12*pitch
	var side=clampf(-.414*bank+.061*yaw+.019*sin(t*1.4)+.011*elbow.y,-.135,.135)
	var fore=clampf(.43*pitch+.021*sin(t*.941)+.019*elbow.y,-.109,.098)
	if oxygen:
		lift+=clampf((.67-craft.jet.power)*.161,-.081,.084)
		side=clampf(side+.124*craft.jet.demand.y,-.183,.183)
		fore=clampf(fore-.09*craft.jet.demand.x,-.163,.153)
		# Very small wrist cues at the side stick. A full centre-stick
		# sweep would push the pilot's knuckles into the side console.
		if profile.faction==0:
			fore*=.236
			side*=.209
		oxygen.route(self,t,craft.attitude.z)
	if seat_index:
		fore*=.41
		side*=.46
	_grip(0,Basis.from_euler(Vector3(lift,.07,.069)),shoulder)
	_grip(1,Basis.from_euler(Vector3(fore,-.07,side)),shoulder)


func bone(key:StringName):
	return person.transform*rig.get_bone_global_pose(bones[key])
