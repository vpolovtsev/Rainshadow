extends RefCounted
# [FICTIONAL] Swap the intact flight mesh for UV-matched sections. Keep the
# original cabin node and any rotor pivots that were attached to that node.
const Hangar=preload("res://code/flight/hangar.gd")
const Wear=preload("res://code/aftermath.gd")
const Torn=preload("res://code/flight/torn.gdshader")
const KEYS=["Keel","Port","Starboard","Aft"]
const COPY=[&"strike0",&"strike1",&"strike2",&"strike3",&"fire_seed"]
var hull:MeshInstance3D
var section=[]
var samples=[]
var joints:PackedVector3Array
var broken=Vector3.ZERO
var mask=0
var path:String
var crease=Vector4.ZERO
var style:int
var level=.0
var scar=Vector4.ZERO
var ready=false
var loose=0


func request(root,kind:int,faction:int):
	hull=root.get_meta("surface_wear").shell
	style=faction
	path=Hangar.partitions(kind,style)
	Hangar._request(path)
	var data=load(path.trim_suffix("_parts.glb")+"_fit.tres")
	joints=data.get_meta(&"joints")
	for key in KEYS: samples.append(data.get_meta(key))
	return self


func open(air):
	if ready: return
	if air.jet: air.jet.transfer()
	var intact={}
	for i in hull.mesh.get_surface_count():
		var mat=hull.mesh.surface_get_material(i)
		var name=mat.resource_name.get_slice("_",1)
		intact[name]=hull.get_active_material(i)
	var wear={}
	for parameter in COPY:
		wear[parameter]=hull.get_instance_shader_parameter(parameter)
	var parts=Hangar._scene(path).instantiate()
	for i in KEYS.size():
		var piece=parts.find_child(KEYS[i],true,false)
		if not i:
			# Clear overrides before assigning a mesh with more surfaces.
			for j in hull.mesh.get_surface_count(): hull.set_surface_override_material(j,null)
			hull.mesh=piece.mesh
			piece=hull
		else:
			piece.owner=null
			piece.get_parent().remove_child(piece)
			hull.add_child(piece)
		piece.lod_bias=2.16
		piece.extra_cull_margin=.483
		for j in piece.mesh.get_surface_count():
			var key=piece.mesh.surface_get_material(j).resource_name.trim_prefix("lost_")
			if key.begins_with("rim"):
				if not Hangar.edges.has(key):
					var torn=ShaderMaterial.new()
					torn.shader=Torn
					Wear.bind_wear(torn)
					var axis=Vector3.ZERO
					axis[key.right(1).to_int()-1]=1.
					torn.set_shader_parameter(&"joint_mask",axis)
					Hangar.edges[key]=torn
				piece.set_surface_override_material(j,Hangar.edges[key])
			else:
				piece.set_surface_override_material(j,intact[key])
		for key in COPY:
			if wear[key]!=null: piece.set_instance_shader_parameter(key,wear[key])
		piece.set_instance_shader_parameter(&"loss",level)
		piece.set_instance_shader_parameter(&"pinched",crease)
		piece.set_instance_shader_parameter(&"hot_spot",scar)
		section.append(piece)
	parts.free()
	air.set_meta(&"changed_geometry",true)
	ready=true


func stain(value:float):
	if is_equal_approx(level,value): return
	level=value
	if not ready: hull.set_instance_shader_parameter(&"loss",value)
	for piece in section:
		piece.set_instance_shader_parameter(&"loss",value)


func hot(p:Vector3,amount:float):
	scar=Vector4(p.x,p.y,p.z,amount)
	if not ready: hull.set_instance_shader_parameter(&"hot_spot",scar)
	for i in section.size():
		if contains(i): section[i].set_instance_shader_parameter(&"hot_spot",scar)


func contains(i:int)->bool:
	return (mask&(1<<i))==0


func envelope():
	var all=PackedVector3Array()
	for i in samples.size():
		if contains(i): all.append_array(probes(i))
	return all


func probes(i:int):
	if crease==Vector4.ZERO: return samples[i]
	var all=samples[i].duplicate()
	var axis=Vector3(crease.x,crease.y,crease.z)
	for j in all.size():
		all[j]+=axis*(.872*maxf(.0,crease.w-all[j].dot(axis)))
	return all


func crush(n:Vector3,depth:float):
	if crease!=Vector4.ZERO: return
	var low=INF
	for p in samples[0]: low=minf(low,p.dot(n))
	crease=Vector4(n.x,n.y,n.z,low+depth)
	if not ready: hull.set_instance_shader_parameter(&"pinched",crease)
	for i in section.size():
		if contains(i): section[i].set_instance_shader_parameter(&"pinched",crease)


func release(air,i:int):
	open(air)
	var piece=section[i]
	mask|=1<<i
	loose+=1
	broken[i-1]=1.
	hull.set_instance_shader_parameter(&"exposed",broken)
	piece.set_instance_shader_parameter(&"exposed",broken)
	piece.reparent(air,true)
	piece.top_level=true
	if i==3 and air.rotary: air.fin.reparent(piece,true)
	air.set_meta(&"changed_geometry",true)
	return piece
