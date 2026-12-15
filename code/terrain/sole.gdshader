shader_type spatial;
// [FICTIONAL] Fine lugs catch the light over the persistent ground dent.
// Sample the same right-boot texture with opposite handedness on the left.
render_mode cull_front, depth_test_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx;
global uniform float field_time;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;

varying flat vec3 center;
varying flat mat3 local;
varying flat vec3 side_dir;
varying flat vec3 back_dir;
varying flat vec3 surface;
varying flat float strength;
varying flat float finish;

void vertex(){
    center=MODEL_MATRIX[3].xyz;
    local=inverse(mat3(MODEL_MATRIX));
    side_dir=normalize(MODEL_MATRIX[0].xyz);
    back_dir=normalize(MODEL_MATRIX[2].xyz);
    surface=normalize(cross(back_dir,side_dir));
    finish=INSTANCE_CUSTOM.z;
    float t=(field_time-INSTANCE_CUSTOM.x)*INSTANCE_CUSTOM.y;
    strength=INSTANCE_CUSTOM.w*(1.-smoothstep(.61,1.,t));
    strength*=1.-smoothstep(17.,35.,distance(CAMERA_POSITION_WORLD,center));
    if(abs(strength)<.004) VERTEX=vec3(0.);
}

void fragment(){
    float z=textureLod(scene_depth,SCREEN_UV,0.).r;
    vec4 eye=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
    vec3 p=(INV_VIEW_MATRIX*vec4(eye.xyz/max(.000001,eye.w),1.)).xyz-center;
    vec3 q=local*p;
    vec2 uv=vec2(q.x*sign(strength),q.z)+.5;
    vec4 field=texture(relief,uv);
    if(max(max(abs(q.x),abs(q.z)),abs(q.y))>=.5 || field.r+field.g<.007) discard;
    float coverage=abs(strength)*(1.-smoothstep(.13,.5,abs(q.y)));
    coverage*=1.-smoothstep(.08,.19,q.y);
    float rim=field.g;
    float bed=field.r;
    bool snow=finish==2.;
    bool rain=finish==1.;
    vec3 fine=snow?vec3(.305,.366,.458):(finish==3.?vec3(.182,.11,.065):vec3(.082,.049,.026));
    if(rain) fine*=.66;
    vec3 bank=snow?vec3(.84,.879,.91):fine*2.13;
    ALBEDO=mix(fine*(1.27-.69*bed),bank,smoothstep(.0,.56,rim));
    vec2 slopes=(field.ba-.5)*vec2(sign(strength),1.);
    vec3 relief_normal=normalize(surface+(side_dir*slopes.x+back_dir*slopes.y)*1.92);
    NORMAL=mat3(VIEW_MATRIX)*relief_normal;
    ROUGHNESS=(rain?.51:.86)-(.19*bed)+.063*rim;
    ALPHA=clamp((bed+1.26*rim)*coverage,0.,.88);
}
