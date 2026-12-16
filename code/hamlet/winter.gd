extends RefCounted
# [FICTIONAL] Additional geometry rests on the same surveyed panel as its
# roof. Staging and both halves share the original sampled motion.
const CAP=preload("res://code/hamlet/snowcap.gdshader")
const FUTURE=1.e7
const DIRECTORY="res://assets/structures/winter/"
const KEYS=["adobe","birch","byre","chapel","estate","flats","lime","lodge","pine","plaza",
	"sand","shop","station0","station1","station2","station3","stone","timber","tin","town","works"]
var skin:ShaderMaterial
var profiles={}

static func read(key:String) -> ArrayMesh:
	var path=DIRECTORY+key+".bin"
	var src=FileAccess.get_file_as_bytes(path)
	if src.size()<24 or src.slice(0,4).get_string_from_ascii()!="ICE2":
		push_error("Missing snow mesh "+key)
		return null
	var n=src.decode_u32(4)
	var k=src.decode_u32(8)
	var middle=src.decode_u32(12)
	var distant=src.decode_u32(16)
	var length=src.decode_u32(20)
	if length!=n*88+(k+middle+distant)*4 or n<3 or k%3!=0 or middle%3!=0 or distant%3!=0 or \
			distant<3 or distant>=middle or middle>=k or length>8*1024*1024:
		push_error("Invalid snow counts "+key)
		return null
	var data=src.slice(24).decompress(length,FileAccess.COMPRESSION_DEFLATE)
	if data.size()!=length:
		push_error("Invalid snow data "+key)
		return null
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=data.slice(0,n*12).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL]=data.slice(n*12,n*24).to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV]=data.slice(n*24,n*32).to_vector2_array()
	arrays[Mesh.ARRAY_TEX_UV2]=data.slice(n*32,n*40).to_vector2_array()
	arrays[Mesh.ARRAY_COLOR]=data.slice(n*40,n*56).to_color_array()
	arrays[Mesh.ARRAY_CUSTOM0]=data.slice(n*56,n*72).to_float32_array()
	arrays[Mesh.ARRAY_CUSTOM1]=data.slice(n*72,n*88).to_float32_array()
	var near_end=n*88+k*4
	var mid_end=near_end+middle*4
	arrays[Mesh.ARRAY_INDEX]=data.slice(n*88,near_end).to_int32_array()
	# Both simpler draws reuse the same vertices and timing. All
	# silhouette edges still belong to the original structural split.
	var levels={.0145:data.slice(near_end,mid_end).to_int32_array(),
			.0395:data.slice(mid_end).to_int32_array()}
	var mesh=ArrayMesh.new()
	var flags=(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],levels,flags)
	mesh.set_meta(&"survey_indices", Vector3i(k,middle,distant))
	mesh.resource_name=key+" / Snow"
	# Keep a handful of spatially distinct release points. The height
	# and pivot come directly from the draw; impact never reads the GPU.
	var sites={}
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var block:PackedFloat32Array=arrays[Mesh.ARRAY_CUSTOM0]
	var limits:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	for j in range(0,n,7):
		if limits[j].y>.5: continue
		var point=points[j]
		var bin=Vector3i(roundi(point.x/3.1),int(limits[j].x),roundi(point.z/3.1))
		if sites.has(bin): continue
		sites[bin]=[point,Vector3(block[j*4],block[j*4+1],block[j*4+2]),int(block[j*4+3]),limits[j].x>.5,colors[j].a]
	mesh.set_meta(&"snow_sites",sites.values())
	return mesh

func bind(panels,terrain,weather:int,region:int):
	if weather!=3 and region!=4: return
	skin=ShaderMaterial.new()
	skin.shader=CAP
	skin.set_shader_parameter(&"movement",panels.material.get_shader_parameter(&"movement"))
	var dirt=terrain.get("_surface") if terrain else null
	if dirt:
		skin.set_shader_parameter(&"photos",dirt.get_shader_parameter(&"photos"))
		skin.set_shader_parameter(&"detail",dirt.get_shader_parameter(&"detail"))
	skin.set_shader_parameter(&"fall",1. if weather==3 else (.43 if weather==2 else .72))
	panels.released.connect(separate)

func place(source:MeshInstance3D,key:String):
	if not skin or key not in KEYS: return
	if not profiles.has(key): profiles[key]=read(key)
	if not profiles[key]: return
	var layer=MeshInstance3D.new()
	layer.name="SnowCap"
	layer.material_override=skin
	layer.mesh=profiles[key]
	# The ray pass already sees the roof and the moving structural
	# panels. Keep the thin skin out of the permanent masonry cache.
	layer.set_meta(&"shader_debris",true)
	layer.visibility_range_end=394.
	layer.visibility_range_end_margin=31.
	layer.extra_cull_margin=3.95
	layer.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	source.add_child(layer)
	layer.set_instance_shader_parameter(&"release_clock",Vector4(FUTURE,FUTURE,0.,1.))

func stage(source:MeshInstance3D,completed:float):
	if not skin: return
	var layer=source.get_node_or_null("SnowCap")
	if layer:
		var timing=layer.get_instance_shader_parameter(&"release_clock")
		timing.w=completed
		layer.set_instance_shader_parameter(&"release_clock",timing)

func repair(source:MeshInstance3D):
	if not skin: return
	var layer=source.get_node_or_null("SnowCap")
	if layer:
		var timing=layer.get_instance_shader_parameter(&"release_clock")
		layer.set_instance_shader_parameter(&"release_clock",Vector4(FUTURE,FUTURE,0.,timing.w))

func open_front(source:MeshInstance3D):
	if not skin: return
	var layer=source.get_node_or_null("SnowCap")
	if layer:
		var timing=layer.get_instance_shader_parameter(&"release_clock")
		if timing.x==FUTURE:
			timing.x=-100.
			layer.set_instance_shader_parameter(&"release_clock",timing)

func separate(batch,_frames:Image):
	var source=batch.node.get_parent()
	var layer=source.get_node_or_null("SnowCap")
	if not layer: return
	var timing=layer.get_instance_shader_parameter(&"release_clock")
	# Part 1 is the front. A second loss must leave the original fall
	# in flight rather than bringing the first half back to the ridge.
	if batch.part!=2: timing.x=batch.started
	elif timing.x==FUTURE: timing.x=-100.
	if batch.part!=1: timing.y=batch.started
	timing.z=batch.variant
	timing.w=batch.progress
	layer.set_instance_shader_parameter(&"release_clock",timing)
