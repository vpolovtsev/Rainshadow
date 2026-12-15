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
layout(set=0,binding=4) uniform sampler2D softbank;
layout(rgba16f,set=0,binding=5) uniform readonly image2D mask;
layout(push_constant,std430) uniform P {
    vec4 right;
    vec4 up;
    vec4 back;
    vec4 lens;
    vec4 sunlight;
    vec4 wind;
    vec4 veil;
    vec4 slant;
} u;

// [FICTIONAL] Above the local fog volume, take short samples through
// broad rolling patches. Keep the phase tied to the valley when a lens
// crosses the bank or stops to inspect a frozen cloud. No screen noise.
float mist(vec3 eye,vec3 ray,float distance) {
    float reach=min(3440.,distance)-131.;
    if (reach<=0. || u.veil.w<=0. || (eye.y>248. && ray.y>-.035)) return 0.;
    float count=10.;
    float step_by=reach/count;
    float fog=0.;
    vec2 drift=u.slant.xy;
    for (int i=0;i<10;i++) {
        float run=131.+step_by*(.5+float(i));
        vec3 p=eye+ray*run;
        if(p.y>286.) continue;
        vec2 wind=p.xz-drift;
        vec2 bend=mat2(vec2(.8,-.6),vec2(.6,.8))*(wind+.71*drift);
        float broad=textureLod(softbank,(wind+vec2(.29,-.42)*p.y)/1472.,.0).x;
        float detail=textureLod(softbank,(bend+p.y*vec2(.46,.93))/771.+.028,.0).x;
        float wet=clamp(.76*broad+.823*detail,0.,1.);
        float shelf=16.+162.*broad+75.*detail;
        float low=1.-smoothstep(-.19*shelf,1.07*shelf,p.y);
        float lift=smoothstep(0.,.47,shelf*.004);
        float top=1.-smoothstep(.14,.67,abs(p.y/shelf-.56));
        float weight=(.15+1.26*wet)*low+lift*top*.72;
        fog+=weight*smoothstep(120.,493.,run);
    }
    return clamp(1.-exp(-fog*step_by*u.veil.w),.0,.89);
}
void main() {
    ivec2 p=ivec2(gl_GlobalInvocationID.xy);
    ivec2 size=imageSize(scene);
    if (any(greaterThanEqual(p,size))) return;
    float exposed=u.slant.w>0. ? imageLoad(mask,p).r : 1.;
    if(exposed<=.001) return;
    float depth=texelFetch(z_buffer,p,0).r;
    if (depth<=0.) return;
    // Forward+ reversed Z. Use the actual frame transform and the camera's
    // positive near/far planes, not the projection's backend-dependent signs.
    float z=u.lens.z/(depth*(1.-u.lens.w)+u.lens.w);
    vec2 xy=((vec2(p)+.5)/vec2(size)*2.-1.)*u.lens.xy;
    mat3 basis=mat3(u.right.xyz,u.up.xyz,u.back.xyz);
    vec3 ray=basis*vec3(xy,-1.);
    vec3 eye=vec3(u.right.w,u.up.w,u.back.w);
    vec3 world=eye+z*ray;
    float length_to=length(ray);
    ray/=length_to;
    float haze=mist(eye,ray,length_to*z);
    float shade=0.;
    if(z<2670. && u.sunlight.w>.002) {
        // Project this point toward the sun on the same 1,530 m shelf the
        // viewer sees. Compare dome() in banks.gdshaderinc. Blur across a
        // larger patch at grazing angles. The high wisps keep their light.
        float y=u.sunlight.y;
        vec2 plane=u.sunlight.xz+(world.xz-u.wind.xy)*y/max(387.,1530.-world.y);
        float a=atan(plane.y,plane.x+.0000001)*.15915494+u.wind.z;
        float v=atan(y,length(plane)+.0000001)*.63661977;
        vec2 chart=vec2(a,clamp(.945-.914*v,.004,.996));
        float lod=4.61+1.06*(1.-y);
        float cover=textureLod(cloudbank,chart,lod).r;
        float penumbra=textureLod(cloudbank,chart,lod+1.4).r;
        float weight=u.wind.w*smoothstep(.024,.952,.69*cover+.31*penumbra)*smoothstep(.0,.093,y);
        vec3 normal=normalize(texelFetch(normal_buffer,p,0).rgb*2.-1.);
        float direct=smoothstep(-.1,.55,dot(basis*normal,u.sunlight.xyz));
        float air=1.-smoothstep(350.,2670.,z);
        shade=weight*u.sunlight.w*(.31+.69*direct)*air;
    }
    if(haze<.0009 && shade<.002) return;
    vec4 color=imageLoad(scene,p);
    color.rgb*=vec3(1.)-vec3(.51,.465,.36)*(exposed*shade);
    float facing=pow(max(.0,dot(ray,u.sunlight.xyz)),8.);
    vec3 lit=u.veil.rgb*(1.+facing*u.slant.z*.96);
    color.rgb=mix(color.rgb,lit,exposed*haze);
    imageStore(scene,p,color);
}
"""

var coverage
var _device: RenderingDevice
var _program: RID
var _pipeline: RID
var _point: RID
var _soft: RID
var density: ImageTexture
var shelves: ImageTexture
var pattern=Vector4.ZERO
var veil=Vector4.ZERO
var glancing=.0
var drifts=false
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
	shelves=preload("res://code/atmos/skyfield.gd").fetch("shelves")
	_frame.resize(128)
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
	state.mip_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	_soft = _device.sampler_create(state)
	for i in 6:
		var slot = RDUniform.new()
		slot.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if i==0 or i==5 else RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		slot.binding = i
		_slots.append(slot)
		_bound.append(RID())
	_bind(3,RenderingServer.texture_get_rd_texture(shelves.get_rid()))
	_bind(4,RenderingServer.texture_get_rd_texture(density.get_rid()))

func _bind(id:int, texture:RID):
	if _bound[id]==texture: return
	_bound[id]=texture
	var slot = _slots[id]
	slot.clear_ids()
	if id>0 and id<5: slot.add_id(_soft if id>=3 else _point)
	slot.add_id(texture)

func _vector(offset:int, v:Vector3, scalar:float):
	_frame.encode_float(offset,v.x)
	_frame.encode_float(offset+4,v.y)
	_frame.encode_float(offset+8,v.z)
	_frame.encode_float(offset+12,scalar)

func _conditions(key:Vector4, clock:float, front:float, end:float, cover:Vector4, air:Vector4, scatter:float):
	_frame.encode_float(56,front)
	_frame.encode_float(60,front/end)
	_vector(64,Vector3(key.x,key.y,key.z),key.w)
	_frame.encode_float(80,387.*sin(.0124*clock))
	_frame.encode_float(84,179.*sin(.00998*clock))
	_frame.encode_float(88,cover.x+.447+clock*.000326)
	_frame.encode_float(92,cover.y)
	_vector(96,Vector3(air.x,air.y,air.z),air.w)
	_vector(112,Vector3(.57*clock,-.23*clock,scatter),.0)

func illuminate(key:Vector4, clock:float, camera:Camera3D, quality:int):
	enabled = quality>0 and (key.w>.012 or drifts) and _device!=null
	if enabled:
		RenderingServer.call_on_render_thread(_conditions.bind(key,clock,camera.near,camera.far,pattern,veil if drifts else Vector4.ZERO,glancing))

func _render_callback(_type:int, data:RenderData):
	if not _pipeline.is_valid(): return
	var buffers:RenderSceneBuffersRD = data.get_render_scene_buffers()
	var size = buffers.get_internal_size()
	if size.x==0 or size.y==0: return
	_bind(0,buffers.get_color_layer(0))
	_bind(1,buffers.get_depth_layer(0))
	_bind(2,buffers.get_texture(&"forward_clustered",&"normal_roughness"))
	var protect=coverage and coverage.mask.is_valid()
	_frame.encode_float(124,1. if protect else .0)
	_bind(5,coverage.mask if protect else _bound[0])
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
	_device.compute_list_set_push_constant(list,_frame,128)
	_device.compute_list_dispatch(list,(size.x+7)>>3,(size.y+7)>>3,1)
	_device.compute_list_end()

func _notification(what):
	if what==NOTIFICATION_PREDELETE:
		if _program.is_valid(): _device.free_rid(_program)
		if _point.is_valid(): _device.free_rid(_point)
		if _soft.is_valid(): _device.free_rid(_soft)
