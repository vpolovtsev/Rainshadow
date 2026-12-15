extends RefCounted
# [FICTIONAL] Procedural world, surface response and animation use authored game values.

const Verges = preload("res://code/growth/verge.gd")

# World scale XZ and Y, colonies per m², taper end, shadow, region abundance.
# Windblown swathes bridge out to the field texture. A dense low nap and
# isolated, genuinely curved blades and seed heads take over near the lens.
const LAYERS = [
	[0,"turf",1.27,1.39,21.6,43.,true,[1.4,1.09,.84,.13,.47]],
	[0,"pasture",1.09,.97,9.3,31.,false,[1.18,.84,.57,.065,.29]],
	[0,"stubble",1.36,1.53,10.2,8.,false,[1.2,.98,.86,.23,.61]],
	[0,"sward",1.2,1.37,1.78,8.,true,[1.35,1.12,.87,.15,.62]],
	[1,"hay",1.21,1.08,7.37,61.,false,[1.12,.71,.46,.39,.41]],
	[1,"oat",1.12,1.07,.96,11.,true,[1.13,.78,.54,.35,.51]],
	[1,"bent",1.15,1.32,1.45,8.,true,[1.3,1.11,.64,.32,.36]],
	[1,"spike",1.44,1.8,4.65,10.,false,[1.04,.7,.61,.28,.39]],
	[2,"nettle_far",1.55,1.22,.96,32.,false,[.87,1.18,.62,.06,.19]],
	[2,"nettle",1.41,1.22,.24,8.,false,[.87,1.18,.62,.06,.19]],
	[3,"daisy_far",1.43,1.65,.47,33.,false,[.48,.26,.34,.13,.12]],
	[3,"daisy",1.43,1.65,.22,10.,true,[.57,.24,.28,.16,.08]],
	[4,"lion_far",1.4,1.77,.62,27.,false,[.73,.35,.67,.16,.23]],
	[4,"lion",1.4,1.77,.067,8.,false,[.84,.5,.71,.16,.22]],
	[5,"fern_far",1.08,1.15,.27,35.,false,[.34,1.32,.16,0.,.24]],
	[5,"fern",1.15,1.12,.14,12.,true,[.38,1.37,.18,0.,.26]],
	[6,"scrub_far",1.24,1.18,.2,62.,false,[.25,.39,.15,1.17,.71]],
	[6,"scrub",1.1,1.04,.063,14.,true,[.26,.46,.14,1.29,.78]],
	[7,"flint",1.06,.85,.46,16.,true,[.64,.69,.55,1.49,1.35]],
	[1,"swathe",1.32,1.1,3.54,116.,false,[1.29,.93,.58,.13,.48]],
	[0,"blades",1.04,1.11,12.8,9.6,true,[1.28,1.19,.87,.003,.14]],
	[15,"litter",1.,1.,3.65,12.,false,[.88,1.23,.65,0.,.16]],
]

