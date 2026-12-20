extends RefCounted
# [FICTIONAL] Shared game props, baked by pipeline/fieldwork.py.
const Fibres=preload("res://code/people/weave.gd")
static var cache = {}
static var finish: ShaderMaterial
# The same vertices and shades are used in the hands and in the wall.
const HANDOFF=[.78,.675]
static var seats: Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]

static var costume:ShaderMaterial

static func _paint(name:String,side=1024):
	var raw=FileAccess.get_file_as_bytes("res://assets/fieldwork/carry_"+name+".bin")
	var image=Image.create_from_data(side,side,false,Image.FORMAT_RGBA8,
		raw.decompress(side*side*4,FileAccess.COMPRESSION_DEFLATE))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func _fitted(result:ArrayMesh,data:Array,file:FileAccess):
	var signature=file.get_buffer(4).get_string_from_ascii()
	assert(signature=="LOD1")
	var length=file.get_32()
	var far=file.get_buffer(length*4).to_int32_array()
	var lod={.0028:far}
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],lod)
	result.set_meta("distant_indices",length)
	var vertices=data[Mesh.ARRAY_VERTEX]
	var uv=data[Mesh.ARRAY_TEX_UV]
	var coord=data[Mesh.ARRAY_TEX_UV2]
	for i in vertices.size():
		if uv[i].x!=6.: continue
		if coord[i].x==.0 or coord[i].x==1.:
			var pin=vertices[i]-Vector3(0.,uv[i].y,coord[i].y)
			result.set_meta("loop_a" if coord[i].x==.0 else "loop_b",pin)
	if not costume:
		costume=ShaderMaterial.new()
		costume.shader=preload("res://code/people/costume.gdshader")
		costume.set_shader_parameter("enamel",preload("res://assets/units/column/enamel.png"))
		costume.set_shader_parameter("weave",preload("res://assets/units/column/canvas.png"))
		costume.set_shader_parameter("thread",Fibres.pattern("twill"))
		costume.set_shader_parameter("grain",Fibres.linear_field("res://assets/fieldwork/sawn.bin",1024,512))
		costume.set_shader_parameter("dye",_paint("dye"))
		costume.set_shader_parameter("marks",_paint("marks",2048))
		costume.set_shader_parameter("finish",_paint("finish"))
	result.surface_set_material(0,costume)

static func _bundle(index:int) -> ArrayMesh:
	var data=mesh("parapet").surface_get_arrays(0)
	var times:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var keep=PackedInt32Array()
	var reindex=PackedInt32Array()
	reindex.resize(points.size())
	reindex.fill(-1)
	var low=Vector3.INF
	var high=-Vector3.INF
	for i in times.size():
		if absf(times[i].x-HANDOFF[index])>.00001: continue
		reindex[i]=keep.size()
		keep.append(i)
		low=low.min(points[i])
		high=high.max(points[i])
	assert(not keep.is_empty())
	var pivot=(low+high)*.5
	seats[index]=pivot
	var bag=[]
	bag.resize(Mesh.ARRAY_MAX)
	var indices=PackedInt32Array()
	for i in data[Mesh.ARRAY_INDEX]:
		if reindex[i]!=-1: indices.append(reindex[i])
	bag[Mesh.ARRAY_INDEX]=indices
	for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
		var subset=data[channel].slice(0,0)
		for i in keep:
			if channel==Mesh.ARRAY_VERTEX: subset.append(points[i]-pivot)
			elif channel==Mesh.ARRAY_TEX_UV2: subset.append(Vector2(0.,2.))
			else: subset.append(data[channel][i])
		bag[channel]=subset
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,bag)
	result.surface_set_material(0,finish)
	return result

static func mesh(name:String) -> ArrayMesh:
	if cache.has(name): return cache[name]
	if name in ["sack0","sack1"]:
		cache[name]=_bundle(int(name.right(1)))
		return cache[name]
	var file = FileAccess.open("res://assets/fieldwork/"+name+".bin",FileAccess.READ)
	var count = file.get_32()
	var indices = file.get_32()
	var data = []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = file.get_buffer(count*12).to_vector3_array()
	data[Mesh.ARRAY_NORMAL] = file.get_buffer(count*12).to_vector3_array()
	data[Mesh.ARRAY_TEX_UV] = file.get_buffer(count*8).to_vector2_array()
	data[Mesh.ARRAY_TEX_UV2] = file.get_buffer(count*8).to_vector2_array()
	data[Mesh.ARRAY_COLOR] = file.get_buffer(count*16).to_color_array()
	data[Mesh.ARRAY_INDEX] = file.get_buffer(indices*4).to_int32_array()
	var result = ArrayMesh.new()
	if name.begins_with("carry"):
		_fitted(result,data,file)
		cache[name]=result
		return result
	if name=="parapet" and file.get_position()<file.get_length():
		assert(file.get_buffer(4).get_string_from_ascii()=="LOD1")
		var far=file.get_buffer(file.get_32()*4).to_int32_array()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{.0041:far})
		result.set_meta(&"distant_indices",far.size())
	else:
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	if not finish:
		finish = ShaderMaterial.new()
		finish.shader = preload("res://code/fieldwork.gdshader")
		finish.set_shader_parameter("enamel",preload("res://assets/units/column/enamel.png"))
		finish.set_shader_parameter("thread",Fibres.pattern("twill"))
		finish.set_shader_parameter("hessian",Fibres.linear_field("res://assets/fieldwork/hessian.bin",1024,1024))
		finish.set_shader_parameter("sawn",Fibres.linear_field("res://assets/fieldwork/sawn.bin",1024,512))
		finish.set_shader_parameter("weave",preload("res://assets/units/column/canvas.png"))
		finish.set_shader_parameter("timber",preload("res://assets/structures/stone.dds"))
		finish.set_shader_parameter("rings",preload("res://assets/structures/relief.dds"))
	result.surface_set_material(0,finish)
	cache[name] = result
	return result

static func attach(parent:Node, model:String, cutoff=180.) -> MeshInstance3D:
	var piece = MeshInstance3D.new()
	piece.mesh = mesh(model)
	if model in ["sack0","sack1"]:
		# Keep each stitch in the same place when ownership passes to the wall.
		piece.set_instance_shader_parameter(&"cloth_pivot",seats[int(model.right(1))])
		piece.set_instance_shader_parameter(&"sacking",1.)
	if model=="parapet": piece.set_instance_shader_parameter(&"sacking",1.)
	piece.visibility_range_end = cutoff
	piece.visibility_range_end_margin = 8.
	piece.name = model
	parent.add_child(piece)
	return piece
