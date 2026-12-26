extends RefCounted
# [FICTIONAL] A single temporary draw for each collapse. These meshes never
# affect navigation, occupation, physical cover, visibility or the economy.
const Solver=preload("res://code/hamlet/solver.gd")
const Graph=preload("res://code/sim/contacts.gd")
const Edges=preload("res://code/hamlet/seams.gd")
const SECTION=3
const DIRECTORY="res://assets/structures/loose/"
const Passage=preload("res://code/hamlet/passage.gd")
const Film=preload("res://code/hamlet/pieces.gdshader")
const ALL=0
const FRONT=1
const BACK=2
const COLUMNS=141
const LIFETIME=(COLUMNS-1)/50.
var material:ShaderMaterial
var moves:Image
var prepared={}
var openings={}
var active=[]
signal released(batch,film:Image)

func prime(key:String):
	if prepared.has(key): return
	if not material:
		var path=DIRECTORY+"motion.bin"
		var frames=FileAccess.get_file_as_bytes(path)
		assert(frames.size()==COLUMNS*1024*8)
		moves=Image.create_from_data(COLUMNS,1024,false,Image.FORMAT_RGBAH,frames)
		material=ShaderMaterial.new()
		material.shader=Film
		material.set_shader_parameter("dust_survey",preload("res://assets/structures/aggregate_color.dds"))
		material.set_shader_parameter("dust_relief",preload("res://assets/structures/aggregate_surface.dds"))
		material.set_shader_parameter("fractures",preload("res://assets/structures/fractures.dds"))
		material.set_shader_parameter("movement",ImageTexture.create_from_image(moves))
		material.set_shader_parameter("district_faces",preload("res://assets/structures/district.dds"))
		material.set_shader_parameter("pigments",preload("res://assets/structures/stone.dds"))
	prepared[key]=load(DIRECTORY+key+".res")
	if key not in ["station4","station5"]:
		openings[key]=load("res://assets/structures/open/"+key+".res")

# [FICTIONAL] Compile the loose surface, exposed edge and standing shaders
# on the same covered draw as the street chips. These instances belong to
# the camera for one frame and never enter the skyline or the street index.
func prepare(eye:Camera3D,stone:ShaderMaterial,field):
	var parent=Node3D.new()
	eye.add_child(parent)
	parent.position=Vector3(0.,-.56,-5.)
	parent.scale=Vector3.ONE*.23
	var loose=MeshInstance3D.new()
	var key="station2"
	loose.mesh=prepared[key]
	loose.material_override=material
	parent.add_child(loose)
	var shell=MeshInstance3D.new()
	shell.mesh=loose.mesh
	parent.add_child(shell)
	var graph=Graph.fetch(key)
	var live=PackedByteArray()
	var start=PackedFloat32Array()
	live.resize(graph.count)
	start.resize(graph.count)
	for i in graph.count: live[i]=int(graph.points[i].x>.12)
	var cut={key=key,remaining=live,hit=Vector3.ZERO,delay=start,strength=1.}
	standing(shell,cut,stone)
	var sample=preload("res://code/hamlet/deposit.gd").new(graph)
	sample.publish(loose,field,key,false)
	Edges.torn(loose,graph,field,.0,false)
	return parent

func release(source,clock:float,part:int,progress:float,opening:float,burn:float,coat=null):
	var key=source.mesh.resource_path.get_file().get_basename()
	if not prepared.has(key): return false
	var film=MeshInstance3D.new()
	film.mesh=prepared[key]
	film.material_override=material
	film.name="LoosePanels"
	film.extra_cull_margin=4.
	film.visibility_range_end=221.
	film.set_instance_shader_parameter("released",clock)
	film.set_instance_shader_parameter("part",part)
	film.set_instance_shader_parameter("completion",progress)
	film.set_instance_shader_parameter("opening",opening)
	var entry=maxf(Passage.open_at(source),source.get_meta(&"entry_snapshot",.0))
	if source.has_meta(&"entry_snapshot"): source.remove_meta(&"entry_snapshot")
	film.set_instance_shader_parameter("entry",entry)
	film.set_instance_shader_parameter("pivot",source.mesh.get_meta("hinge",Vector2.ZERO))
	film.set_instance_shader_parameter("burned",burn)
	var center=source.global_position
	var variant=posmod(roundi(center.x*2.87+center.z*1.37),32)
	film.set_instance_shader_parameter("variant",float(variant))
	if coat!=null: film.set_instance_shader_parameter("banner",coat)
	film.set_meta("loose_panels",true)
	source.add_child(film)
	active.append({node=film,entry=entry,part=part,key=key,variant=variant,progress=progress,started=clock,until=clock+LIFETIME})
	released.emit(active.back(),moves)
	return true

# [FICTIONAL] One independently solved set of moving pieces for each
# event. The standing mesh, the overlay and the finished pile share IDs.
static func pins(cut):
	var image=Image.create_from_data(cut.remaining.size(),1,false,Image.FORMAT_R8,cut.remaining)
	return ImageTexture.create_from_image(image)

