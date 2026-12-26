extends MultiMeshInstance3D
# [FICTIONAL] Procedural world, surface response and animation use authored game values.

const Rock = preload("res://code/terrain/shingle.gdshader")
const TOTAL = 9216
const PERIOD = 134.0
var _rock: ShaderMaterial


func setup(terrain, photos: Texture2DArray, rng: RandomNumberGenerator,yard:Vector2) -> void:
	_rock = ShaderMaterial.new()
	_rock.shader = Rock
	_rock.set_shader_parameter("photos", photos)
	_rock.set_shader_parameter("freight_yard",yard)
	terrain.bind_relief(_rock)
	terrain.ruts.attach(_rock)
	var bank = MultiMesh.new()
	bank.transform_format = MultiMesh.TRANSFORM_3D
	bank.use_custom_data = true
	bank.mesh = _stone(rng)
	bank.instance_count = TOTAL
	var cluster = Vector2.ZERO
	for i in TOTAL:
		if i % 8 == 0:
			cluster = Vector2(rng.randf(), rng.randf()) * PERIOD
		var center = cluster + Vector2(rng.randfn(), rng.randfn()) * 1.2
		var radius = rng.randf_range(0.015, 0.049) + pow(rng.randf(), 12.0) * 0.16
		var scale_xyz = Vector3(radius, radius * rng.randf_range(0.34, 0.89), radius * rng.randf_range(0.55, 1.27))
		var shape = Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(scale_xyz)
		bank.set_instance_transform(i, Transform3D(shape, Vector3(center.x, 0.0, center.y)))
		bank.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), radius, rng.randf()))
	multimesh = bank
	custom_aabb = AABB(Vector3(-1024, -20, -1024), Vector3(2048, 40, 2048))


func _stone(rng: RandomNumberGenerator) -> ArrayMesh:
	# Broken cleavage around a buried base and a flatter exposed cap.
	var points = PackedVector3Array()
	for i in 7:
		var a = TAU * float(i) / 7.0
		var dir = Vector3(cos(a), 0.0, sin(a))
		points.append(dir * rng.randf_range(0.88, 1.06) - Vector3.UP * 0.46)
		points.append(dir * rng.randf_range(0.63, 1.01) + Vector3.UP * rng.randf_range(0.30, 0.72))
	var apex = Vector3(0.12, 0.86, -0.29)
	var builder = SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a = 2 * i
		var b = 2 * ((i + 1) % 7)
		for pt in [points[a], points[b], points[b + 1], points[b + 1], points[a + 1], points[a], points[a + 1], points[b + 1], apex]:
			builder.add_vertex(pt)
	builder.generate_normals()
	builder.index()
	builder.set_material(_rock)
	return builder.commit()


func quality(level: int) -> void:
	multimesh.visible_instance_count = [2304, 6144, TOTAL][level]
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if level == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func update_view(eye: Vector3) -> void:
	visible = eye.y < 80.0
	if visible:
		_rock.set_shader_parameter("observer", eye)
