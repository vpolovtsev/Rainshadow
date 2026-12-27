shader_type spatial;
// [FICTIONAL] The same extinction dims visible surfaces down-sun
// from the screen. The ray starts on the real receiver.
render_mode blend_mul, unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/screen_light.gdshaderinc"
varying flat vec3 center;
varying flat float power;

void vertex(){
    center=MODEL_MATRIX[3].xyz;
    float y=mix(-.881,.5,VERTEX.y+.5)*region.y;
    vec3 sun=ridge_sun.xyz;
    vec2 sweep=(.5*region.y-y)*sun.xz/max(.18,sun.y);
    VERTEX.y=y;
    VERTEX.xz=VERTEX.xz*(region.xz+abs(sweep))-.5*sweep;
    power=smoothstep(.064,.35,sun.y)*smoothstep(.23,2.24,ridge_sun.w);
    if(power<.002)VERTEX=vec3(.0);
}

void fragment(){
    float z=textureLod(scene_depth,SCREEN_UV,.0).r;
    if(z<=.0 || power<.002)discard;
    vec4 back=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,z,1.);
    vec3 p=(mat3(INV_VIEW_MATRIX)*(back.xyz/back.w)+CAMERA_POSITION_WORLD-center)/region.xyz+.5;
    vec3 dir=ridge_sun.xyz/region.xyz;
    vec2 span=interval(p,dir);
    if(span.y<=span.x || p.y<-.376)discard;
    int count=lattice.w>50.?17:11;
    float stride=(span.y-span.x)/float(count);
    float sum=.0;
    for(int i=0;i<count;i++){
        vec3 at=p+dir*(span.x+(float(i)+.5)*stride);
        sum+=optics(at).r*stride;
        if(sum>6.)break;
    }
    float under=(1.-exp(-.684*sum))*power;
    ALBEDO=vec3(1.)-vec3(.542,.493,.421)*under;
    ALPHA=1.;
}
