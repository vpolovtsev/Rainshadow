extends RefCounted
# [FICTIONAL] Poses, appearance, damage and motion use authored game behavior.

# Ground marks use baked barycentric points on visible painted panels. Air
# views sample exterior vertices except for painted Sandbox contacts.
# Placement is cosmetic and independent of
# the formation-level damage calculation.
var _samples = {}
static var _coating:ImageTexture

# [FICTIONAL] Start one surface per body design in Sandbox. A worker
# builds a private tree from the cooked positions. It never needs a node,
# a renderer readback or the original mesh. Field exit drains each task.
class PaintSurface:
	const PATH="res://assets/units/column/shaped/paint.bin"
	var tree:TriangleMesh
	var joints=[]
	var cuts=[]
	var packed_body=PackedByteArray()
	var whole_size=0
	var job=-1

	func build(key:int):
		if key<0 or key>=160: return
		var data=FileAccess.open(PATH,FileAccess.READ)
		if not data or not data.get_line().ends_with(" Paint surfaces V1"): return
		data.seek(64+key*12)
		var offset=data.get_32()
		var length=data.get_32()
		var size=data.get_32()
		if size<=0 or size%36!=0 or size>32*1024*1024 or length<=0: return
		if offset<1984 or offset+length>data.get_length(): return
		var result=TriangleMesh.new()
		data.seek(offset)
		var packed=data.get_buffer(length)
		data.close()
		var faces=packed.decompress(size,FileAccess.COMPRESSION_ZSTD)
		if faces.size()!=size: return
		if not cuts.is_empty():
			# The cooked file follows the original surface order. Reuse its
			# packed bytes if the full bind-pose tree is ever explicitly requested.
			var chunks=[]
			for cut in cuts:
				while chunks.size()<=cut.x: chunks.append(PackedByteArray())
			var start=0
			for cut in cuts:
				chunks[cut.x].append_array(faces.slice(start,start+cut.y))
				start+=cut.y
			if start==size:
				for chunk in chunks:
					var part=TriangleMesh.new()
					if not part.create_from_faces(chunk.to_vector3_array()):
						joints.clear()
						break
					joints.append(part)
				if joints.size()==chunks.size():
					whole_size=size
					packed_body=packed
					return
		if result.create_from_faces(faces.to_vector3_array()): tree=result

	func whole():
		if not tree and not packed_body.is_empty():
			var complete=TriangleMesh.new()
			var faces=packed_body.decompress(whole_size,FileAccess.COMPRESSION_ZSTD)
			if complete.create_from_faces(faces.to_vector3_array()): tree=complete
			packed_body.clear()
		return tree

	func join():
		if job>=0:
			WorkerThreadPool.wait_for_task_completion(job)
			job=-1

var surfaces={}
var air_surfaces={}

func prepare(mesh:Mesh,key:int):
	if surfaces.has(mesh): return
	var batch=PaintSurface.new()
	if preload("res://code/column/traverse.gd").POINTS.has(key) or preload("res://code/column/launcher.gd").RACKS.has(key):
		for i in mesh.get_surface_count():
			var name=mesh.surface_get_material(i).resource_name
			var group=preload("res://code/column/traverse.gd").Design.section(name)
			batch.cuts.append(Vector2i(group,12*mesh.surface_get_array_index_len(i)))
	batch.job=WorkerThreadPool.add_task(batch.build.bind(key),false,"Sandbox paint")
	surfaces[mesh]=batch

func surface(mesh:Mesh) -> TriangleMesh:
	if surfaces.has(mesh):
		var batch=surfaces[mesh]
		batch.join()
		if batch.whole(): return batch.tree
	return mesh.generate_triangle_mesh()

func section(mesh:Mesh,mount,index:int) -> TriangleMesh:
	if surfaces.has(mesh):
		var batch=surfaces[mesh]
		batch.join()
		if batch.joints.size()==mount.parts.size(): return batch.joints[index]
	return mount.design.sources[index].generate_triangle_mesh()

# [FICTIONAL] Only an aircraft under the pointer needs a triangle tree.
# All liveries of one mesh in the field share a single tree.
func air_surface(mesh:Mesh) -> TriangleMesh:
	if not air_surfaces.has(mesh): air_surfaces[mesh]=mesh.generate_triangle_mesh()
	return air_surfaces[mesh]


func close():
	air_surfaces.clear()
	for batch in surfaces.values(): batch.join()
	surfaces.clear()