class Layer:
	var mat: ShaderMaterial
	var mm: MultiMesh
	var grid: Node3D
	var step: float
	var reach: float
	var extent: float
	var anchor = Vector2i(0x7fffffff,0x7fffffff)

	# A shallow folded lamina. The shader crops one of three scanned leaves
	# from canopy tile 10 and follows the road camber across its length.
	func _leaf() -> ArrayMesh:
		var sheet = SurfaceTool.new()
		sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in 4:
			for column in 3:
				var u = column*.5
				var v = row/3.
				var curl = absf(u-.5)*.011 + (v-.5)*(v-.5)*.037
				sheet.set_uv(Vector2(u,v))
				sheet.set_uv2(Vector2(10.,.69))
				sheet.set_normal(Vector3.UP)
				sheet.add_vertex(Vector3((u-.5)*.058,curl,(v-.5)*.142))
		for row in 3:
			for column in 2:
				var i = row*3+column
				for offset in [0,1,3,3,1,4]:
					sheet.add_index(i+offset)
		sheet.generate_tangents()
		return sheet.commit()

	func setup(host, spec: Array, region: int, rng: RandomNumberGenerator):
		step = 4.5 if spec[5] < 15. else (10. if spec[5] < 39. else 15.)
		if spec[5] > 90.: step = 28.
		if spec[1] == "litter": step = 9.
		mat = host.surface(spec[0])
		host.land.ruts.attach(mat)
		mat.set_shader_parameter("ground_cover",true)
		mat.set_shader_parameter("abundance",spec[7][region])
		mat.set_shader_parameter("swathe",spec[1] == "swathe")
		var regional=spec[1] == "wild"
		var bridge=spec[1] == "bridge"
		mat.set_shader_parameter("blades",regional or bridge or spec[1] == "blades")
		mat.set_shader_parameter("wild",regional)
		mat.set_shader_parameter("sprays",bridge)
		if bridge or regional: mat.set_shader_parameter("ribbons",Verges.leaves())
		if regional or bridge: step=5.4
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		if regional or bridge:
			mm.mesh = Verges.mesh(region,Verges.LOCAL if regional else Verges.COMMON)
		else:
			mm.mesh = _leaf() if spec[1] == "litter" else host.specimen(spec[1])
		mm.instance_count = ceili(step*step*spec[4])
		mat.set_shader_parameter("pitch",1./sqrt(spec[4]))
		var rise = 5. + step*.66
		var border = 1. + .5/sqrt(spec[4])
		mm.custom_aabb = AABB(Vector3(-step*.5-border,-rise,-step*.5-border),Vector3(step+2.*border,2.*rise,step+2.*border))
		# Shift each R2 sequence on the tile torus: the rare flower sites
		# shouldn't all coincide with the first few patches of meadow.
		var shift = Vector2(rng.randf(),rng.randf())
		for i in mm.instance_count:
			var p = Vector3(fposmod(shift.x+i*.754877666,1.)-.5,0.,fposmod(shift.y+i*.569840291,1.)-.5)*step
			var width = spec[2]*rng.randf_range(.8,1.25)
			var h = spec[3]*rng.randf_range(.72,1.29)
			var basis = Basis(Vector3.UP,TAU*rng.randf()).scaled_local(Vector3(width,h,width))
			mm.set_instance_transform(i,Transform3D(basis,p))
			mm.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),1.))
		grid = Node3D.new()
		host.add_child(grid)
		reach = spec[5]
		var radius = ceili(reach*1.2/step+.5)
		for z in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				var d = Vector2(x,z).length()*step-step*1.42
				if d > reach*1.2: continue
				var node = MultiMeshInstance3D.new()
				node.multimesh = mm
				node.position = Vector3(x*step,0.,z*step)
				node.material_override = mat
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if spec[6] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				grid.add_child(node)

	func quality(level: int):
		extent = reach*[.71,1.,1.20][level]
		mat.set_shader_parameter("reach",extent)
		mat.set_shader_parameter("transition",[.71,1.,1.20][level])
		mat.set_shader_parameter("recede",extent*.54)
		mm.visible_instance_count = ceili(mm.instance_count*[.54,.88,1.][level])
		var soft=mat.get_shader_parameter("sprays")
		for node in grid.get_children():
			if soft: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if level==2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visible = node.position.length() - 1.42*step <= extent

	func follow(p: Vector2, y: float, height: float):
		grid.visible = height < extent+6.
		if not grid.visible: return
		var key = Vector2i((p/step).round())
		if key != anchor:
			anchor = key
			grid.position = Vector3(key.x*step,y,key.y*step)

var layers: Array[Layer] = []

func setup(host, sim):
	var rng = RandomNumberGenerator.new()
	rng.seed = sim.cfg.seed ^ 0x2a4fe6
	var shape=Verges.POPULATIONS[sim.cfg.region]
	# The two new layers follow the old ones so their random streams
	# stay independent of the scans, the short turf and fallen leaves.
	var meadow=[
		[0,"bridge",1.,1.,3.66,15.4,true,[1.31,1.07,.95,.045,.49]],
		[0,"wild",shape[2],shape[3],shape[0],shape[1],true,[1.,1.39,1.34,1.22,1.24]]
	]
	for spec in LAYERS+meadow:
		if spec[7][sim.cfg.region] == 0.: continue
		var layer = Layer.new()
		layer.setup(host,spec,sim.cfg.region,rng)
		layers.append(layer)

func quality(level: int):
	for layer in layers:
		layer.quality(level)

func update(eye: Vector3, land):
	var p = Vector2(eye.x,eye.z)
	var y = land.height(p)
	for layer in layers:
		layer.follow(p,y,eye.y-y)
