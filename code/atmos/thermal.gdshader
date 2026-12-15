shader_type spatial;
// [FICTIONAL] Refract just the hot air above a close subject. Draw
// over opaque colour before the moving shadow, dust or luminous volume.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/plume.gdshaderinc"
uniform sampler2D opaque : hint_screen_texture, filter_linear, repeat_disable;
varying vec3 local;
varying flat vec3 eye;

void vertex(){
    VERTEX.y=VERTEX.y*5.37+2.02;
    VERTEX.xz=VERTEX.xz*5.43+draft*VERTEX.y;
    local=VERTEX;
    eye=CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz;
}

float length_to(vec2 uv,mat4 projection){
    float z=textureLod(scene_depth,uv,.0).r;
    vec4 bed=projection*vec4(2.*uv-1.,z,1.);
    return length(bed.xyz)/max(bed.w,.000001);
}

void fragment(){
    vec3 from=bend(eye);
    vec3 ray=bend(normalize(local-eye));
    // Test the distance to the closest part of the rising stream.
    // Foreground bodywork and power lines retain their sharp edges.
    vec3 mid=from-vec3(.0,1.84,.0);
    vec3 axis=vec3(1.,.654,1.)*ray;
    float along=max(.0,-dot(axis,mid*vec3(1.,.654,1.))/dot(axis,axis));
    vec3 pos=from+along*ray;
    float r=length(pos.xz);
    float mask=(1.-smoothstep(1.47,2.68,r))*smoothstep(-.65,.77,pos.y)*(1.-smoothstep(3.15,4.69,pos.y));
    if(mask<.018) discard;
    float range=length_to(SCREEN_UV,INV_PROJECTION_MATRIX);
    mask*=smoothstep(-.55,1.24,range-along);
    if(mask<.018) discard;
    vec3 q=pos*vec3(.483,.399,.483)+plume.y*.147;
    q.y-=plume.x*.91;
    vec3 a=flow(q).xyz;
    vec3 b=flow(q.yzx*2.47+.076*a+vec3(.471,.042,.0)*plume.x).xyz;
    vec3 bend_view=mat3(VIEW_MATRIX)*(.86*a+.34*b);
    vec2 offset=bend_view.xy*vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.)*.00197;
    vec2 uv=SCREEN_UV+offset*mask*fuel.x;
    if(length_to(uv,INV_PROJECTION_MATRIX)<along-.14) discard;
    ALBEDO=textureLod(opaque,uv,.0).rgb;
    ALPHA=.735*mask*fuel.z;
}
