extends RefCounted
# [FICTIONAL] The smoke, heat and colour controls are animated game art.
# Keep one immutable three-dimensional flow field across changes of map.
const Fire=preload("res://code/atmos/fire.gd")
const SPECKS=preload("res://code/atmos/cinders.gdshader")
const Cinders=preload("res://code/atmos/cinders.gd")
const RIPPLE=preload("res://code/atmos/thermal.gdshader")
const FAR=[0.,425.,536.]
const CAST=preload("res://code/atmos/column_shade.gdshader")
const BURN=preload("res://code/atmos/plume.gdshader")
const FIELD="res://assets/sky/turbulence.bin"
const SIZE=112
const ROW=SIZE*SIZE*4
const CAPACITY=8
static var breeze:ImageTexture3D
var volumes:Array[MeshInstance3D]=[]
var lamps:Array[OmniLight3D]=[]
var projections:Array[MeshInstance3D]=[]
var sparks:Array[MeshInstance3D]=[]
var streaks:Array[MeshInstance3D]=[]
var active=0
var ready=false
var last=0

static func open() -> bool:
	if breeze: return true
	var bytes=FileAccess.get_file_as_bytes(FIELD).decompress(ROW*SIZE,FileAccess.COMPRESSION_DEFLATE)
	if bytes.size()!=ROW*SIZE:
		push_error("Invalid smoke volume. Run pipeline/atmos/turbulence.py")
		return false
	var pages:Array[Image]=[]
	for iz in SIZE:
		pages.append(Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RGBA8,bytes.slice(iz*ROW,(iz+1)*ROW)))
	var atlas=ImageTexture3D.new()
	if atlas.create(Image.FORMAT_RGBA8,SIZE,SIZE,SIZE,false,pages)!=OK:
		push_error("Cannot load the smoke field")
		return false
	breeze=atlas
	return true

func _material(shader:Shader,priority:int) -> ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=shader
	mat.set_shader_parameter(&"turbulence",breeze)
	mat.render_priority=priority
	return mat

func _box(parent,mesh,mat,bounds:AABB,title:String) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.name=title
	part.mesh=mesh
	part.material_override=mat
	part.custom_aabb=bounds
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	part.hide()
	parent.add_child(part)
	return part

func bind(parent):
	if not open(): return
	var proxy=BoxMesh.new()
	proxy.size=Vector3.ONE
	# Bend the view of distant surfaces, shade them, then draw the
	# luminous plume. Separate sparks and ground dust follow the volume.
	var ripple=_material(RIPPLE,-6)
	var shelter=_material(CAST,-4)
	var shade=_material(BURN,0)
	var glints=_material(SPECKS,1)
	for i in CAPACITY:
		var body=_box(parent,proxy,shade,AABB(Vector3(-15.,-1.1,-15.),Vector3(48.,28.,40.)),"SmokeVolume%d"%i)
		projections.append(_box(body,proxy,shelter,AABB(Vector3(-232.,-7.5,-232.),Vector3(464.,33.,464.)),"VolumeShadow"))
		streaks.append(_box(body,proxy,ripple,AABB(Vector3(-3.4,-.68,-3.4),Vector3(9.,5.4,7.1)),"ThermalRipples"))
		sparks.append(_box(body,Cinders.ribbons(),glints,AABB(Vector3(-7.,-1.1,-7.),Vector3(19.,11.,17.)),"RisingCinders"))
		var bulb=OmniLight3D.new()
		bulb.name="Firelight"
		bulb.omni_attenuation=1.31
		bulb.light_color=Color("ff973e")
		bulb.light_size=.51
		bulb.light_specular=.69
		bulb.shadow_enabled=false
		body.add_child(bulb)
		volumes.append(body)
		lamps.append(bulb)
	ready=true

func clear():
	for i in last: volumes[i].hide()
	active=0
	last=0

func begin():
	active=0

func finish():
	for i in range(active,last): volumes[i].hide()
	last=active

func _pose(node:MeshInstance3D,profile:Vector4,strength:Vector4,wind:Vector2):
	node.set_instance_shader_parameter(&"plume",profile)
	node.set_instance_shader_parameter(&"fuel",strength)
	node.set_instance_shader_parameter(&"draft",wind)
	node.show()

func paint(s,now:float,eye:Vector3,tier:int,climate:int):
	s.blend=.0
	if not ready or tier<=0 or active>=CAPACITY: return
	var age=now-s.started
	var u=age/s.span
	if age<.0 or u>=1.: return
	var distance=eye.distance_to(s.point)
	# Preserve the lower cost projected trail when the angular size
	# is small, and bring it back for the last wisps after cooling.
	var reach=FAR[tier]
	var weight=(1.-smoothstep(.65*reach,reach,distance))*(1.-smoothstep(.72,.97,u))
	if weight<.002: return
	var body=volumes[active]
	var light=lamps[active]
	var seed_angle=Fire.phase(s)
	var wind=Fire.drift(seed_angle)
	var spread=1.+.113*sin(seed_angle*3.39)
	var heat=Fire.heat(age,u,climate)
	var soot=(1.-smoothstep(.212,1.,u))*smoothstep(.0,.54,age)
	# [FICTIONAL] Lift the front of the column and shear it into
	# the valley wind. A short preview releases less smoke.
	var ceiling=12.4 if s.preview else 24.8
	var height=minf(ceiling,2.46+age*4.26)
	var steps=(46. if tier==1 else 72.)-smoothstep(24.,85.,distance)*(22. if tier==1 else 34.)
	steps=lerpf(steps,13. if tier==1 else 18.,smoothstep(90.,224.,distance))
	if climate==2:
		soot*=.923
	body.position=s.point
	var profile=Vector4(age,seed_angle,spread,height)
	_pose(body,profile,Vector4(heat,soot,weight,steps),wind)
	# Screen distortion is local to the hot column. Let its influence
	# vanish before the middle-distance budget takes over.
	var ripple=streaks[active]
	var distortion=heat*weight*(1.-smoothstep(14.,35.,distance))
	if distortion>.026:
		_pose(ripple,profile,Vector4(heat,soot,distortion,steps),wind)
	else: ripple.hide()
	var glints=sparks[active]
	var grain=weight*(1.-smoothstep(43.,84.,distance))
	if heat*grain>.015:
		_pose(glints,profile,Vector4(heat,soot,grain,steps),wind)
	else: glints.hide()
	var patch=projections[active]
	var shelter=weight*(1.-smoothstep(87.,147.,distance))
	if shelter*soot>.009:
		_pose(patch,profile,Vector4(heat,soot,shelter,steps),wind)
	else: patch.hide()
	s.blend=weight
	var pulse=Fire.pulse(age,seed_angle)
	light.position=Vector3(cos(5.7*age+seed_angle)*.41,1.29+.23*pulse,.36*sin(age*4.8))
	light.light_energy=11.18*weight*heat*pulse
	light.omni_range=5.13+4.28*pulse*heat
	light.visible=light.light_energy>.026
	active+=1
