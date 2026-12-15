extends CompositorEffect
# [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

# Apply the photographic cloud field after the shutter has resolved over opaque
# colours. An intervening multiply would look like translucent geometry to the
# shutter, selectively suppressing motion integration in shadow.
const SOURCE = """#version 450
layout(local_size_x=8,local_size_y=8) in;
layout(rgba16f,set=0,binding=0) uniform image2D scene;
layout(set=0,binding=1) uniform sampler2D z_buffer;
layout(set=0,binding=2) uniform sampler2D normal_buffer;
layout(set=0,binding=3) uniform sampler2D cloudbank;
layout(push_constant,std430) uniform P {
    vec4 right;
    vec4 up;
    vec4 back;
    vec4 lens;
    vec4 sunlight;
    vec4 wind;
} u;
void main() {
    ivec2 p=ivec2(gl_GlobalInvocationID.xy);
    ivec2 size=imageSize(scene);
    if (any(greaterThanEqual(p,size))) return;
    float depth=texelFetch(z_buffer,p,0).r;
    if (depth<=0.) return;
    // Forward+ reversed Z. Use the actual frame transform and the camera's
    // positive near/far planes, not the projection's backend-dependent signs.
    float z=u.lens.z/(depth*(1.-u.lens.w)+u.lens.w);
    if (z>2670.) return;
    vec2 xy=((vec2(p)+.5)/vec2(size)*2.-1.)*u.lens.xy;
    mat3 basis=mat3(u.right.xyz,u.up.xyz,u.back.xyz);
    vec3 world=vec3(u.right.w,u.up.w,u.back.w)+z*(basis*vec3(xy,-1.));
    vec2 ground=world.xz-world.y*u.sunlight.xz/u.sunlight.y;
    vec2 a=ground/1020.+u.wind.xy;
    vec2 b=mat2(.8,-.6,.6,.8)*a*1.96+vec2(.482,.013);
    float weight=min(1.,textureLod(cloudbank,a,0.).r*1.53+textureLod(cloudbank,b,0.).r*.73);
    if (weight<.002) return;
    vec3 normal=normalize(texelFetch(normal_buffer,p,0).rgb*2.-1.);
    float direct=smoothstep(-.1,.55,dot(basis*normal,u.sunlight.xyz));
    float air=1.-smoothstep(350.,2670.,z);
    float shade=weight*u.sunlight.w*(.31+.69*direct)*air;
    vec4 color=imageLoad(scene,p);
    color.rgb*=vec3(1.)-vec3(.51,.465,.36)*shade;
    imageStore(scene,p,color);
}
"""

var _device: RenderingDevice
var _program: RID
var _pipeline: RID
var _point: RID
var _soft: RID
var density: ImageTexture
var _slots: Array[RDUniform] = []
var _bound: Array[RID] = []
var _frame = PackedByteArray()

func _init():
	enabled = false
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	access_resolved_depth = true
	needs_normal_roughness = true
	_device = RenderingServer.get_rendering_device()
	if not _device: return
	var raw = FileAccess.get_file_as_bytes("res://assets/terrain/transmission.bin")
	density = ImageTexture.create_from_image(Image.create_from_data(1024,1024,false,Image.FORMAT_R8,raw))
	_frame.resize(96)
	RenderingServer.call_on_render_thread(_compile)

func _compile():
	var source = RDShaderSource.new()
	source.source_compute = SOURCE
	var binary = _device.shader_compile_spirv_from_source(source)
	if not binary.compile_error_compute.is_empty():
		push_error(binary.compile_error_compute)
		return
	_program = _device.shader_create_from_spirv(binary,"Rainshadow / cloud shade")
	_pipeline = _device.compute_pipeline_create(_program)
	_point = _device.sampler_create(RDSamplerState.new())
	var state = RDSamplerState.new()
	state.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	state.repeat_v = state.repeat_u
	state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.mag_filter = state.min_filter
	_soft = _device.sampler_create(state)
	for i in 4:
		var slot = RDUniform.new()
		slot.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if i==0 else RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		slot.binding = i
		_slots.append(slot)
		_bound.append(RID())
	_bind(3,RenderingServer.texture_get_rd_texture(density.get_rid()))

func _bind(id:int, texture:RID):
	if _bound[id]==texture: return
	_bound[id]=texture
	var slot = _slots[id]
	slot.clear_ids()
	if id>0: slot.add_id(_soft if id==3 else _point)
	slot.add_id(texture)

func _vector(offset:int, v:Vector3, scalar:float):
	_frame.encode_float(offset,v.x)
	_frame.encode_float(offset+4,v.y)
	_frame.encode_float(offset+8,v.z)
	_frame.encode_float(offset+12,scalar)

func _conditions(key:Vector4, clock:float, front:float, end:float):
	_frame.encode_float(56,front)
	_frame.encode_float(60,front/end)
	_vector(64,Vector3(key.x,key.y,key.z),key.w)
	_frame.encode_float(80,.405-4.8*clock/1020.)
	_frame.encode_float(84,.61-1.8*clock/1020.)

func illuminate(key:Vector4, clock:float, camera:Camera3D, quality:int):
	enabled = quality>0 and key.w>.012 and _device!=null
	if enabled:
		RenderingServer.call_on_render_thread(_conditions.bind(key,clock,camera.near,camera.far))

func _render_callback(_type:int, data:RenderData):
	if not _pipeline.is_valid(): return
	var buffers:RenderSceneBuffersRD = data.get_render_scene_buffers()
	var size = buffers.get_internal_size()
	if size.x==0 or size.y==0: return
	_bind(0,buffers.get_color_layer(0))
	_bind(1,buffers.get_depth_layer(0))
	_bind(2,buffers.get_texture(&"forward_clustered",&"normal_roughness"))
	var scene = data.get_render_scene_data()
	var view = scene.get_cam_transform()
	_vector(0,view.basis.x,view.origin.x)
	_vector(16,view.basis.y,view.origin.y)
	_vector(32,view.basis.z,view.origin.z)
	var projection = scene.get_cam_projection()
	_frame.encode_float(48,1./absf(projection.x.x))
	_frame.encode_float(52,-1./absf(projection.y.y))
	var binding = UniformSetCacheRD.get_cache(_program,0,_slots)
	var list = _device.compute_list_begin()
	_device.compute_list_bind_compute_pipeline(list,_pipeline)
	_device.compute_list_bind_uniform_set(list,binding,0)
	_device.compute_list_set_push_constant(list,_frame,96)
	_device.compute_list_dispatch(list,(size.x+7)>>3,(size.y+7)>>3,1)
	_device.compute_list_end()

func _notification(what):
	if what==NOTIFICATION_PREDELETE:
		if _program.is_valid(): _device.free_rid(_program)
		if _point.is_valid(): _device.free_rid(_point)
		if _soft.is_valid(): _device.free_rid(_soft)
