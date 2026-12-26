shader_type spatial;
// [FICTIONAL] A rolling, translucent puff at the lip and a slower wisp
// in its wake. Distances and timing are camera effects only.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
global uniform vec4 ridge_sun;
global uniform vec4 ridge_key;
global uniform vec4 ridge_air;
global uniform vec4 ridge_fill;
uniform sampler3D turbulence : filter_linear,repeat_enable;
uniform sampler2D scene_depth : hint_depth_texture,filter_nearest,repeat_disable;
instance uniform vec4 cue : instance_index(0);
instance uniform vec4 flow : instance_index(1);
instance uniform vec3 up : instance_index(2);
varying flat vec3 eye;
varying flat vec3 sun;
varying flat vec3 center;
varying flat vec3 half_box;
varying vec3 place;

void vertex(){
    float t=cue.x;
    float spread=1.-exp(-2.98*t);
    center=(flow.xyz*t+up*(.19*t*t)+vec3(.0,.0,-.48*spread))*cue.z;
    half_box=vec3(.22+.62*spread,.22+.61*spread,.372+.97*spread)*cue.z;
    VERTEX=center+VERTEX*2.*half_box;
    place=VERTEX;
    mat3 local=transpose(mat3(MODEL_MATRIX));
    eye=local*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
    sun=local*ridge_sun.xyz;
}

vec4 field(vec3 q) {
    return textureLod(turbulence,q,.0)*2.-1.;
}

void fragment(){
    vec3 ray=normalize(place-eye);
    vec3 inv=1./mix(ray,vec3(.00001),lessThan(abs(ray),vec3(.00001)));
    vec3 a=(center-half_box-eye)*inv;
    vec3 b=(center+half_box-eye)*inv;
    vec3 lo=min(a,b),hi=max(a,b);
    float first=max(.0,max(lo.x,max(lo.y,lo.z)));
    float last=min(hi.x,min(hi.y,hi.z));
    float depth=textureLod(scene_depth,SCREEN_UV,.0).r;
    vec4 scene=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,depth,1.);
    last=min(last,length(scene.xyz)/max(.000001,scene.w));
    if(last<=first) discard;
    float t=cue.x;
    float push=1.-exp(-9.1*t);
    float travel=1.-exp(-3.1*t);
    float step_m=(last-first)/cue.w;
    vec3 offset=vec3(.97,.483,.231)*cue.y;
    float radius=.029+.105*push+.167*travel;
    float weight=(.297+.703*push)*(1.-smoothstep(.077,.96,t))*flow.w;
    float transmitted=1.;
    vec3 color=vec3(.0);
    vec3 direct=ridge_key.rgb*ridge_sun.w*.31831;
    float forward=pow(max(.0,dot(ray,sun)),6.);
    for(int i=0;i<28;++i){
        if(float(i)>=cue.w) break;
        float depth_m=first+(float(i)+.5)*step_m;
        vec3 p=(eye+ray*depth_m)/cue.z;
        vec3 local=p-flow.xyz*t-up*(.19*t*t);
        vec3 lead=local+vec3(.0,.0,.092+.344*push+.286*travel);
        vec3 wake=p-flow.xyz*t*.67-up*(.36*t*t+.09*t)+vec3(.0,.0,.064+.29*travel);
        if(dot(lead,lead)>1.1 && dot(wake,wake)>.57) continue;
        vec3 q=lead/(radius*5.4)+offset;
        vec4 curl=field(q-up*t*.22);
        vec4 roll=field(q*1.73+curl.xyz*.167-t*.27);
        lead+=radius*(.517*curl.yzw+.238*roll.xyz);
        wake+=radius*(.181*curl.wyx+.31*roll.xyz);
        float leading=length(lead*vec3(1.,1.,.644))/radius;
        float behind=length(wake*vec3(1.46,1.13,.79))/radius;
        float air=1.-min(leading,behind+.117);
        float density=smoothstep(-.34,.641,air+.58*curl.x+.389*roll.w);
        if(density<.001)continue;
        float facing=clamp(.53+.317*dot(sun,lead)/radius+.218*curl.z,.09,1.);
        vec3 light=vec3(.741,.758,.766)*(ridge_fill.rgb*.94+direct*(.31+.683*facing+.36*forward));
        light+=vec3(1.,.381,.064)*exp(-41.*t)*1.13;
        float alpha=1.-exp(-density*step_m*weight/(radius*cue.z));
        color+=light*(transmitted*alpha);
        transmitted*=1.-alpha;
    }
    float opacity=1.-transmitted;
    if(opacity<.002)discard;
    ALBEDO=mix(color/opacity,ridge_air.rgb,1.-exp(-ridge_air.w*first));
    ALPHA=opacity;
}
