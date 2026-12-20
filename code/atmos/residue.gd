extends RefCounted
# [FICTIONAL] A small near-camera pool. Outside it we use the lower
# cost layers on the ordinary cloud atlas for the complete shot.
const Film=preload("res://code/atmos/overpressure.gdshader")
const Jet=preload("res://code/atmos/propellant.gdshader")
const LIMIT=4
const PERIOD=3.52
var banks=[]
var active=0
var mat=ShaderMaterial.new()
var smoke=ShaderMaterial.new()

func bind(parent,proxy,noise):
	smoke.shader=Jet
	smoke.set_shader_parameter(&"turbulence",noise)
	mat.shader=Film
	mat.set_shader_parameter(&"turbulence",noise)
	for i in LIMIT:
		var gas=MeshInstance3D.new()
		gas.name="Exhaust%d"%i
		gas.mesh=proxy
		gas.material_override=mat
		gas.visible=false
		gas.custom_aabb=AABB(Vector3(-17.,-6.,-19.),Vector3(34.,31.,34.))
		gas.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gas.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		parent.add_child(gas)
		banks.append({node=gas,birth=.0,take=.0,steps=20.,pale=false})

func clear():
	for i in active: banks[i].node.visible=false
	active=0

func emit(at:Vector3,bearing:Vector3,field,climate:int,region:int,detail:bool,serial:int,long_gun=false) -> bool:
	if active>=banks.size(): return false
	var item=banks[active]
	active+=1
	var node=item.node
	item.pale=long_gun
	node.material_override=smoke if long_gun else mat
	var axis=Basis.looking_at(Vector3(bearing.x,.0,bearing.z).normalized(),Vector3.UP)
	var p=Vector2(at.x,at.z)
	var floor_y=field.height(p)
	var x=Vector2(axis.x.x,axis.x.z)*3.
	var z=Vector2(axis.z.x,axis.z.z)*3.
	var dx=clampf((field.height(p+x)-field.height(p-x))/6.,-.26,.26)
	var dz=clampf((field.height(p+z)-field.height(p-z))/6.,-.26,.26)
	var height=clampf(at.y-floor_y,.06,10.5 if long_gun else 4.5)
	var dry=[.343,.241,.268,.86,.46][region]
	var fade=smoothstep(5.1,10.7,height) if long_gun else smoothstep(3.2,6.1,at.y-floor_y)
	dry*=(1.-.66*field.road(p))*(1.-fade)
	if climate==2: dry*=.193
	var dirt=Color(["c3b9ab","a99d8f","b5ada9","c6b29b","c8c2b6"][region]).srgb_to_linear()
	if climate==3: dirt=Color("ebf1fa").srgb_to_linear()
	var wind=axis.transposed()*Vector3(1.,.0,.32)
	item.take=fposmod(serial*.791,12.)
	item.birth=-1000.
	item.steps=36. if detail else 22.
	if long_gun: item.steps=44. if detail else 26.
	node.global_transform=Transform3D(axis,Vector3(at.x,floor_y,at.z))
	node.set_instance_shader_parameter(&"grade",Vector4(height,dx,dz,dry))
	node.set_instance_shader_parameter(&"ground",Vector4(dirt.r,dirt.g,dirt.b,1.))
	node.set_instance_shader_parameter(&"weather",Vector4(wind.x,wind.z,bearing.y,0.))
	node.set_instance_shader_parameter(&"pocket",Vector4(.031 if long_gun else .004,item.take,item.steps,1.))
	node.visible=true
	return true

func draw(now:float,dt:float):
	for i in range(active-1,-1,-1):
		var item=banks[i]
		if item.birth< -999.: item.birth=now-minf(dt*.61,.024)
		var t=now-item.birth+(.031 if item.pale else .0)
		if t>=(4.38 if item.pale else PERIOD):
			item.node.visible=false
			active-=1
			banks[i]=banks[active]
			banks[active]=item
		else:
			item.node.set_instance_shader_parameter(&"pocket",Vector4(t,item.take,item.steps,.0))
