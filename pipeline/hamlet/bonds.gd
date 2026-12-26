extends SceneTree
# [FICTIONAL] Add the contact graph index per vertex to the original
# assembled art. Run after the glazing pass. Never change the intact shell.
const Graph=preload("res://code/sim/contacts.gd")
const PATH="res://assets/structures/loose/"
const CHANNELS=[Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,
	Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]

func _initialize():
	if "trench" in OS.get_cmdline_user_args():
		quit(0 if augment("station5") else 1)
		return
	var done=0
	for file in DirAccess.get_files_at(Graph.PATH):
		if not file.ends_with(".bin"): continue
		var key=file.get_basename()
		if not augment(key):
			push_error("Could not bind panels for "+key)
			quit(1)
			return
		done+=1
	print("Bound ",done," structural graphs")
	quit(0 if done==23 else 1)

func augment(key:String) -> bool:
	var graph=Graph.fetch(key)
	var path=PATH+key+".res"
	var src:ArrayMesh=load(path)
	var data=src.surface_get_arrays(0)
	if src.get_surface_count()!=1 or src.get_meta(&"groups")!=graph.count: return false
	var pose:PackedFloat32Array=data[Mesh.ARRAY_CUSTOM0]
	var identity=PackedFloat32Array()
	identity.resize(pose.size()/4)
	var covered={}
	var prev=Vector3.INF
	var address=-1
	for i in identity.size():
		var p=Vector3(pose[i*4],pose[i*4+1],pose[i*4+2])
		if p!=prev:
			address=graph.location.get(p,-1)
			if address<0: return false
			covered[address]=true
			prev=p
		identity[i]=address
	if covered.size()!=graph.count: return false
	data[Mesh.ARRAY_CUSTOM2]=identity
	var mesh=ArrayMesh.new()
	var flags=(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(
		Mesh.ARRAY_CUSTOM_RGBA8_UNORM<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)|(
		Mesh.ARRAY_CUSTOM_R_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},flags)
	for tag in src.get_meta_list(): mesh.set_meta(tag,src.get_meta(tag))
	# Index and position streams are separate from attribute data in
	# Godot. Preserve the imported octahedral normal bits verbatim.
	var old=src.get("_surfaces")
	var fresh=mesh.get("_surfaces")
	if old and fresh and old[0].vertex_data.size()==fresh[0].vertex_data.size():
		fresh[0].vertex_data=old[0].vertex_data
		mesh.clear_surfaces()
		mesh.set("_surfaces",fresh)
	mesh.set_meta(&"support_graph","[FICTIONAL] "+key)
	if ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)!=OK: return false
	var check=ResourceLoader.load(path,"ArrayMesh",ResourceLoader.CACHE_MODE_IGNORE)
	var back=check.surface_get_arrays(0)
	for channel in CHANNELS:
		if data[channel]!=back[channel]:
			printerr(key," changed channel ",channel)
			return false
	print(key," active panels ",covered.size()," bonds ",graph.bonds," depth ",graph.level[graph.order[graph.count-1]])
	return back[Mesh.ARRAY_CUSTOM2]==identity
