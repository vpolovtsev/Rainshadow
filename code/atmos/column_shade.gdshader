shader_type spatial;
// [FICTIONAL] Read only the lit side of opaque surfaces underneath
// the column. The upper sky and the fire itself receive no multiply.
render_mode blend_mul, unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/plume.gdshaderinc"
uniform sampler2D surfaces : hint_normal_roughness_texture, repeat_disable, filter_nearest;
varying flat vec3 base;
varying flat float visibility;

void vertex(){
    base=MODEL_MATRIX[3].xyz;
    vec3 sun=ridge_sun.xyz;
    float amount=smoothstep(.16,.37,sun.y)*smoothstep(.37,2.68,ridge_sun.w);
    visibility=amount*fuel.y*fuel.z;
    // Enclose the projection on a slope, including the sunward edge.
    float y=mix(-7.4,plume.w,VERTEX.y+.5);
    vec2 tip=(draft-sun.xz/max(sun.y,.16))*plume.w;
    vec2 sweep=tip*(1.-y/plume.w);
    float width=2.33*plume.z+plume.w*GROW;
    VERTEX.y=y;
    VERTEX.xz=draft*y+sweep*.5+(2.*width+abs(sweep))*VERTEX.xz;
    if (visibility<.009) VERTEX=vec3(.0);
}

void fragment(){
    if(visibility<.009) discard;
    float z=textureLod(scene_depth,SCREEN_UV,.0).r;
    if(z<=.0) discard;
    vec4 back=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,z,1.);
    vec3 point=mat3(INV_VIEW_MATRIX)*(back.xyz/back.w)+CAMERA_POSITION_WORLD-base;
    if(point.y< -7.4 || point.y>=plume.w) discard;
    vec3 direction=bend(ridge_sun.xyz);
    vec3 origin=bend(point);
    vec2 clip=segment(origin,direction,201.);
    if(clip.x>=clip.y) discard;
    vec3 normal=textureLod(surfaces,SCREEN_UV,.0).xyz*2.-1.;
    float facing=smoothstep(.01,.69,dot(mat3(INV_VIEW_MATRIX)*normal,ridge_sun.xyz));
    if(facing<.008) discard;
    vec3 drift=plume.y*vec3(.193,.291,.443);
    float increment=(clip.y-clip.x)/10.;
    float total=0.;
    // Ignore sub-lobe details so the filtered edge is smooth in motion.
    for(int i=0;i<10;i++){
        vec3 p=origin+direction*(clip.x+(float(i)+.5)*increment);
        if(p.y<.0) continue;
        float radius=1.06*plume.z+.192*p.y;
        if (dot(p.xz,p.xz)>3.4*radius*radius) continue;
        vec3 q=rolling(p,p.y,plume.x,drift);
        vec4 curl=coarse(q,plume.x);
        vec4 b=flow(q+.094*curl.xyz);
        float range=length(p.xz/radius+.33*curl.xz+.147*b.zx);
        float density=1.-range+.37*b.w+.26*curl.w;
        total+=smoothstep(-.28,.76,density)*ceiling_fade(p.y)*smoothstep(.18,2.9,p.y);
    }
    float shade=(1.-exp(-.49*increment*total))*visibility*facing;
    ALBEDO=vec3(1.)-shade*vec3(.436,.393,.329);
    ALPHA=1.;
}
