extends SceneTree
# [FICTIONAL] Pack a lit alcove and its angular exposure sheet as one
# on-demand object. No vertices or color data come from reference photos.
const ROOT="res://.work/rooms43/"

func _pack(k:int):
	var input=FileAccess.open(ROOT+"objects/room%d.meshdata"%k,FileAccess.READ)
	if not input: return false
	var n=input.get_32()
	var count=input.get_32()
	var width=input.get_32()
	if n<1000 or count<3000 or count%3 or width!=1024: return false
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=input.get_buffer(n*12).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL]=input.get_buffer(n*12).to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV]=input.get_buffer(n*8).to_vector2_array()
	arrays[Mesh.ARRAY_TEX_UV2]=input.get_buffer(n*8).to_vector2_array()
	arrays[Mesh.ARRAY_COLOR]=input.get_buffer(n*16).to_color_array()
	arrays[Mesh.ARRAY_INDEX]=input.get_buffer(count*4).to_int32_array()
	var raw=input.get_buffer(width*width*4)
	if input.get_position()!=input.get_length(): return false
	input.close()
	var map=Image.create_from_data(width,width,false,Image.FORMAT_RGBA8,raw)
	if map.generate_mipmaps()!=OK or map.compress(Image.COMPRESS_BPTC)!=OK: return false
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.set_meta(&"notice","[FICTIONAL] Original room, window light, lamp and soft contact shading")
	mesh.set_meta(&"lighting",map)
	mesh.set_meta(&"lamp",Vector3(.41,1.816,1.428) if k>=2 else Vector3(-.686,1.284,1.606))
	mesh.set_meta(&"style",k)
	var path=ROOT+"staged/room%d.res"%k
	if ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)!=OK: return false
	var verify=load(path)
	var check=verify.surface_get_arrays(0)
	for stream in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
		if arrays[stream]!=check[stream]: return false
	var image=verify.get_meta(&"lighting").duplicate()
	if image.decompress()!=OK: return false
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	var data=image.get_data()
	var delta=Vector3.ZERO
	var samples=0
	for j in range(0,raw.size(),4):
		if not raw[j+3]: continue
		for i in 3: delta[i]+=abs(raw[j+i]-data[j+i])
		samples+=1
	if samples<width*width*.75: return false
	delta/=samples
	print(k,"  ",count/3," triangles, ",samples," lit samples, mean byte errors ",delta)
	return delta[delta.max_axis_index()]<3.2

func _paper():
	var raw=Image.load_from_file(ROOT+"stationery.png")
	if not raw or raw.get_size()!=Vector2i(1024,1024): return false
	raw.convert(Image.FORMAT_RGBA8)
	if raw.generate_mipmaps()!=OK or raw.compress(Image.COMPRESS_BPTC)!=OK: return false
	var path=ROOT+"staged/stationery.res"
	raw.set_meta(&"notice","[FICTIONAL] Original office stationery for the interior sets")
	if ResourceSaver.save(raw,path,ResourceSaver.FLAG_COMPRESS)!=OK: return false
	var stored=load(path)
	return stored.get_data()==raw.get_data() and stored.get_mipmap_count()==10

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT+"staged"))
	if not _paper():
		quit(1)
		return
	for k in 4:
		if not _pack(k):
			print("FAIL room ",k)
			quit(1)
			return
	print("PASS packed 4 room sets")
	quit(0)
