extends CompositorEffect
# [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

const Field = preload("res://code/rays/scene.gd")
const Structure = preload("res://code/rays/structure.gd")
const Transport = preload("res://code/rays/transport.gd")
const DIRECTIONS = preload("res://art/directions.png")

signal unavailable

# Secondary hits must see the opaque HDR image, not survey colours or
# translucent particles. Apply the result after the last colour resolve.
class Resolve extends CompositorEffect:
	var source
	func _init(trace):
		source = trace
		enabled = false
		effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
		access_resolved_color = true
	func _render_callback(_type:int, data:RenderData):
		source.resolve(data.get_render_scene_buffers())

var supported = false
var capable = false
var dispatched = 0
var active_count = 0
var _field:Field
var _rd:RenderingDevice
var _tree:Structure
var _shader:Array[RID] = []
var _pipeline:Array[RID] = []
var _point:RID
var _slots:Array[RDUniform] = []
var _inputs:Array[RDUniform] = []
var _bound:Array[RID] = []
var _params = PackedByteArray()
var _samples = 0
var _shadows = false

func _init():
	enabled = false
	effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
	access_resolved_color = true
	access_resolved_depth = true
	needs_normal_roughness = true
	_rd = RenderingServer.get_rendering_device()
	if not _rd: return
	supported = _rd.has_feature(RenderingDevice.SUPPORTS_RAY_QUERY) and _rd.has_feature(RenderingDevice.SUPPORTS_BUFFER_DEVICE_ADDRESS)
	capable = supported
	if supported: RenderingServer.call_on_render_thread(_compile)

func _failed():
	capable = false
	_release_field()
	_restore.call_deferred()

func _restore():
	clear_field()
	unavailable.emit()

func _compile():
	for stage in [Transport.TRACE,Transport.RESOLVE]:
		var source = RDShaderSource.new()
		source.source_compute = stage
		var code = _rd.shader_compile_spirv_from_source(source)
		if not code.compile_error_compute.is_empty():
			push_error(code.compile_error_compute)
			_failed()
			return
		var shader = _rd.shader_create_from_spirv(code,"Rainshadow / "+("transport" if _shader.is_empty() else "irradiance"))
		_shader.append(shader)
		var pipeline = _rd.compute_pipeline_create(shader)
		if not pipeline.is_valid():
			_failed()
			return
		_pipeline.append(pipeline)
	_point = _rd.sampler_create(RDSamplerState.new())
	_params.resize(112)
	for kind in [RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,
		RenderingDevice.UNIFORM_TYPE_IMAGE,RenderingDevice.UNIFORM_TYPE_IMAGE,
		RenderingDevice.UNIFORM_TYPE_ACCELERATION_STRUCTURE,RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,
		RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE]:
		var slot = RDUniform.new()
		slot.binding = _slots.size()
		slot.uniform_type = kind
		_slots.append(slot)
		_bound.append(RID())
		if slot.binding<4: _inputs.append(slot)
	_bind(6,RenderingServer.texture_get_rd_texture(DIRECTIONS.get_rid()))

func configure(gfx:Dictionary):
	var use_rays = gfx.quality>0 and capable
	_samples = [0,1,3][gfx.bounce] if use_rays else 0
	_shadows = use_rays and gfx.sun_rays
	if not _shadows and _samples==0: clear_field()

func clear_field():
	enabled = false
	if _field:
		_field = null
		RenderingServer.call_on_render_thread(_release_field)

func _release_field():
	active_count = 0
	if _tree:
		_tree.release(_rd)
		_tree = null

func present(game, sun:DirectionalLight3D, ambient:Color):
	if not capable or (_samples==0 and not _shadows): return
	var cam:Camera3D = game.camera
	var metres = cam.global_position.distance_to(cam.optical_axis)
	var coverage = 1.-smoothstep(149.,223.,metres)
	if coverage<=0.:
		enabled = false
		return
	if not _field: _field = Field.new()
	_field.gather(game,_samples>0)
	var energy = sun.light_color.srgb_to_linear()*(sun.light_energy/PI)
	var radius = deg_to_rad(sun.light_angular_distance*.5) if _shadows else -1.
	RenderingServer.call_on_render_thread(_prepare.bind(_field.additions,_field.retired,_field.instances,
		cam.near,cam.near/cam.far,sun.global_basis.z,radius,energy,coverage,ambient,_samples))
	enabled = not _field.instances.is_empty()

