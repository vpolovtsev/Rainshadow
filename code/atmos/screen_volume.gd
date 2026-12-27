extends RefCounted
# [FICTIONAL] A single device-local texture, shared across fields. Four
# full grids and eight half-size grids inside the last slab. Each one
# covers every visible bank of one launcher.
# Material and sampler views use the same packing. No host readback.
const Kernel=preload("res://code/atmos/screen_kernel.gd")
const LARGE=4
const SLABS=LARGE+1
const CAP=LARGE+8
const GRID=Vector3i(144,88,120)
const STRIDE=80
const BYTES=CAP*STRIDE*4

# Dimensions must divide into two whole workgroups along every axis.
static func brick(index:int) -> Vector4:
	if index<LARGE: return Vector4(.0,.0,index,1.)
	var i=index-LARGE
	return Vector4(i&1,(i>>1)&1,2*LARGE+((i>>2)&1),1.)*.5


var _device:RenderingDevice
var _field=RID()
var _build=RID()
var _table=RID()
var _shaders=[]
var _pipes=[]
var _binds=[]
var _samplers=[]
var _closed=false
var _asked=false
var ready=false
var atlas=Texture3DRD.new()
var repeat=false
var issued=0
var stable=0
var _last=PackedFloat32Array()
var _light=Vector3.ZERO


func prepare(source:Texture3D):
	if _asked or _closed: return
	_asked=true
	if DisplayServer.get_name()=="headless": return
	_device=RenderingServer.get_rendering_device()
	if _device: RenderingServer.call_on_render_thread(_compile.bind(source.get_rid()))


func _image(fmt:int):
	var data=RDTextureFormat.new()
	data.texture_type=RenderingDevice.TEXTURE_TYPE_3D
	data.format=fmt
	data.width=GRID.x
	data.height=GRID.y
	data.depth=SLABS*GRID.z
	data.usage_bits=RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	return _device.texture_create(data,RDTextureView.new())


func _sample(again:bool):
	var state=RDSamplerState.new()
	state.min_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	state.mag_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	if again:
		state.repeat_u=RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
		state.repeat_v=RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
		state.repeat_w=RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	var handle=_device.sampler_create(state)
	_samplers.append(handle)
	return handle


static func _handle(kind:int,index:int,resource:RID,sampler=RID()):
	var binding=RDUniform.new()
	binding.uniform_type=kind
	binding.binding=index
	if sampler.is_valid(): binding.add_id(sampler)
	binding.add_id(resource)
	return binding


func _compile(input:RID):
	var flags=RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	for fmt in [RenderingDevice.DATA_FORMAT_R16_SFLOAT,RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT]:
		if not _device.texture_is_format_supported_for_usage(fmt,flags): return
	var turbulence=RenderingServer.texture_get_rd_texture(input)
	if not turbulence.is_valid(): return
	for stage in [Kernel.FORM,Kernel.LIGHT]:
		var source=RDShaderSource.new()
		source.source_compute=Kernel.BLOCK+stage
		var program=_device.shader_compile_spirv_from_source(source)
		if not program.compile_error_compute.is_empty():
			push_error(program.compile_error_compute)
			return
		var shader=_device.shader_create_from_spirv(program,"Rainshadow / "+("suspension" if not _shaders else "attenuation"))
		if not shader.is_valid(): return
		_shaders.append(shader)
		var pipeline=_device.compute_pipeline_create(shader)
		if not pipeline.is_valid(): return
		_pipes.append(pipeline)
	_table=_device.storage_buffer_create(BYTES)
	_build=_image(RenderingDevice.DATA_FORMAT_R16_SFLOAT)
	_field=_image(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
	if not _field.is_valid() or not _build.is_valid() or not _table.is_valid(): return
	for i in 2:
		var array:Array[RDUniform]=[
			_handle(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,0,_table),
			_handle(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,1,
				turbulence if not i else _build,_sample(not i)),
			_handle(RenderingDevice.UNIFORM_TYPE_IMAGE,2,_build if not i else _field)]
		var binding=_device.uniform_set_create(array,_shaders[i],0)
		if not binding.is_valid(): return
		_binds.append(binding)
	_finished.call_deferred(_field)


func _finished(field:RID):
	if _closed: return
	atlas.texture_rd_rid=field
	ready=true


# The packer reuses its array on the very next draw. Cache by value.
func changed(records:PackedFloat32Array,sun:Vector3) -> bool:
	if not repeat and records==_last and sun==_light: return false
	_light=sun
	_last=records.duplicate()
	return true


func update(records:PackedFloat32Array,sun:Vector3):
	if not ready or records.is_empty(): return
	if not changed(records,sun):
		stable+=1
		return
	issued+=1
	var n=records.size()/STRIDE
	var info=PackedFloat32Array([GRID.x,GRID.y,GRID.z,n,sun.x,sun.y,sun.z,LARGE])
	RenderingServer.call_on_render_thread(_dispatch.bind(records.to_byte_array(),info.to_byte_array(),n))


func _dispatch(table:PackedByteArray,setup:PackedByteArray,count:int):
	_device.buffer_update(_table,0,table.size(),table)
	var list=_device.compute_list_begin()
	for i in 2:
		_device.compute_list_bind_compute_pipeline(list,_pipes[i])
		_device.compute_list_bind_uniform_set(list,_binds[i],0)
		_device.compute_list_set_push_constant(list,setup,setup.size())
		_device.compute_list_dispatch(list,GRID.x/8,GRID.y/4,mini(count,SLABS)*GRID.z/4)
		if not i: _device.compute_list_add_barrier(list)
	_device.compute_list_end()


func shutdown():
	if _closed: return
	_closed=true
	ready=false
	atlas.texture_rd_rid=RID()
	if _device: RenderingServer.call_on_render_thread(_dispose)


func _dispose():
	for value in _shaders+_samplers+[_build,_field,_table]:
		if value.is_valid(): _device.free_rid(value)
	_shaders.clear()
	_samplers.clear()
	_binds.clear()
	_pipes.clear()