func standing(source,cut,base_material):
	var key=cut.key
	var mesh=prepared[key]
	for tag in [&"plot",&"hinge",&"walk_half"]:
		if source.mesh.has_meta(tag) and not mesh.has_meta(tag): mesh.set_meta(tag,source.mesh.get_meta(tag))
	source.mesh=mesh
	var surface:ShaderMaterial=base_material.duplicate()
	surface.set_shader_parameter(&"sectional",true)
	surface.set_shader_parameter(&"opening_bias",Vector4(cut.hit.x,cut.hit.y,cut.hit.z,cut.strength))
	surface.set_shader_parameter(&"intact",pins(cut))
	source.material_override=surface
	source.set_meta(&"held_panels",cut.remaining)
	Edges.expose(source,cut)
	var wing=source.get_node_or_null("Exterior")
	if wing:
		wing.material_override=surface
		wing.set_meta(&"held_panels",cut.remaining)
		wing.set_instance_shader_parameter(&"distress",.4)
	if source.has_meta(&"pick_stage"):
		source.remove_meta(&"pick_stage")
		source.remove_meta(&"pick_surface")
	source.set_instance_shader_parameter(&"fall_time",-10.)

# The same movement and mask textures also drive the attached regional
# art. Individual fittings inherit the courses on which they were built.
static func _attached(parent,mesh):
	if parent.has_node("BrokenFittings"): return
	var node=MeshInstance3D.new()
	node.name="BrokenFittings"
	node.mesh=mesh
	node.material_override=parent.material_override
	node.extra_cull_margin=8.
	node.visibility_range_end=193.
	node.set_meta(&"shader_debris",true)
	parent.add_child(node)
	for key in [&"released",&"burned",&"completion"]:
		var val=parent.get_instance_shader_parameter(key)
		if val!=null: node.set_instance_shader_parameter(key,val)

func scatter(parent,source,cut,clock:float,footing,quiet:bool,progress=1.,opening=-1.,burn=.69,coat=null):
	prime(cut.key)
	var graph=Graph.fetch(cut.key)
	var pose=source.global_transform
	var start=clock if not quiet else clock-Solver.COLUMNS*.02
	if source.has_meta(&"pieces_pile"):
		var previous=source.get_meta(&"pieces_pile")
		if is_instance_valid(previous) and not previous.is_queued_for_deletion():
			var ledger=previous.get_meta(&"deposit")
			cut=ledger.unseat(cut,active,clock)
	var before=Time.get_ticks_usec()
	var request=Solver.sample(graph,cut,pose,footing,progress,clock)
	var ready=Time.get_ticks_usec()
	var motion=Solver.solve(graph,cut,request)
	var solved=Time.get_ticks_usec()
	var surface:ShaderMaterial=material.duplicate()
	surface.set_shader_parameter(&"physical",true)
	surface.set_shader_parameter(&"revetment",cut.key=="station5")
	if not quiet: surface.set_shader_parameter(&"movement",ImageTexture.create_from_image(motion))
	var film=MeshInstance3D.new()
	film.mesh=prepared[cut.key]
	film.material_override=surface
	film.name="LoosePanels"
	film.extra_cull_margin=6.25
	film.visibility_range_end=259.
	film.set_instance_shader_parameter(&"released",start)
	film.set_instance_shader_parameter(&"completion",progress)
	film.set_instance_shader_parameter(&"opening",opening)
	var entry=maxf(Passage.open_at(source),source.get_meta(&"entry_snapshot",.0))
	if source.has_meta(&"entry_snapshot"): source.remove_meta(&"entry_snapshot")
	film.set_instance_shader_parameter(&"entry",entry)
	film.set_instance_shader_parameter(&"pivot",source.mesh.get_meta(&"hinge",Vector2.ZERO))
	film.set_instance_shader_parameter(&"burned",burn)
	if coat!=null: film.set_instance_shader_parameter(&"banner",coat)
	film.set_meta(&"loose_panels",true)
	source.add_child(film)
	var batch={node=film,entry=entry,part=SECTION,key=cut.key,variant=int(cut.seed&31),
		progress=progress,started=start,until=start+(Solver.COLUMNS-1)*.02,
		graph=graph,cut=cut,motion=motion}
	if not quiet:
		active.append(batch)
		released.emit(batch,motion)
	var sent=Time.get_ticks_usec()
	var pile=footing.receive(parent,source,batch,surface,quiet)
	Edges.torn(pile,graph,footing.field,start,true)
	if not quiet: Edges.torn(film,graph,footing.field,start,false)
	batch.usec=[ready-before,solved-ready,sent-solved,Time.get_ticks_usec()-sent]
	var wing=source.get_node_or_null("Exterior")
	if wing:
		if not wing.mesh.has_meta(&"fitting"):
			wing.mesh=load("res://assets/structures/seams/"+wing.mesh.resource_path.get_file())
		_attached(pile,wing.mesh)
		if not quiet: _attached(film,wing.mesh)
	if quiet: film.free()
	return pile

func update(clock:float):
	for i in range(active.size()-1,-1,-1):
		var batch=active[i]
		if not is_instance_valid(batch.node):
			active.remove_at(i)
		elif clock>=batch.until:
			if batch.has("deposit"): batch.deposit.settle(batch)
			batch.node.queue_free()
			active.remove_at(i)