func pin(root,serial:int,at:Vector3,style:int,group=-1):
	if not at.is_finite() or serial<0: return
	var paint=root.get_meta(&"pinned_paint",{})
	# The first pair stays. The last two slots alternate thereafter.
	if serial>=4:
		for key in paint.keys():
			if key>=2 and key<serial-1: paint.erase(key)
	paint[serial]=Vector4(at.x,at.y,at.z,[.357,.56,.642][style])
	root.set_meta(&"pinned_paint",paint)
	if group>=0:
		var attached=root.get_meta(&"strike_groups",{})
		for key in attached.keys():
			if not paint.has(key): attached.erase(key)
		attached[serial]=group
		root.set_meta(&"strike_groups",attached)


# [FICTIONAL] All instances share this packed linear mask and mip chain.
# Use source-space coordinates so movement, tilt and pose leave it attached.
static func bind_wear(material:ShaderMaterial):
	if not _coating:
		var bytes=FileAccess.get_file_as_bytes("res://assets/units/column/wear.bin")
		assert(bytes.size()==1024*1024*4)
		var image=Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,bytes)
		image.generate_mipmaps()
		_coating=ImageTexture.create_from_image(image)
	material.set_shader_parameter("wear_fields",_coating)

const PREVIEW_HEALTH=[1.,.77,.47,.18,0.]
const FINISHES = ["res://code/column/finish.gdshader","res://code/flight/enamel.gdshader","res://code/drones/shell.gdshader"]

func _points(mesh:Mesh) -> PackedVector3Array:
	if _samples.has(mesh): return _samples[mesh]
	var candidates = PackedVector3Array()
	for i in mesh.get_surface_count():
		var points = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		var step = maxi(1,points.size()/640)
		for j in range(0,points.size(),step):
			candidates.append(points[j])
	_samples[mesh] = candidates
	return candidates

func _shell(root, e):
	if not e.air: return root.body
	var result
	var largest = -1.
	for part in root.find_children("*","MeshInstance3D",true,false):
		if not part.mesh: continue
		for i in part.mesh.get_surface_count():
			var mat = part.get_active_material(i)
			if mat is ShaderMaterial and mat.shader.resource_path in FINISHES:
				var size = part.mesh.get_aabb().size.length()
				if size > largest:
					largest = size
					result = part
	return result

# [FICTIONAL] Four cosmetic patches fit the shared shader. Keep the first
# pair, then cycle the last two. Each hit keeps its own body-space location
# even when a skipped frame or a change in visibility hides earlier impacts.
func _patch(root,e,pts,span,serial):
	var rng=RandomNumberGenerator.new()
	rng.seed=e.id*431+e.kind*109+serial*98251
	var point=pts[rng.randi_range(0,pts.size()-1)]
	if not e.air:
		var side=1. if (e.id+serial)%2 else -1.
		var goal=Vector3(side*root.half_width*1.25,rng.randf_range(1.12,1.94),rng.randf_range(-2.2,2.2))
		var best=INF
		for candidate in pts:
			var d=candidate.distance_squared_to(goal)
			if d<best:
				point=candidate
				best=d
	var radius=(span*.062 if e.air else .59)*rng.randf_range(.86,1.27)
	return Vector4(point.x,point.y,point.z,radius)

