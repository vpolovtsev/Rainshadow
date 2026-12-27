shader_type spatial;
// [FICTIONAL] Ground or vehicle receives a small moving shadow. The
// aperture follows the sun and the receiver comes from the depth buffer.
render_mode blend_mul, cull_front, unshaded, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://code/atmos/exhaust_flow.gdshaderinc"
varying flat vec3 center;
varying flat mat3 axes;
varying flat float power;

void vertex(){
    stream=INSTANCE_CUSTOM;
    style=COLOR.rgb;
    center=MODEL_MATRIX[3].xyz;
    extent=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
    axes=transpose(mat3(MODEL_MATRIX[0].xyz/extent.x,MODEL_MATRIX[1].xyz/extent.y,MODEL_MATRIX[2].xyz/extent.z));
    roof=axes[1];
    sunward=axes*ridge_sun.xyz/extent;
    float scale=max(extent.x,max(extent.y,extent.z));
    power=smoothstep(.068,.389,ridge_sun.y)*smoothstep(.28,1.74,ridge_sun.w);
    float lift=mix(-1.-3.81*ridge_sun.y,1.,VERTEX.y+.5);
    float sweep=(1.-lift)/max(.116,ridge_sun.y);
    vec2 wind=sweep*ridge_sun.xz;
    vec2 xz=VERTEX.xz*(2.+abs(wind))-.5*wind;
    VERTEX=axes*vec3(xz.x,lift,xz.y)*scale/extent;
    if(power<.002)VERTEX=vec3(.0);
}

void fragment(){
    float z=textureLod(scene_depth,SCREEN_UV,.0).r;
    if(z<=.0 || power<.002)discard;
    vec4 h=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,z,1.);
    vec3 here=CAMERA_POSITION_WORLD-center+mat3(INV_VIEW_MATRIX)*(h.xyz/h.w);
    vec3 p=axes*here/extent;
    vec3 dir=normalize(sunward);
    vec2 span=outer(p,dir);
    if(span.y<=span.x)discard;
    float len=span.x*length(extent*dir);
    float fade=1.-smoothstep(.714,3.78,len/max(extent.x,max(extent.y,extent.z)));
    if(fade<.001)discard;
    float width=(span.y-span.x)*.2;
    float total=.0;
    for(int i=0;i<5;i++){
        total+=roll(p+dir*(span.x+(float(i)+.5)*width),false).x;
    }
    float dim=power*fade*(1.-exp(-stream.b*total*width));
    ALBEDO=vec3(1.)-dim*vec3(.335,.303,.25);
    ALPHA=1.;
}
