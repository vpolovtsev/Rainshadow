extends Node3D
# [FICTIONAL] Procedural world, surface response and animation use authored game values.

const Book = preload("res://code/book.gd")
const Valley = preload("res://art/foothills.gdshader")
const Wood = preload("res://code/terrain/woodlot.gdshader")
const AREA = "res://assets/terrain/"
const GRADES = [.93,1.16,.68,1.27,1.48]
const TREES = [["lime",5.01],["alder",4.53],["fir",8.74],["spruce",7.68]]

func _plate(file:String, mips:bool) -> ImageTexture:
	var image = Image.create_from_data(2048,2048,false,Image.FORMAT_RGBA8,FileAccess.get_file_as_bytes(AREA+file))
	if mips: image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func setup(sim,ground,growth,soil):
	var region = sim.cfg.region
	var atlas = _plate("woodland.bin",true)
	var slope = _plate("spurs.bin",false)
	var snow = Book.weather(sim.cfg)==3
	var origin = sim.half + 50.
	var north = Vector2.RIGHT.rotated((int(sim.cfg.seed)%4)*PI*.5).round()
	var ridge = ShaderMaterial.new()
	ridge.shader = Valley
	ground.bind_relief(ridge)
	ridge.set_shader_parameter("valley",slope)
	var cloud=Image.create_from_data(1024,1024,false,Image.FORMAT_R8,FileAccess.get_file_as_bytes(AREA+"transmission.bin"))
	ridge.set_shader_parameter("bank",ImageTexture.create_from_image(cloud))
	ridge.set_shader_parameter("height_gain",GRADES[region])
	ridge.set_shader_parameter("north",north)
	ridge.set_shader_parameter("mosaic",atlas)
	ridge.set_shader_parameter("snowing",snow)
	soil.set_shader_parameter("forest_edge",origin)
	soil.set_shader_parameter("mosaic",atlas)
	var drape = PlaneMesh.new()
	drape.subdivide_depth = 299
	drape.subdivide_width = 563
	drape.material = ridge
	for i in 4:
		var node = MeshInstance3D.new()
		node.mesh = drape
		node.rotation.y = i * PI*.5
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-5750,-28,-5750),Vector3(11500,1820,4870))
		add_child(node)
	if region == 3: return
	_crest(growth,region,snow,north)
	var species = [2,3] if region == 4 else ([0,2,3] if region == 1 else [0,1,2])
	var shaders = {}
	for k in species:
		var mat = ShaderMaterial.new()
		mat.shader = Wood
		ground.bind_relief(mat)
		mat.set_shader_parameter("valley",slope)
		mat.set_shader_parameter("height_gain",GRADES[region])
		mat.set_shader_parameter("north",north)
		mat.set_shader_parameter("snowing",snow)
		mat.set_shader_parameter("forest_edge",origin)
		mat.set_shader_parameter("groves",growth.common.get_shader_parameter("groves"))
		mat.set_shader_parameter("meters",TREES[k][1])
		shaders[k] = mat
	var cells = FileAccess.open(AREA+"treeline.bin", FileAccess.READ)
	for j in range(-3,3):
		for i in range(-3,3):
			var count = cells.get_32()
			if count == 0: continue
			# Records are already in random spatial order. Stream disjoint
			# runs into mixed stands instead of 520 m squares of one species.
			var placed = 0
			for index in species.size():
				var k = species[index]
				var end = count
				if index == 0: end = roundi(count*(.29 if region==1 else .51))
				elif index == 1 and species.size()==3: end = roundi(count*(.71 if region==1 else .82))
				var total = end-placed
				if not total: continue
				placed = end
				var buffer = MultiMesh.new()
				buffer.transform_format = MultiMesh.TRANSFORM_3D
				buffer.use_custom_data = true
				buffer.mesh = growth.specimen(TREES[k][0]+"_far")
				buffer.instance_count = total
				buffer.buffer = cells.get_buffer(total*64).to_float32_array()
				buffer.custom_aabb = AABB(Vector3(i*520-20,-32,j*520-20),Vector3(560,390,560))
				var batch = MultiMeshInstance3D.new()
				batch.multimesh = buffer
				batch.material_override = shaders[k]
				batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(batch)

# [FICTIONAL] Each upright view is the first 4 by 4 patch in the far
# scan. Reuse the existing atlas, keeping the trunk and outside branches.
func _crest(growth,region:int,snow:bool,north:Vector2):
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://code/terrain/uplands.gdshader")
	for tree in TREES:
		var sample_mesh=growth.specimen(tree[0]+"_far")
		var uv=sample_mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		mat.set_shader_parameter(tree[0],uv[0])
	mat.set_shader_parameter(&"groves",growth.common.get_shader_parameter(&"groves"))
	mat.set_shader_parameter(&"height_gain",GRADES[region])
	mat.set_shader_parameter(&"region",region)
	mat.set_shader_parameter(&"snow",snow or region==4)
	var card=QuadMesh.new()
	var source=FileAccess.open(AREA+"uplands.bin",FileAccess.READ)
	var length=source.get_32()
	var deck=source.get_buffer(source.get_length()-4).decompress(length,FileAccess.COMPRESSION_DEFLATE)
	if deck.size()!=length:
		push_error("Incomplete upland data. Run pipeline/terrain/ridge.py")
		return
	var cursor=0
	for j in range(-5,5):
		for i in range(-5,5):
			var count=deck.decode_u32(cursor)
			cursor+=4
			if not count: continue
			var group=MultiMesh.new()
			group.transform_format=MultiMesh.TRANSFORM_3D
			group.use_custom_data=true
			group.mesh=card
			group.instance_count=count
			group.buffer=deck.slice(cursor,cursor+count*64).to_float32_array()
			cursor+=count*64
			group.custom_aabb=AABB(Vector3(i*1010.-18.,-32.,j*1010.-18.),Vector3(1046.,1270.,1046.))
			var post=MultiMeshInstance3D.new()
			post.multimesh=group
			post.material_override=mat
			post.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			post.rotation.y=-north.angle()
			add_child(post)
