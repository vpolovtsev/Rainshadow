extends "res://pipeline/cards/extract.gd"
# [FICTIONAL] Read the assembled architectural surfaces, then package the
# loose panels prepared by pieces.py. The standing meshes remain untouched.
const DIRECTORY="res://assets/structures/"
const CACHE="res://.work/cards/loose/"
const DIST=DIRECTORY+"loose/"
const OPEN=DIRECTORY+"open/"

func make():
	var packing=filter_ids.has("pack")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIST))
	if packing: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OPEN))
	var keys=[]
	for list in preload("res://code/hamlet/streets.gd").COLLECTIONS:
		for key in list:
			if not key in keys: keys.append(key)
	for i in 6: keys.append("station%d"%i)
	var trench="trench" in filter_ids
	if trench: keys=["station5"]
	for key in keys:
		var shell=load(DIRECTORY+key+".res")
		if packing:
			var result=_panel(key,shell,"res://.work/revetments/" if trench else CACHE)
			if result==OK and key not in ["station4","station5"]:
				result=_opening(key,shell)
			if result!=OK:
				push_error("Cannot pack "+key+" "+error_string(result))
				quit(1)
				return
		else:
			_start()
			_bind(shell,null,0,Transform3D.IDENTITY,"masonry")
			_save("loose/"+key)
	print("END ",keys.size()," shells")
	quit()

func _panel(key,source,folder=CACHE):
	var stream=FileAccess.open(folder+key+".panel",FileAccess.READ)
	if not stream: return ERR_FILE_CANT_OPEN
	var n=stream.get_32()
	var t=stream.get_32()
	var steps=stream.get_32()
	if n==0 or t==0 or steps<1 or stream.get_length()!=12+n*72+t*4: return ERR_FILE_CORRUPT
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=stream.get_buffer(n*12).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL]=stream.get_buffer(n*12).to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV]=stream.get_buffer(n*8).to_vector2_array()
	arrays[Mesh.ARRAY_TEX_UV2]=stream.get_buffer(n*8).to_vector2_array()
	arrays[Mesh.ARRAY_COLOR]=stream.get_buffer(n*16).to_color_array()
	arrays[Mesh.ARRAY_CUSTOM0]=stream.get_buffer(n*16).to_float32_array()
	arrays[Mesh.ARRAY_INDEX]=stream.get_buffer(t*4).to_int32_array()
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.set_meta("groups",steps)
	mesh.set_meta("standing_count",source.surface_get_array_len(0))
	print(key,"  ",steps," groups   ",n," vertices")
	return ResourceSaver.save(mesh,DIST+key+".res",ResourceSaver.FLAG_COMPRESS)

# [FICTIONAL] Opening variant includes the jagged edge, interior joists,
# material returns and the same plot and hinge metadata as the intact house.
func _opening(key,source):
	var file=FileAccess.open(CACHE+key+".opening",FileAccess.READ)
	if not file: return ERR_FILE_CANT_OPEN
	var n=file.get_32()
	var t=file.get_32()
	var count=file.get_32()
	var ribs=file.get_32()
	var walls=file.get_32()
	if n<=0 or t<=0 or count<48 or file.get_length()!=20+n*56+t*4: return ERR_FILE_CORRUPT
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=file.get_buffer(n*12).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL]=file.get_buffer(n*12).to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV]=file.get_buffer(n*8).to_vector2_array()
	arrays[Mesh.ARRAY_TEX_UV2]=file.get_buffer(n*8).to_vector2_array()
	arrays[Mesh.ARRAY_COLOR]=file.get_buffer(n*16).to_color_array()
	arrays[Mesh.ARRAY_INDEX]=file.get_buffer(t*4).to_int32_array()
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	for tag in [&"plot",&"hinge"]:
		if source.has_meta(tag): mesh.set_meta(tag,source.get_meta(tag))
	var record=JSON.parse_string(FileAccess.get_file_as_string(CACHE+key+".bays"))
	if not record is Dictionary or not record.get("rooms") is Array or not record.get("_notice","").begins_with("[FICTIONAL]"):
		return ERR_FILE_CORRUPT
	var plan=PackedStringArray()
	var fitted=0
	for room in record.rooms:
		if int(room.floor)*3+int(room.slot)!=plan.size() or room.role.is_empty(): return ERR_FILE_CORRUPT
		plan.append(room.role)
		fitted+=int(room.vertices)
	if plan.is_empty() or fitted!=int(record.vertices) or fitted>=n: return ERR_FILE_CORRUPT
	mesh.set_meta(&"rooms",plan)
	mesh.set_meta(&"room_vertices",fitted)
	mesh.set_meta(&"edge_vertices",count)
	mesh.set_meta(&"edge_beams",ribs)
	mesh.set_meta(&"edge_walls",walls)
	mesh.set_meta(&"notice","[FICTIONAL] Open room and cut surfaces")
	return ResourceSaver.save(mesh,OPEN+key+".res",ResourceSaver.FLAG_COMPRESS)
