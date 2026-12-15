extends CompositorEffect
# [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

# Integrate the shutter over one frame's motion, not a history of images.
# The first callback sees just opaque objects and their matching motion and
# depth. Store the exposure *correction* and original luminance, not an
# edited MSAA resolve that the next pass would overwrite. Apply it only to
# unchanged pixels after the aircraft discs, precipitation and glass.
const SOURCE = """#version 450
layout(local_size_x=8, local_size_y=8) in;
layout(rgba16f, set=0, binding=0) uniform image2D scene;
layout(rgba16f, set=0, binding=1) uniform image2D film;
layout(set=0, binding=2) uniform sampler2D motion;
layout(set=0, binding=3) uniform sampler2D depth;
layout(push_constant, std430) uniform Params {
    float resolve;
    float exposure;
    float limit;
    float padding;
} params;
void main() {
    ivec2 p = ivec2(gl_GlobalInvocationID.xy);
    ivec2 size = imageSize(scene);
    if (any(greaterThanEqual(p, size))) return;
    vec4 color = imageLoad(scene,p);
    float y = dot(color.rgb,vec3(0.2126,0.7152,0.0722));
    if (params.resolve != 0.0) {
        vec4 correction = imageLoad(film,p);
        float delta = abs(y-correction.a)/max(0.06,y);
        color.rgb += correction.rgb*(1.-smoothstep(0.002,0.03,delta));
        imageStore(scene,p,max(color,vec4(0.0)));
        return;
    }
    vec2 v = texelFetch(motion,p,0).xy * vec2(size);
    float speed = length(v);
    // Ignore sub-pixel travel, camera cuts and newly spawned surfaces.
    float span = min(params.exposure*speed, float(size.y)*params.limit);
    if (!(span>0.82 && speed<float(size.y)*0.18)) {
        imageStore(film,p,vec4(0.0));
        return;
    }
    vec2 along = v * (span/speed);
    float z = texelFetch(depth,p,0).r;
    vec3 sum = color.rgb;
    float count = 1.0;
    int pairs = clamp(int(ceil(span*0.5)),1,9);
    for (int i=-pairs; i<=pairs; i++) {
        if (i==0) continue;
        vec2 offset = along * (0.5*float(i)/float(pairs));
        ivec2 q = clamp(p+ivec2(round(offset)),ivec2(0),size-1);
        float edge = abs(z-texelFetch(depth,q,0).r)/max(z,0.00001);
        // A hand may be at almost the same depth as the sleeve behind it.
        // Reject a different trajectory even when both have the same depth.
        vec2 next = texelFetch(motion,q,0).xy * vec2(size);
        float disagreement = length(next-v)/(speed+2.0);
        float w = (1.0-smoothstep(0.009,0.043,edge)) * (1.0-smoothstep(0.11,0.44,disagreement));
        if (!(w>0.0)) continue;
        w *= 1.0-0.30*abs(float(i))/float(pairs);
        sum += imageLoad(scene,q).rgb*w;
        count += w;
    }
    imageStore(film,p,vec4((sum/count-color.rgb)*smoothstep(0.82,2.5,span),y));
}
"""

class Resolve extends CompositorEffect:
	var lens
	func _init(first):
		lens = first
		effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
		access_resolved_color = true
		enabled = false
	func _render_callback(_type: int, data: RenderData):
		lens.dispatch(data.get_render_scene_buffers(),true)

const Optics=preload("res://code/optics.gd")
var profile=Optics.FIELD
var _measure = [Optics.parameters(Optics.CLEAR),Optics.parameters(Optics.FIELD),Optics.parameters(Optics.CINEMA)]
var _resolve = PackedFloat32Array([1.,0.,0.,0.]).to_byte_array()
var device: RenderingDevice
var program: RID
var pipeline: RID
var point: RID
var inputs: Array[RDUniform] = []
var cached: Array[RID] = []
var sets: RID

func _init():
	effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
	access_resolved_color = true
	access_resolved_depth = true
	needs_motion_vectors = true
	enabled = false
	device = RenderingServer.get_rendering_device()
	if device: RenderingServer.call_on_render_thread(_compile)

func _compile():
	var source = RDShaderSource.new()
	source.source_compute = SOURCE
	var binary = device.shader_compile_spirv_from_source(source)
	if not binary.compile_error_compute.is_empty():
		push_error(binary.compile_error_compute)
		return
	program = device.shader_create_from_spirv(binary, "Rainshadow / shutter")
	pipeline = device.compute_pipeline_create(program)
	point = device.sampler_create(RDSamplerState.new())
	for i in 4:
		var slot = RDUniform.new()
		slot.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if i<2 else RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		slot.binding = i
		inputs.append(slot)
		cached.append(RID())

func _notification(what):
	if what == NOTIFICATION_PREDELETE:
		if program.is_valid(): device.free_rid(program)
		if point.is_valid(): device.free_rid(point)

func _bind(index: int, texture: RID):
	if cached[index] == texture: return
	cached[index] = texture
	var slot = inputs[index]
	slot.clear_ids()
	if index > 1: slot.add_id(point)
	slot.add_id(texture)

func _render_callback(_type: int, data: RenderData):
	dispatch(data.get_render_scene_buffers(),false)

func dispatch(buffers: RenderSceneBuffersRD, resolve: bool):
	if not pipeline.is_valid(): return
	var size = buffers.get_internal_size()
	if size.x == 0 or size.y == 0: return
	if not resolve:
		# Viewport-owned storage and cached descriptors follow resize and MSAA.
		var film = buffers.create_texture(&"exposure", &"film", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
			RenderingDevice.TEXTURE_USAGE_STORAGE_BIT, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
		_bind(0,buffers.get_color_layer(0))
		_bind(1,film)
		_bind(2,buffers.get_velocity_layer(0))
		_bind(3,buffers.get_depth_layer(0))
		sets = UniformSetCacheRD.get_cache(program,0,inputs)
	var list = device.compute_list_begin()
	device.compute_list_bind_compute_pipeline(list,pipeline)
	device.compute_list_bind_uniform_set(list,sets,0)
	device.compute_list_set_push_constant(list,_resolve if resolve else _measure[profile],16)
	device.compute_list_dispatch(list,(size.x+7)>>3,(size.y+7)>>3,1)
	device.compute_list_end()
