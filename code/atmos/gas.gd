extends RefCounted
# [FICTIONAL] Separate from the ignition so the thin wake can continue
# to rise after the shooter moves, goes indoors or leaves the match.
const Styles=preload("res://code/atmos/signatures.gd")
const LIMIT=18
var material=ShaderMaterial.new()
var banks=[]
var active=0
var serial=0


func bind(parent,proxy,noise):
	material.shader=preload("res://code/atmos/gas.gdshader")
	material.set_shader_parameter(&"turbulence",noise)
	for i in LIMIT:
		var node=MeshInstance3D.new()
		node.mesh=proxy
		node.name="MuzzleSmoke%d"%i
		node.material_override=material
		node.visible=false
		node.custom_aabb=AABB(Vector3(-3.,-2.,-4.81),Vector3(6.,6.,7.))
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		parent.add_child(node)
		banks.append({node=node,phase=.0,scale=1.,birth=.0,span=1.,steps=22.})


func clear():
	for i in active: banks[i].node.hide()
	active=0


func emit(at:Vector3,axis:Vector3,style:int,detail:bool,weather:int):
	if active>=banks.size(): return false
	var cloud=banks[active]
	active+=1
	serial+=1
	var spin=serial*3.737+at.z*1.75+at.x*.419
	var heading=Styles.frame(axis)
	var world_up=heading.transposed()*Vector3.UP
	var wind=heading.transposed()*Vector3(.417,.0,.13)
	var flow=wind*(.721+.319*sin(spin))+Vector3(.176*cos(spin),.034*sin(spin*.816),.0)
	var size=Styles.SMALL[style][5]
	cloud.scale=size*(1.+.159*sin(spin*2.95))
	cloud.phase=fposmod(spin,14.873)
	cloud.span=(1.141+.141*cos(spin*1.575))*sqrt(size)
	cloud.steps=28. if detail else 18.
	cloud.birth=-1.
	var weight=(.272+.107*sin(spin*2.783))*(.817 if weather==2 else 1.)*sqrt(size)
	# Secondary eddies detach at different points along the exposed
	# portion of the puff. The hot flash itself stays on the muzzle.
	var drift=heading*Vector3(.018*cos(spin),.011*sin(spin),-.024-.013*sin(spin*4.))
	var node=cloud.node
	node.global_transform=Transform3D(heading,at+drift*size)
	node.set_instance_shader_parameter(&"flow",Vector4(flow.x,flow.y,flow.z,weight))
	node.set_instance_shader_parameter(&"up",world_up)
	node.set_instance_shader_parameter(&"cue",Vector4(.019,cloud.phase,cloud.scale,cloud.steps))
	node.show()
	return true


func draw(now:float,dt:float):
	for i in range(active-1,-1,-1):
		var cloud=banks[i]
		if cloud.birth<.0: cloud.birth=now-minf(dt*.64,.027)
		var age=(now-cloud.birth)/cloud.span
		if age>=1.:
			cloud.node.hide()
			active-=1
			banks[i]=banks[active]
			banks[active]=cloud
		else:
			cloud.node.set_instance_shader_parameter(&"cue",Vector4(age,cloud.phase,cloud.scale,cloud.steps))
