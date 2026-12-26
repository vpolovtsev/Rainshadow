extends SceneTree
# [FICTIONAL] Read posed, assembled game geometry into a local studio scene.
# Offline only, including vehicle suspension, body skin and carried props.
const Match = preload("res://code/match.gd")
const Book = preload("res://code/book.gd")
const People = preload("res://code/people.gd")
const OUT = "res://.work/cards/"
var output
var parts
var cache = {}
var blobs = []
var filter_ids
var command=false
var folder=OUT

func _initialize():
	filter_ids = Array(OS.get_cmdline_user_args())
	command=filter_ids.has("--command")
	if command:
		filter_ids.erase("--command")
		folder=OUT+"command/"
	call_deferred("make")

func height(_p): return 0.

func _start():
	parts=[]
	cache={}
	blobs=[]

func _add(arr):
	var index=blobs.size()
	blobs.append(arr.to_byte_array())
	return index

func _matrix(t):
	var x = t.basis.x
	var y = t.basis.y
	var z = t.basis.z
	var d = t.origin
	return [x.x,x.y,x.z,y.x,y.y,y.z,z.x,z.y,z.z,d.x,d.y,d.z]

func _bind(mesh,node,idx,pose,category,texture="",tone=Color.WHITE,face=0):
	var id = str(mesh.get_instance_id())+"_"+str(idx)
	if not cache.has(id):
		var a = mesh.surface_get_arrays(idx)
		var data = {vertices=_add(a[Mesh.ARRAY_VERTEX]),type=category,texture=texture,tint=[tone.r,tone.g,tone.b],face=face}
		if a[Mesh.ARRAY_NORMAL]!=null: data.normal=_add(a[Mesh.ARRAY_NORMAL])
		if a[Mesh.ARRAY_INDEX]!=null: data.i=_add(a[Mesh.ARRAY_INDEX])
		if a[Mesh.ARRAY_TEX_UV]!=null: data.uv=_add(a[Mesh.ARRAY_TEX_UV])
		if a[Mesh.ARRAY_TEX_UV2]!=null: data.uv2=_add(a[Mesh.ARRAY_TEX_UV2])
		if a[Mesh.ARRAY_COLOR]!=null: data.c=_add(a[Mesh.ARRAY_COLOR])
		if category=="cloth" and a[Mesh.ARRAY_CUSTOM0]!=null: data.pattern=_add(a[Mesh.ARRAY_CUSTOM0])
		if node and node is MeshInstance3D and node.skin and a[Mesh.ARRAY_BONES]!=null:
			data.bones=_add(a[Mesh.ARRAY_BONES])
			data.weights=_add(a[Mesh.ARRAY_WEIGHTS])
		cache[id]=data
	var part = cache[id].duplicate()
	if category=="cloth":
		var dye=People.IRIS[face]
		part.iris=[dye.x,dye.y,dye.z]
	if node and node.has_meta(&"loose_index"):
		var pivot=mesh.get_meta(&"pivot")
		part.loose=node.get_meta(&"loose_index")
		part.pivot=[pivot.x,pivot.y,pivot.z]
	if category=="fieldwork" and node:
		var pivot=node.get_instance_shader_parameter(&"cloth_pivot")
		if pivot is Vector3: part.grain=[pivot.x,pivot.y,pivot.z]
		var delivery=node.get_instance_shader_parameter(&"handoff")
		if delivery!=null: part.handoff=delivery
	if part.has("bones"):
		var rig = node.get_node(node.skeleton)
		rig.force_update_all_bone_transforms()
		var xforms = []
		for j in node.skin.get_bind_count():
			var bone = node.skin.get_bind_bone(j)
			if bone<0: bone=rig.find_bone(node.skin.get_bind_name(j))
			xforms.append(_matrix(rig.get_bone_global_pose(bone)*node.skin.get_bind_pose(j)))
		part.bind=xforms
		pose=rig.global_transform
		part.face=face
	part.matrix=_matrix(pose)
	parts.append(part)

