extends RefCounted
# [FICTIONAL] Game presentation only. The muzzle anchors an instantaneous
# snapshot. The gun, camera and chassis can move independently afterwards.
const Flash=preload("res://code/atmos/discharge.gdshader")
const Plume=preload("res://code/atmos/plume.gd")
const LIMIT=8
const LIFE=.111
var pieces=[]
var count=0
var shader:ShaderMaterial
var proxy:BoxMesh
var serial=0
var lifts=preload("res://code/atmos/liftoff.gd").new()
var residue=preload("res://code/atmos/residue.gd").new()

func bind(parent):
	if not Plume.open(): return
	proxy=BoxMesh.new()
	shader=ShaderMaterial.new()
	shader.shader=Flash
	shader.render_priority=1
	shader.set_shader_parameter(&"turbulence",Plume.breeze)
	residue.bind(parent,proxy,Plume.breeze)
	lifts.bind(parent,proxy,Plume.breeze)
	for i in LIMIT:
		var node=MeshInstance3D.new()
		node.name="Muzzle%d"%i
		node.mesh=proxy
		node.material_override=shader
		node.visible=false
		node.custom_aabb=AABB(Vector3(-2.8,-2.8,-3.6),Vector3(5.6,5.6,7.2))
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		var light=OmniLight3D.new()
		light.light_color=Color("ffb755")
		light.omni_range=9.5
		light.omni_attenuation=1.42
		light.light_volumetric_fog_energy=.16
		node.add_child(light)
		parent.add_child(node)
		pieces.append({node=node,light=light,birth=.0,take=.0,steps=16.,pale=false,small=false})

func clear():
	residue.clear()
	lifts.clear()
	for i in count: pieces[i].node.visible=false
	count=0

func ignite(at:Vector3,bearing:Vector3,detail:bool,long_gun=false,small=false) -> bool:
	if count>=pieces.size(): return false
	var item=pieces[count]
	count+=1
	serial+=1
	item.pale=long_gun
	item.small=small
	item.take=fposmod(serial*.62437,9.)
	item.birth=-1.
	item.steps=32. if detail else 18.
	# Scale the depth-correct proxy and the light together. The engine
	# still owns a rigid frame, so the camera lookup stays orthonormal.
	var scale=.114+.032*sin(serial*4.917) if small else 1.
	item.node.set_instance_shader_parameter(&"footprint",scale)
	item.light.omni_range=1.913 if small else 9.5
	item.node.global_transform=Transform3D(Basis.looking_at(bearing,Vector3.UP),at+bearing*(1.57*scale))
	item.node.visible=true
	_show(item,.076)
	return true

func _show(item,age:float):
	var energy=1.-smoothstep(.08,.99,age)
	# A pale glint at the lip, quickly lost in the two side jets.
	var glow=-.38*energy if item.pale else .27+1.62*energy
	if item.small: glow*=.717+.24*sin(item.take*5.7)
	item.node.set_instance_shader_parameter(&"burst",Vector4(age,item.take,item.steps,glow))
	item.light.light_energy=(1.764 if item.small else (7.3 if item.pale else 54.))*energy*energy

func draw(now:float,dt:float):
	if dt<=0.: return
	residue.draw(now,dt)
	lifts.draw(now,dt)
	for i in range(count-1,-1,-1):
		var item=pieces[i]
		# Never skip the first exposure at high playback speeds.
		if item.birth<0.: item.birth=now-minf(dt*.61,.024)
		var age=(now-item.birth)/(.051 if item.small else (.057 if item.pale else LIFE))
		if age>=1.:
			item.node.visible=false
			count-=1
			pieces[i]=pieces[count]
			pieces[count]=item
		else:
			_show(item,age)
