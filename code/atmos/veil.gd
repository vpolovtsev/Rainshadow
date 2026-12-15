extends CompositorEffect
# [FICTIONAL] Guard the surface shading applied after the transparent
# pass. With MSAA the later resolve would overwrite any early colour edits.
# Compare the two linear resolves before the shutter develops, so camera
# motion cannot masquerade as a change in coverage.
const SOURCE="""#version 450
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0,rgba16f) uniform readonly image2D scene;
layout(set=0,binding=1,rgba16f) uniform image2D scratch;
layout(push_constant,std430) uniform Frame { vec4 phase; } u;
void main(){
    ivec2 p=ivec2(gl_GlobalInvocationID.xy);
    if(any(greaterThanEqual(p,imageSize(scene)))) return;
    vec4 colour=imageLoad(scene,p);
    if(u.phase.x==0.) {
        imageStore(scratch,p,colour);
        return;
    }
    vec3 old=imageLoad(scratch,p).rgb;
    vec3 change=abs(old-colour.rgb)/max(vec3(.013),max(old,colour.rgb));
    float clear=1.-smoothstep(.004,.094,max(change.r,max(change.g,change.b)));
    imageStore(scratch,p,vec4(clear));
}
"""

class Resolve extends CompositorEffect:
	var guard
	func _init(source):
		guard=source
		enabled=false
		effect_callback_type=EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
		access_resolved_color=true
	func _render_callback(_type:int,data:RenderData):
		guard.dispatch(data.get_render_scene_buffers(),true)

var _rd:RenderingDevice
var _program:RID
var _pipeline:RID
var _slots:Array[RDUniform]=[]
var _bound:Array[RID]=[]
var _before=PackedFloat32Array([.0,.0,.0,.0]).to_byte_array()
var _after=PackedFloat32Array([1.,.0,.0,.0]).to_byte_array()
var mask:RID

# The ray filter has already finished with this viewport-owned scratch
# surface. Reuse it at full precision until the next frame's filter.
static func scratch(buffers:RenderSceneBuffersRD,size:Vector2i) -> RID:
	return buffers.create_texture(&"transport",&"scatter",RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
		RenderingDevice.TEXTURE_USAGE_STORAGE_BIT,RenderingDevice.TEXTURE_SAMPLES_1,size,1,1,true,false)

func _init():
	enabled=false
	effect_callback_type=EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
	access_resolved_color=true
	_rd=RenderingServer.get_rendering_device()
	if _rd: RenderingServer.call_on_render_thread(_compile)

func _compile():
	var source=RDShaderSource.new()
	source.source_compute=SOURCE
	var binary=_rd.shader_compile_spirv_from_source(source)
	if not binary.compile_error_compute.is_empty():
		push_error(binary.compile_error_compute)
		return
	_program=_rd.shader_create_from_spirv(binary,"Rainshadow / transparent coverage")
	_pipeline=_rd.compute_pipeline_create(_program)
	for i in 2:
		var slot=RDUniform.new()
		slot.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE
		slot.binding=i
		_bound.append(RID())
		_slots.append(slot)

func _bind(index:int,rid:RID):
	if rid==_bound[index]: return
	_bound[index]=rid
	_slots[index].clear_ids()
	_slots[index].add_id(rid)

func _clear():
	mask=RID()

func stop():
	enabled=false
	RenderingServer.call_on_render_thread(_clear)

func _render_callback(_type:int,data:RenderData):
	dispatch(data.get_render_scene_buffers(),false)

func dispatch(buffers:RenderSceneBuffersRD,post:bool):
	mask=RID()
	if not _pipeline.is_valid(): return
	var size=buffers.get_internal_size()
	if size.x==0 or size.y==0: return
	_bind(0,buffers.get_color_layer(0))
	if not post: _bind(1,scratch(buffers,size))
	var binding=UniformSetCacheRD.get_cache(_program,0,_slots)
	var list=_rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list,_pipeline)
	_rd.compute_list_bind_uniform_set(list,binding,0)
	_rd.compute_list_set_push_constant(list,_after if post else _before,16)
	_rd.compute_list_dispatch(list,(size.x+7)>>3,(size.y+7)>>3,1)
	_rd.compute_list_end()
	if post: mask=_bound[1]

func _notification(what):
	if what==NOTIFICATION_PREDELETE and _program.is_valid(): _rd.free_rid(_program)
