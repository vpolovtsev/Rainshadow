shader_type spatial;
// [FICTIONAL] Side-lit surface dust. A short sunward sample separates
// the pale crest from the material shielded by that crest.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/wake.gdshaderinc"
#include "res://code/atmos/dust_light.gdshaderinc"
uniform vec3 pigment : source_color;
uniform float samples=18.;
varying vec3 rear;
varying flat vec3 local_eye;
varying flat vec3 tint;
varying flat vec3 sun_step;

void vertex(){
    wake=INSTANCE_CUSTOM;
    span=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
    mat3 axis=transpose(mat3(MODEL_MATRIX[0].xyz/span.x,MODEL_MATRIX[1].xyz/span.y,MODEL_MATRIX[2].xyz/span.z));
    toward=axis*ridge_sun.xyz;
    seed=vec3(.229,.834,.619)*fract(wake.w)*9.719;
    local_eye=axis*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)/span;
    sun_step=normalize(toward/span)*.268;
    rear=mix(low,high,VERTEX+.5);
    VERTEX=rear;
    tint=(wake.w>1.?vec3(.638,.708,.769):pigment)*(.886+.241*fract(wake.w));
}

void fragment(){
    vec3 ray=normalize(rear-local_eye);
    vec2 range=interval(local_eye,ray);
    float meters=length(ray*span);
    float depth=textureLod(scene_depth,SCREEN_UV,.0).r;
    vec4 scene=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,depth,1.);
    float end=min(range.y,length(scene.xyz)/max(.000001,scene.w)/meters);
    if(end<=range.x)discard;
    // Integrate to the nearest visible surface even at low resolution.
    // Very short runs use a few well-spaced samples along the part
    // of the ray in front of terrain. The contact remains continuous.
    bool coarse=samples<7.;
    float stride=((coarse?end:range.y)-range.x)/samples;
    float angle=wake.x*.837;
    mat2 spin=mat2(vec2(cos(angle),-sin(angle)),vec2(sin(angle),cos(angle)));
    float forward=dust_forward(dot(normalize(ray*span),toward));
    vec3 sun=ridge_key.rgb*ridge_sun.w*(.231+forward);
    vec3 light=vec3(.0);
    float left=1.;
    for(int i=0;i<26;i++){
        float t=range.x+stride*float(i);
        if(t>=end||left<.009)break;
        float ds=min(stride,end-t);
        vec3 p=local_eye+ray*(t+.5*ds);
        if(dot(p.xz,p.xz)>1.676||p.y<-.826||p.y>1.393)continue;
        vec3 q=rolling(p,spin);
        vec4 v=gust(q*.572+wake.x*vec3(-.011,-.105,.036));
        q+=v.zxy*.137;
        vec4 a=gust(q);
        float rho=density(p,v,a);
        if(rho<.002)continue;
        float shield=rho;
        float rim=.31*dot(p,toward);
        if(coarse){
            rim+=.223*(a.w-v.w);
        }else{
            vec4 fine=gust(q*3.117+.106*a.zxy-wake.x*vec3(.114,.063,-.281));
            rho=max(.0,rho*(1.+.55*fine.w));
            vec3 along=p+sun_step;
            vec4 over=gust(rolling(along,spin)+v.zxy*.137);
            shield=density(along,v,over);
            rim+=.53*(a.w-over.w)+.22*fine.w;
        }
        float high_side=smoothstep(-.423,.947,p.y+.167*v.w);
        float reach=smoothstep(-.57,.582,.168+.622*high_side-.891*shield+rim);
        vec3 direct=sun*(.087+.884*reach+.214*high_side);
        vec3 sky=ridge_fill.rgb*(.327+.437*high_side+.147*reach);
        float alpha=1.-exp(-2.66*ds*wake.z*rho);
        light+=(direct+sky)*tint*alpha*left;
        left*=1.-alpha;
    }
    if(left>.998)discard;
    ALBEDO=mix(light/(1.-left),ridge_air.rgb,1.-exp(-ridge_air.w*range.x*meters));
    ALPHA=1.-left;
}
