shader_type spatial;
// [FICTIONAL] Ground contact and soft overcast below the moving cloud.
render_mode blend_mul, unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/screen_bank.gdshaderinc"
varying flat vec3 center;
varying flat float power;

void vertex(){
    center=MODEL_MATRIX[3].xyz;
    float y=mix(-1.37,2.,VERTEX.y+.5);
    vec3 sun=ridge_sun.xyz;
    vec2 sweep=(2.-y)*sun.xz/max(.23,sun.y);
    VERTEX.y=y;
    VERTEX.xz=VERTEX.xz*(3.8+abs(sweep))-.5*sweep;
    VERTEX*=bank.z;
    power=smoothstep(.085,.347,sun.y)*smoothstep(.23,2.21,ridge_sun.w)*bank.w;
    if(power<.002) VERTEX=vec3(.0);
}

void fragment(){
    float z=textureLod(scene_depth,SCREEN_UV,.0).r;
    if(z<=.0 || power<.002) discard;
    vec4 back=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,z,1.);
    vec3 p=(mat3(INV_VIEW_MATRIX)*(back.xyz/back.w)+CAMERA_POSITION_WORLD-center)/bank.z;
    vec3 dir=ridge_sun.xyz;
    vec2 span=limits(p,dir);
    if(span.y<=span.x || p.y< -1.37) discard;
    float sum=.0;
    float stride=(span.y-span.x)/8.;
    for(int i=0;i<8;i++){
        vec3 raw=p+dir*(span.x+(float(i)+.5)*stride);
        vec3 h=above_grade(raw);
        if(h.y<.0) continue;
        vec3 q=moving_coordinate(h);
        vec4 w=curl(q*.523+vec3(bank.x*.0081,.0,-bank.x*.021));
        float thick=shape(h,w,curl(q+.106*w.xyz));
        sum+=smoothstep(-.139,.346,thick)*soften(raw);
    }
    float under=(1.-exp(-1.71*stride*sum))*power;
    ALBEDO=vec3(1.)-vec3(.424,.398,.331)*under;
    ALPHA=1.;
}