func apply(root,e,dead=false,study_mark=Vector4.ZERO):
	var strikes=e.get("strikes",0)
	if not dead and strikes==0 and e.hp>=e.max_hp: return
	var state=root.get_meta("surface_wear",{})
	if state.is_empty():
		var shell=_shell(root,e)
		if not shell: return
		var samples=_points(shell.mesh) if e.air else root.panels.sites
		if samples.is_empty(): return
		state={shell=shell,source=shell.mesh,samples=samples,serials=[-1,-1,-1,-1],marks=[null,null,null,null],groups=PackedInt32Array([-1,-1,-1,-1])}
		root.set_meta("surface_wear",state)
		shell.set_instance_shader_parameter("fire_seed",fposmod(e.id*7.719+e.kind*3.391,30.))
	# Keep small scuffs after restoration. Only a wreck receives the final sag.
	var loss=1. if dead else clampf(1.-e.hp/e.max_hp,.001,.99)
	var shell=state.shell
	state.loss=loss
	shell.set_instance_shader_parameter("loss",loss)
	var total=maxi(4 if dead else 1,strikes)
	var latest=0
	var attached=root.get_meta(&"strike_groups",{})
	var groups=state.groups
	var paint=root.get_meta(&"pinned_paint",{})
	# A wreck can add filler patches. Keep the last authored contact.
	var latest_serial=total-1 if paint.is_empty() else maxi(0,strikes-1)
	for i in mini(total,4):
		var serial=i if i<2 else i+2*((total-1-i)/2)
		if state.serials[i]!=serial:
			state.serials[i]=serial
			# [FICTIONAL] A close-up in F4 can place one cosmetic mark
			# on the glass in frame. Ordinary game calls have no override.
			groups[i]=attached.get(serial,-1)
			if paint.has(serial):
				state.marks[i]=paint[serial]
			elif serial==total-1 and study_mark.w>0.:
				state.marks[i]=study_mark
			else:
				state.marks[i]=_patch(root,e,state.samples,state.source.get_aabb().size.length(),serial)
				if not e.air and root.mount:
					var p=state.marks[i]
					groups[i]=root.panels.attachment(Vector3(p.x,p.y,p.z))
		var mark:Vector4=state.marks[i]
		mark.w*=.85+.8*loss
		shell.set_instance_shader_parameter("strike%d"%i,mark)
		if serial==latest_serial: latest=i
	var last=state.marks[latest]
	state.local=Vector3(last.x,last.y,last.z)
	state.group=groups[latest]
	if e.air and e.kind==7 and root.jet:
		state.flight=root.jet
		root.jet.wear()
	root.set_meta("last_hit",root.to_local(contact(root)))
	if not e.air:
		if not state.get("requested",false) and (not dead or not root.sheet):
			state.requested=true
			root.panels.request(root)
		if root.mount: root.mount.sync_paint(groups)
		root.wear_fittings()
		if root.lamps: root.lamps.wear(shell)
		if root.wipers:
			for key in [&"loss",&"strike0",&"strike1",&"strike2",&"strike3",&"fire_seed",&"cab_axis"]:
				var value=shell.get_instance_shader_parameter(key)
				if value!=null: root.wipers.set_instance_shader_parameter(key,value)
		var burnout=smoothstep(.47,1.,loss)
		if not root.belts and not dead:
			burnout*=.71
			root.wheel_loss=burnout
			# A low scuff from regular play can catch one wheel. The viewer
			# and Sandbox use their own exact model-space contacts.
			if paint.is_empty() and study_mark.w==.0 and strikes>0 and state.get("scuffed",-1)!=strikes:
				state.scuffed=strikes
				_rubber(root,state.local,loss)
		root.wheels.set_instance_shader_parameter("burnout",burnout)
		for end in root.terminals: end.set_instance_shader_parameter("burnout",burnout)
		if root.belts: root.belts.set_instance_shader_parameter("burnout",burnout)

static func _rubber(root,point:Vector3,loss:float):
	var local=root.body.transform*point
	var closest=.0
	var chosen=-1
	var phase=.0
	for i in root.hubs.size():
		var q=root._hub_transform(root.hubs[i]).affine_inverse()*local
		var d=absf(Vector2(q.y,q.z).length()-.89)+.34*absf(q.x-.37)
		if d<.72 and (chosen<0 or d<closest):
			chosen=i
			closest=d
			phase=atan2(q.z,q.y)/TAU
	if chosen>=0: root.scuff_tyre(chosen,phase,.19+.57*loss)

static func contact(root) -> Vector3:
	if root.has_meta("surface_wear"):
		var state=root.get_meta("surface_wear")
		if state.get("group",-1)>=0:
			if state.has("flight"):
				if not state.flight.separated: return state.flight.parts[state.group].to_global(state.local)
			else: return root.mount.parts[state.group].to_global(state.local)
		return state.shell.to_global(state.local)
	return root.to_global(Vector3.UP*1.26)

func wreck(root,e):
	apply(root,e,true)
	if not e.air:
		# Leave the carriage free to follow the ground under each axle.
		var prior=root.body.transform
		root.body.rotation=Vector3(.04*sin(e.id*3.18),.086*sin(e.id*5.37),.095*cos(e.id*1.6))
		root.body.position.y=-.087
		# A tracked hull remains bolted to its two rows of wheels.
		# A large independent yaw would pull an entire skirt through
		# the return run. The suspension still sets the bed and grade.
		if root.belts:
			root.body.rotation*=Vector3(.178,.039,.073)
			root.body.position.y=-.018
		root.retire(prior)
	else:
		if e.kind == 8:
			root.retired=true
			root.vacate()
			root.main.hide()
			root.tail.hide()
		elif e.kind < 7:
			for image in root._images: image.hide()
		root.get_child(0).position.y = 0.
