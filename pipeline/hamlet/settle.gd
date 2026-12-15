extends SceneTree
# [FICTIONAL] Offline piles made with the project's own rigid-body backend.
# The player loads one indexed surface and a small map of walking heights.
const WORK="res://.work/settle/"
const OUT="res://assets/structures/loose/"
var models={}

func _initialize(): call_deferred("exercise")

func point(value): return Vector3(value[0],value[1],value[2])

func bed(scene,geometry,at):
	var node=StaticBody3D.new()
	node.position=at
	var item=CollisionShape3D.new()
	item.shape=geometry
	node.add_child(item)
	scene.add_child(node)

func slope(scene,info):
	var points=PackedVector3Array()
	for p in info.bed: points.append(point(p))
	var faces=PackedVector3Array()
	for row in info.faces:
		for i in row: faces.append(points[int(i)])
	var shape=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(faces)
	bed(scene,shape,Vector3.ZERO)
	var ground=BoxShape3D.new()
	ground.size=Vector3(20.,.8,18.)
	bed(scene,ground,Vector3.DOWN*.441)
	if info.partial:
		var wall=BoxShape3D.new()
		wall.size=Vector3(12.,5.,.37)
		bed(scene,wall,Vector3(0.,2.4,.187))

func settle(key):
	var scene=Node3D.new()
	root.add_child(scene)
	var info=JSON.parse_string(FileAccess.get_file_as_string(WORK+key+".json"))
	slope(scene,info)
	var objects=info.objects
	var mix=PhysicsMaterial.new()
	mix.friction=.841
	mix.bounce=.035
	var items=[]
	for i in objects.size():
		# Pour the mixed material in batches. Sleeping bodies can wake if a
		# later beam or panel hits the mass beneath it.
		if i%18==0:
			for j in 7: await physics_frame
		var spec=objects[i]
		var node=RigidBody3D.new()
		node.physics_material_override=mix
		node.mass=spec.mass
		node.linear_damp=.35
		node.angular_damp=.78
		var v=spec.q
		node.quaternion=Quaternion(v[0],v[1],v[2],v[3]).normalized()
		node.position=point(spec.pos)
		var shape=ConvexPolygonShape3D.new()
		var data=PackedVector3Array()
		for p in spec.shape: data.append(point(p))
		shape.margin=.004
		shape.points=data
		var collider=CollisionShape3D.new()
		collider.shape=shape
		node.add_child(collider)
		scene.add_child(node)
		items.append(node)
	for i in 300: await physics_frame
	# A sliver balanced across two contact planes can keep rocking. Let
	# the final small contacts dissipate without changing the initial drop.
	for body in items:
		body.linear_damp=3.23
		body.angular_damp=4.1
	for i in 96: await physics_frame
	var awake=0
	var retained=0
	var output=[]
	for node in items:
		var p=node.position
		if not p.is_finite() or absf(p.x)>5.23 or p.y<-.15 or p.y>2.8 or absf(p.z)>4.21 or (info.partial and p.z>.12):
			output.append(null)
			continue
		var q=node.quaternion
		if node.linear_velocity.length()>.103: awake+=1
		retained+=1
		output.append([p.x,p.y,p.z,q.x,q.y,q.z,q.w])
	var file=FileAccess.open(WORK+key+".rest",FileAccess.WRITE)
	file.store_string(JSON.stringify(output,"",false,true))
	file.close()
	print(key," retained ",retained," of ",items.size(),"   moving ",awake)
	scene.queue_free()
	await process_frame
	await process_frame
	return retained>items.size()*.72 and awake<items.size()*.035

func package(key):
	var input=FileAccess.open(WORK+key+".mesh",FileAccess.READ)
	if not input: return false
	var n=input.get_32()
	var m=input.get_32()
	var k=input.get_32()
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=input.get_buffer(n*12).to_vector3_array()
	data[Mesh.ARRAY_NORMAL]=input.get_buffer(n*12).to_vector3_array()
	data[Mesh.ARRAY_TEX_UV]=input.get_buffer(n*8).to_vector2_array()
	data[Mesh.ARRAY_TEX_UV2]=input.get_buffer(n*8).to_vector2_array()
	data[Mesh.ARRAY_COLOR]=input.get_buffer(n*16).to_color_array()
	data[Mesh.ARRAY_CUSTOM0]=input.get_buffer(n*16).to_float32_array()
	data[Mesh.ARRAY_INDEX]=input.get_buffer(m*4).to_int32_array()
	var grade=input.get_buffer(65*53*4).to_float32_array()
	if input.get_position()!=input.get_length() or grade.size()!=65*53: return false
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.set_meta("grade",grade)
	mesh.set_meta("pieces",k)
	mesh.set_meta("shell",models[key][0])
	mesh.set_meta("partial",models[key][1])
	mesh.set_meta("notice","[FICTIONAL] Settled building geometry")
	print(key," packed ",n," vertices   ",m/3," triangles")
	return ResourceSaver.save(mesh,OUT+key+".res",ResourceSaver.FLAG_COMPRESS)==OK

func exercise():
	var args=OS.get_cmdline_user_args()
	var record=JSON.parse_string(FileAccess.get_file_as_string(WORK+"models.json"))
	if not record is Dictionary or not record.has("profiles") or record.profiles.size()!=43:
		push_error("Generate the per-building profiles with settle.py")
		quit(1)
		return
	models=record.profiles
	var fails=0
	for key in models:
		if not args.is_empty() and args[-1] in models and not key in args: continue
		if "pack" in args:
			if not package(key): fails+=1
		else:
			var ok=await settle(key)
			if not ok: fails+=1
	print("END failures=",fails)
	quit(fails)
