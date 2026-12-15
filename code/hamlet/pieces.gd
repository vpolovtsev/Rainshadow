extends RefCounted
# [FICTIONAL] A single temporary draw for each collapse. These meshes never
# affect navigation, occupation, physical cover, visibility or the economy.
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
		material.set_shader_parameter("fractures",preload("res://assets/structures/fractures.dds"))
		material.set_shader_parameter("movement",ImageTexture.create_from_image(moves))
		material.set_shader_parameter("district_faces",preload("res://assets/structures/district.dds"))
		material.set_shader_parameter("pigments",preload("res://assets/structures/stone.dds"))
	prepared[key]=load(DIRECTORY+key+".res")
	if key not in ["station4","station5"]:
		openings[key]=load("res://assets/structures/open/"+key+".res")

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

func update(clock:float):
	for i in range(active.size()-1,-1,-1):
		var batch=active[i]
		if not is_instance_valid(batch.node):
			active.remove_at(i)
		elif clock>=batch.until:
			batch.node.queue_free()
			active.remove_at(i)
