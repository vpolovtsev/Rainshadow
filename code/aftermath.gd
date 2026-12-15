extends RefCounted
# [FICTIONAL] Poses, appearance, damage and motion use authored game behavior.

# Ground marks use baked barycentric points on visible painted panels. Air
# views sample exterior vertices. Placement is cosmetic and independent of
# the formation-level damage calculation.
var _samples = {}
static var _coating:ImageTexture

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
		state={shell=shell,source=shell.mesh,samples=samples,serials=[-1,-1,-1,-1],marks=[null,null,null,null]}
		root.set_meta("surface_wear",state)
		shell.set_instance_shader_parameter("fire_seed",fposmod(e.id*7.719+e.kind*3.391,30.))
	# Keep small scuffs after restoration. Only a wreck receives the final sag.
	var loss=1. if dead else clampf(1.-e.hp/e.max_hp,.001,.99)
	var shell=state.shell
	state.loss=loss
	shell.set_instance_shader_parameter("loss",loss)
	var total=maxi(4 if dead else 1,strikes)
	var latest=0
	for i in mini(total,4):
		var serial=i if i<2 else i+2*((total-1-i)/2)
		if state.serials[i]!=serial:
			state.serials[i]=serial
			# [FICTIONAL] A close-up in F4 can place one cosmetic mark
			# on the glass in frame. Ordinary game calls have no override.
			if serial==total-1 and study_mark.w>0.:
				state.marks[i]=study_mark
			else:
				state.marks[i]=_patch(root,e,state.samples,state.source.get_aabb().size.length(),serial)
		var mark:Vector4=state.marks[i]
		mark.w*=.85+.8*loss
		shell.set_instance_shader_parameter("strike%d"%i,mark)
		if serial==total-1: latest=i
	var last=state.marks[latest]
	state.local=Vector3(last.x,last.y,last.z)
	root.set_meta("last_hit",root.to_local(shell.to_global(state.local)))
	if not e.air:
		if not state.get("requested",false) and (not dead or not root.sheet):
			state.requested=true
			root.panels.request(root)
		if root.lamps: root.lamps.wear(shell)
		if root.wipers:
			for key in [&"loss",&"strike0",&"strike1",&"strike2",&"strike3",&"fire_seed",&"cab_axis"]:
				var value=shell.get_instance_shader_parameter(key)
				if value!=null: root.wipers.set_instance_shader_parameter(key,value)
		var burnout=smoothstep(.47,1.,loss)
		root.wheels.set_instance_shader_parameter("burnout",burnout)
		if root.belts: root.belts.set_instance_shader_parameter("burnout",burnout)

static func contact(root) -> Vector3:
	if root.has_meta("surface_wear"):
		var state=root.get_meta("surface_wear")
		return state.shell.to_global(state.local)
	return root.to_global(Vector3.UP*1.26)

func wreck(root,e):
	apply(root,e,true)
	if not e.air:
		# Leave the carriage free to follow the ground under each axle.
		root.body.rotation=Vector3(.04*sin(e.id*3.18),.086*sin(e.id*5.37),.095*cos(e.id*1.6))
		root.body.position.y=-.087
		root.retire()
	else:
		if e.kind == 8:
			root.main.hide()
			root.tail.hide()
		elif e.kind < 7:
			for image in root._images: image.hide()
		root.get_child(0).position.y = 0.
