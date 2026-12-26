shader_type spatial;
// [FICTIONAL] Dirt ploughed up by a shot. A low foot, a lifted curl
// on the advancing edge and smaller suspended grains in the slipstream.
// Each volume belongs to one sampled patch of earth. +Z points out.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

global uniform vec4 ridge_sun;
global uniform vec4 ridge_key;
global uniform vec4 ridge_fill;
global uniform vec4 ridge_air;
#include "res://code/atmos/dust_light.gdshaderinc"
uniform sampler3D turbulence : filter_linear, repeat_enable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 ochre : source_color;
uniform float samples=18.;

varying vec3 rear;
varying flat vec3 eye;
varying flat vec3 toward;
varying flat vec3 pitch;
varying flat vec4 cue;
varying flat vec3 pigment;
const vec3 lo=vec3(-1.36,-.83,-1.39);
const vec3 hi=vec3(1.36,1.42,1.33);

void vertex(){
    cue=INSTANCE_CUSTOM; // curl phase, settle fraction, opacity, random key + material
    vec3 scale=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
    mat3 axis=transpose(mat3(MODEL_MATRIX[0].xyz/scale.x,MODEL_MATRIX[1].xyz/scale.y,MODEL_MATRIX[2].xyz/scale.z));
    pitch=scale;
    toward=axis*ridge_sun.xyz;
    eye=axis*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)/scale;
    rear=mix(lo,hi,VERTEX+.5);
    VERTEX=rear;
    pigment=ochre;
    if(cue.w>=3.)pigment=vec3(.662,.712,.774);
    else if(cue.w>=2.)pigment=vec3(.383,.462,.471);
    else if(cue.w>=1.)pigment=mix(ochre,vec3(.067,.047,.032),.517);
    pigment*=.891+.24*fract(cue.w);
}

vec4 curl(vec3 p){
    return textureLod(turbulence,p,.0)*2.-1.;
}

void fragment(){
    vec3 ray=normalize(rear-eye);
    vec3 inv=1./mix(ray,vec3(.00001),lessThan(abs(ray),vec3(.00001)));
    vec3 a=(lo-eye)*inv;
    vec3 b=(hi-eye)*inv;
    vec3 near_pt=min(a,b), far_pt=max(a,b);
    float front=max(.0,max(near_pt.x,max(near_pt.y,near_pt.z)));
    float back=min(far_pt.x,min(far_pt.y,far_pt.z));
    float meters=length(ray*pitch);
    float z=textureLod(scene_depth,SCREEN_UV,.0).r;
    vec4 floor_at=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,z,1.);
    float end=min(back,length(floor_at.xyz)/max(.000001,floor_at.w)/meters);
    if(end<=front)discard;

    float dt=(back-front)/samples;
    vec3 seed=vec3(.385,.467,.593)*fract(cue.w)*9.933;
    float angle=cue.x*.781;
    mat2 roll=mat2(vec2(cos(angle),-sin(angle)),vec2(sin(angle),cos(angle)));
    float sunlight=ridge_sun.w;
    float forward=dust_forward(dot(normalize(ray*pitch),toward));
    vec3 sun=ridge_key.rgb*sunlight*(.237+.716*forward);
    vec3 sky=ridge_fill.rgb;
    vec3 light=vec3(.0);
    float remain=1.;
    for(int i=0;i<28;i++){
        float t=front+dt*float(i);
        if(t>=end || remain<.011)break;
        float step_size=min(dt,end-t);
        vec3 p=eye+ray*(t+.5*step_size);
        float width=dot(p.xz,p.xz);
        if(width>1.661 || p.y>1.293 || p.y<-.696)continue;
        vec3 q=p+vec3(.0,-.084,-.136);
        q.yz=roll*q.yz;
        q=q*vec3(.592,.437,.514)+seed;
        vec4 wind=curl(q*.596+vec3(.0,-.123,.068)*cue.x);
        q+=wind.yzx*.122;
        vec4 teeth=curl(q+vec3(.027,.094,-.013)*cue.x);
        vec3 d=p+.182*wind.xyz+.082*teeth.yzx;
        float outer=length(vec3(d.x*.98,d.y-.19,d.z-.218));
        float low=.883-length(vec3(d.x,d.y*1.61+.169,d.z*.91+.103));
        float curl_edge=.723-outer;
        float roughness=.259*teeth.w+.216*wind.w;
        float body=max(low,curl_edge)+roughness;
        if(body<-.387)continue;
        vec4 grain=curl(q*2.763+.068*teeth.zxy+cue.x*vec3(-.113,.032,-.164));
        body+=.165*grain.w;
        body-=smoothstep(.482,.994,cue.y)*(.568+.294*wind.y);
        float density=smoothstep(-.259,.39,body)*(.674+.694*max(body,.0));
        density*=smoothstep(-.696,-.442,p.y)*(1.-smoothstep(1.012,1.286,p.y));
        density*=1.-smoothstep(1.134,1.648,width);
        if(density<.003)continue;
        float facing=dot(toward,d);
        float top=smoothstep(-.421,.947,p.y+.194*wind.w);
        float rim=teeth.w-curl(q+toward*.133+vec3(.027,.094,-.013)*cue.x).w;
        float shade=smoothstep(-.383,.433,.444*facing-.64*body+.274*rim+.126*grain.w);
        vec3 direct=sun*(.164+.833*shade+.217*top);
        vec3 ambient=sky*(.411+.346*top+.16*shade);
        float opacity=1.-exp(-2.712*step_size*cue.z*density);
        light+=remain*opacity*(direct+ambient)*pigment;
        remain*=1.-opacity;
    }
    if(remain>.998)discard;
    ALBEDO=mix(light/(1.-remain),ridge_air.rgb,1.-exp(-ridge_air.w*front*meters));
    ALPHA=1.-remain;
}
