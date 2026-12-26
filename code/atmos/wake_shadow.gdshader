shader_type spatial;
// [FICTIONAL] Reconstruct the receiving surface from depth. Do not lay
// a planar blob across hollows, tyre tracks, walls or a nearby vehicle.
render_mode blend_mul, unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/wake.gdshaderinc"
varying flat mat3 frame;
varying flat vec3 center;
varying flat float sun_power;

void vertex(){
    wake=INSTANCE_CUSTOM;
    center=MODEL_MATRIX[3].xyz;
    span=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
    frame=transpose(mat3(MODEL_MATRIX[0].xyz/span.x,MODEL_MATRIX[1].xyz/span.y,MODEL_MATRIX[2].xyz/span.z));
    toward=frame*ridge_sun.xyz;
    seed=vec3(.229,.834,.619)*fract(wake.w)*9.719;
    float y=mix(-2.6,1.48,VERTEX.y+.5);
    vec2 sweep=(1.48-y)*toward.xz*span.y/(max(.252,toward.y)*span.xz);
    VERTEX.y=y;
    VERTEX.xz=VERTEX.xz*(2.81+abs(sweep))-.5*sweep;
    sun_power=smoothstep(.116,.378,toward.y)*smoothstep(.241,1.493,ridge_sun.w)*wake.z;
    if(sun_power<.002)VERTEX=vec3(.0);
}

void fragment(){
    float depth=textureLod(scene_depth,SCREEN_UV,.0).r;
    if(depth<=.0 || sun_power<.002)discard;
    vec4 view=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,depth,1.);
    vec3 p=frame*(mat3(INV_VIEW_MATRIX)*(view.xyz/view.w)+CAMERA_POSITION_WORLD-center)/span;
    vec3 dir=normalize(toward/span);
    vec2 ends=interval(p,dir);
    if(ends.y<=ends.x || p.y< -2.6)discard;
    float angle=wake.x*.837;
    mat2 spin=mat2(vec2(cos(angle),-sin(angle)),vec2(sin(angle),cos(angle)));
    float sum=.0;
    float ds=(ends.y-ends.x)/6.;
    for(int i=0;i<6;i++){
        vec3 sample_point=p+dir*(ends.x+ds*(float(i)+.5));
        vec3 q=rolling(sample_point,spin);
        vec4 wind=gust(q*.572+wake.x*vec3(-.011,-.105,.036));
        sum+=density(sample_point,wind, gust(q+.137*wind.zxy));
    }
    float shade=(1.-exp(-1.741*ds*sum*sun_power))*smoothstep(-2.6,-1.39,p.y);
    ALBEDO=vec3(1.)-shade*vec3(.315,.316,.273);
    ALPHA=1.;
}