func _put(offset:int, v:Vector3, w:float):
	_params.encode_float(offset,v.x)
	_params.encode_float(offset+4,v.y)
	_params.encode_float(offset+8,v.z)
	_params.encode_float(offset+12,w)

func _prepare(additions:Array, retired:Array, instances:Array, front:float, ratio:float, sun:Vector3,
		radius:float, energy:Color, coverage:float, ambient:Color, samples:int):
	if not capable: return
	if not _tree: _tree = Structure.new()
	if not _tree.update(_rd,additions,retired,instances):
		push_error("Unable to build the ray query scene")
		_failed()
		return
	active_count = instances.size()
	_params.encode_float(56,front)
	_params.encode_float(60,ratio)
	_put(64,sun,radius)
	_put(80,Vector3(energy.r,energy.g,energy.b),coverage)
	_put(96,Vector3(ambient.r,ambient.g,ambient.b),samples)

func _bind(slot:int, resource:RID):
	if _bound[slot]==resource: return
	_bound[slot] = resource
	var value = _slots[slot]
	value.clear_ids()
	if value.uniform_type==RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE: value.add_id(_point)
	value.add_id(resource)

func _render_callback(_type:int, data:RenderData):
	if active_count==0: return
	var buffers:RenderSceneBuffersRD = data.get_render_scene_buffers()
	var size = buffers.get_internal_size()
	if size.x==0 or size.y==0: return
	var frame = data.get_render_scene_data()
	var view = frame.get_cam_transform()
	var projection = frame.get_cam_projection()
	_put(0,view.basis.x,view.origin.x)
	_put(16,view.basis.y,view.origin.y)
	_put(32,view.basis.z,view.origin.z)
	_params.encode_float(48,1./absf(projection.x.x))
	_params.encode_float(52,-1./absf(projection.y.y))
	var light = buffers.create_texture(&"transport",&"indirect",RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
		RenderingDevice.TEXTURE_USAGE_STORAGE_BIT,RenderingDevice.TEXTURE_SAMPLES_1,size,1,1,true,false)
	_bind(0,buffers.get_depth_layer(0))
	_bind(1,buffers.get_texture(&"forward_clustered",&"normal_roughness"))
	_bind(2,buffers.get_color_layer(0))
	_bind(3,light)
	_bind(4,_tree.tlas)
	_bind(5,_tree.materials)
	_dispatch(0,_slots,size)

func resolve(buffers:RenderSceneBuffersRD):
	if active_count==0: return
	var size = buffers.get_internal_size()
	if size.x==0 or size.y==0: return
	_bind(2,buffers.get_color_layer(0))
	_dispatch(1,_inputs,size)
	dispatched += 1

func _dispatch(stage:int, slots:Array[RDUniform], size:Vector2i):
	var binding = UniformSetCacheRD.get_cache(_shader[stage],0,slots)
	var list = _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list,_pipeline[stage])
	_rd.compute_list_bind_uniform_set(list,binding,0)
	_rd.compute_list_set_push_constant(list,_params,_params.size())
	_rd.compute_list_dispatch(list,(size.x+7)>>3,(size.y+7)>>3,1)
	_rd.compute_list_end()

# Release while the compositor resource is still alive. In a debug host a
# GDScript method call during PREDELETE can already see a null self.
func shutdown():
	clear_field()
	if _rd: RenderingServer.call_on_render_thread(_dispose)

func _dispose():
	_release_field()
	for item in _shader:
		if item.is_valid(): _rd.free_rid(item)
	_shader.clear()
	_pipeline.clear()
	if _point.is_valid(): _rd.free_rid(_point)
	_point = RID()