func _save(name):
	var manifest = []
	var file = FileAccess.open(folder+name+".raw",FileAccess.WRITE)
	for blob in blobs:
		manifest.append([file.get_position(),blob.size()])
		file.store_buffer(blob)
	file.close()
	file=FileAccess.open(folder+name+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify({arrays=manifest,parts=parts}))
	file.close()
	print(name,"   ",parts.size()," instances")

func _geometry(model,e):
	for node in model.find_children("*","MeshInstance3D",true,false):
		if not node.is_visible_in_tree() or not node.mesh or not node.mesh is ArrayMesh: continue
		# Articulated vehicles keep an undrawn full mesh as the damage frame.
		if node.layers==0: continue
		var mesh = node.mesh
		for i in mesh.get_surface_count():
			var mat = node.get_active_material(i)
			var group="paint"
			var texture=""
			var tint = Color.WHITE
			var face = 0
			if mat is ShaderMaterial:
				var shader = mat.shader.resource_path.get_file().get_basename()
				if shader in ["rotor_shadow","exposure","footprint","stripped"]: continue
				group = shader
				if shader=="cloth":
					texture = "assets/units/people/cloth_%d.png"%e.faction
					face = int(mat.get_shader_parameter("portrait"))
				elif shader=="instruments":
					texture="assets/units/flight/consoles.png"
				elif shader=="shutter":
					var paint=mat.get_shader_parameter("enamel")
					tint=Color(paint.x,paint.y,paint.z)
				elif shader=="shell": texture="assets/units/drones/finish.png"
				elif shader in ["enamel","laminate"]:
					var tex = mat.get_shader_parameter("film")
					if tex: texture=tex.resource_path.trim_prefix("res://")
				elif shader=="finish":
					if mat.get_shader_parameter("livery"):
						group="panel"
						face=mat.get_shader_parameter("livery")
						tint=Color(node.get_instance_shader_parameter(&"patina"),0.,0.)
					elif mat.get_shader_parameter("glass"): group="glazing"
					elif mat.get_shader_parameter("trim") or mat.get_shader_parameter("textile"): group="trim"
					else:
						var tex = mat.get_shader_parameter("base")
						if tex: texture=tex.resource_path.trim_prefix("res://")
						var coat=mat.get_shader_parameter("coat")
						if coat is Color: tint=coat.srgb_to_linear()
			elif mat is StandardMaterial3D:
				tint=mat.albedo_color.srgb_to_linear()
				if mat.albedo_texture: texture=mat.albedo_texture.resource_path.trim_prefix("res://")
			_bind(mesh,node,i,node.global_transform,group,texture,tint,face)
	if e.kind in [2,3,9]:
		for i in model.hubs.size():
			var rim=model.stations[i][0]
			_bind(rim.mesh,null,0,model.wheels.global_transform*model._hub_transform(model.hubs[i]),"tyre")
		if model.belts:
			var mm=model.belts.multimesh
			var mat = model.belts.material_override
			var contour = mat.get_shader_parameter("contour").get_image()
			var scale=mat.get_shader_parameter("scale_pad")
			for i in mm.instance_count:
				var offset = -model.half_width if i<mm.instance_count/2 else model.half_width
				var at = float(i%(mm.instance_count/2))*2./mm.instance_count
				var w=contour.get_width()
				var samples=at*w-.5
				var j=floori(samples)
				var v=contour.get_pixel(posmod(j,w),0).lerp(contour.get_pixel((j+1)%w,0),samples-j)
				var angle=atan2(-v.a,v.b)
				var t=Transform3D(Basis(Vector3.RIGHT,angle).scaled_local(Vector3(scale.x,1.,scale.y)),Vector3(offset,v.g,v.r))
				_bind(mm.mesh,null,0,model.belts.global_transform*t,"tyre")

