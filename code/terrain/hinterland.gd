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
	var slope = _plate("catchment.bin",false)
	var snow = Book.weather(sim.cfg)==3
	var origin = sim.half + 50.
	var north = Vector2.RIGHT.rotated((int(sim.cfg.seed)%4)*PI*.5).round()
	var ridge = ShaderMaterial.new()
	ridge.shader = Valley
	ground.bind_relief(ridge)
	ridge.set_shader_parameter("valley",slope)
	ridge.set_shader_parameter("height_gain",GRADES[region])
	ridge.set_shader_parameter("north",north)
	ridge.set_shader_parameter("mosaic",atlas)
	ridge.set_shader_parameter("snowing",snow)
	soil.set_shader_parameter("forest_edge",origin)
	soil.set_shader_parameter("mosaic",atlas)
	var drape = PlaneMesh.new()
	drape.subdivide_depth = 136
	drape.subdivide_width = 229
	drape.material = ridge
	for i in 4:
		var node = MeshInstance3D.new()
		node.mesh = drape
		node.rotation.y = i * PI*.5
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-5750,-28,-5750),Vector3(11500,1820,4870))
		add_child(node)
	if region == 3: return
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