# [FICTIONAL] A section through the live bank profile for the build
# palette. In play this soil belongs to the landscape, never the mesh.
func _sample_bank():
	var cut=preload("res://code/terrain/trench.gd")
	var tray=SurfaceTool.new()
	tray.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 57:
		for i in 129:
			var edge=i==0 or i==128 or j==0 or j==56
			var p=Vector2(i-64,j-28)*.0812
			var outer=smoothstep(1.49,2.15,absf(p.y))
			p.y+=outer*(.053*sin(p.x*4.7)+.086*cos(p.x*1.2)+.027*sin(p.x*29.))
			var stratum=cut.profile(p)
			var y=stratum.x+stratum.y*(.065*sin(p.x*77.)+.037*cos(p.y*49.))
			var tone=Color(.42,.416,.417) if edge else Color(.763,.74,.71)
			if not edge and absf(p.y)>1.55: tone=Color(.601,.721,.548)
			tray.set_color(tone)
			tray.set_uv(p*.636+Vector2(.0,.422 if edge else .0))
			tray.set_uv2(Vector2(7.,.0))
			tray.add_vertex(Vector3(p.x,-1.211 if edge else y,p.y))
			if i>0 and j>0:
				var k=i+j*129
				for n in [k-130,k-129,k,k-130,k,k-1]: tray.add_index(n)
	tray.generate_normals()
	_bind(tray.commit(),null,0,Transform3D.IDENTITY,"masonry")
	parts[-1].soil=true


func make():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	Book.configure()
	var match_state=Match.new()
	match_state.setup({faction=0,region=0,weather=1,light=1,seed=17091,players=2,ffa=false})
	var player=match_state.players[0]
	var foot=preload("res://code/people.gd").new()
	var fleet=preload("res://code/column.gd").new()
	var drone=preload("res://code/drones.gd").new()
	var flight=preload("res://code/flight.gd").new()
	var artists=[foot,foot,fleet,fleet,drone,drone,drone,flight,flight,fleet]
	for i in 9:
		var tag="site-%d"%i
		if not filter_ids.is_empty() and tag not in filter_ids: continue
		_start()
		var mesh=load("res://assets/structures/station%d.res"%i)
		_bind(mesh,null,0,Transform3D.IDENTITY,"masonry")
		if i==5: _sample_bank()
		_save(tag)
	for f in 4:
		player.faction=f
		for k in Book.CODES.size():
			var title="unit-%d-%d"%[f,k]
			if not filter_ids.is_empty() and title not in filter_ids: continue
			_start()
			var e=match_state.create(player,k,false,Vector2.ZERO,0.)
			e.id=f*103+k*13+23
			var artist=artists[e.kind]
			var model=artist.spawn(e)
			root.add_child(model)
			if e.kind<2:
				for j in model.members.size():
					var actor=model.members[j]
					# The close command portrait follows a single member.
					if j>=(1 if k==10 or command else 2):
						actor.visible=false
						continue
					actor.cycle=fposmod(.186+j*.35+k*.045,1.)
					var pose_time=14.33+.22*f-actor.offset_time if k==10 else 3.01
					if command:
						var heading=[-.22,.049,.18,-.087][f]
						actor.advance(Vector2.ZERO,heading,1.26 if k in [10,12] else 1.58,self,.032,pose_time,3.)
					else:
						actor.advance(Vector2(-.421+j*.853,-.186+j*.144),.195-j*.32,1.05 if k==10 else 1.71,self,.032,pose_time,5.)
			else:
				artist.pose(model,e,self,.032,3.,4.)
				# Show the rack above the cab at the small training size.
				if k==13:
					model.mount.pitch=.105
					model.mount.yaw=-.389
					model.mount.apply_pose()
				if k==14:
					model.mount.pitch=.278
					model.mount.apply_pose()
			await process_frame
			_geometry(model,e)
			_save(title)
			model.free()
	quit()
