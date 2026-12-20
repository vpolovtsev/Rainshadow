shader_type spatial;
// [FICTIONAL] A very brief luminous pocket travelling through a shared
// turbulence field. The effect lives in the world after the gun withdraws.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D turbulence : filter_linear, repeat_enable;
instance uniform vec4 burst : instance_index(0);
instance uniform float footprint : instance_index(1) = 1.;
varying flat vec3 eye;
varying vec3 place;
const vec3 half_box=vec3(2.76,2.76,3.54);

void vertex(){
    VERTEX=VERTEX*2.*half_box;
    place=VERTEX;
    VERTEX*=footprint;
    eye=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)/footprint;
}

vec4 eddy(vec3 q) {
    return textureLod(turbulence,q,.0)*2.-1.;
}

void fragment(){
    vec3 ray=normalize(place-eye);
    vec3 inv=1./mix(ray,vec3(.00001),lessThan(abs(ray),vec3(.00001)));
    vec3 u=(-half_box-eye)*inv;
    vec3 v=( half_box-eye)*inv;
    vec3 low=min(u,v);
    float start=max(.0,max(low.x,max(low.y,low.z)));
    vec3 high=max(u,v);
    float finish=min(high.x,min(high.y,high.z));
    float z=textureLod(scene_depth,SCREEN_UV,.0).r;
    vec4 back=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,z,1.);
    float stop=min(finish,length(back.xyz)/(max(.000001,back.w)*footprint));
    if(stop<=start) discard;
    float age=burst.x;
    float grow=1.-exp(-6.4*age);
    bool pale=burst.w<0.;
    float radius=pale?.26+.314*grow:.49+grow*.81;
    float offset=pale?.34+.615*grow:.79+.97*grow+.45*age;
    vec3 drift=vec3(.92,.32,.81)*burst.y+vec3(.0,-.063*age,.176*age);
    float step_size=(finish-start)/burst.z;
    float room=1.;
    vec3 emission=vec3(.0);
    for(int i=0;i<32;++i){
        float t=start+step_size*float(i);
        if(t>=stop || room<.011) break;
        float w=min(step_size,stop-t);
        vec3 p=eye+ray*(t+.5*w);
        float forward=1.57-p.z;
        p.z=forward-offset;
        p.y-=.22*age;
        p/=radius;
        if(footprint<.5) p.xy*=1.91;
        float core=length(p*vec3(1.,1.22,.71));
        if(core>=2.09) continue;
        vec3 q=p*.154+drift;
        vec4 curl=eddy(q*.81);
        vec4 billow=eddy(q*2.09+.11*curl.xyz+age*.092);
        vec4 fines=eddy(q.yzx*4.29-.067*billow.yzx);
        vec3 roll=p+.423*curl.yzw+.153*billow.xyz;
        float lobe=length(roll*vec3(1.,1.16,.74));
        float breaks=.42*curl.x+.37*billow.w+.245*fines.x;
        float heat=1.-lobe+breaks+.21*(1.-age);
        // The first exposure connects the cloud to the muzzle. The
        // connection fades first, leaving separate curling fingers.
        float stem=1.-length(p.xy)*2.84-abs(forward-.62)*.92;
        heat=max(heat,stem+breaks*.53-1.96*age);
        if(footprint<.5) heat-=.95*smoothstep(.0,.77,age);
        heat-=.83*smoothstep(.3,1.,age);
        float density=smoothstep(-.19,.52,heat)*(1.-smoothstep(1.58,2.09,core));
        float glow=(1.-exp(-density*w*2.46))*room;
        vec3 warm=mix(vec3(1.,.052,.004),vec3(1.,.295,.023),smoothstep(-.2,.57,heat));
        vec3 color=mix(warm,vec3(1.,.91,.617),smoothstep(.59,1.19,heat));
        if(pale) color=mix(color,vec3(1.,.866,.715),.79);
        emission+=glow*color*(1.23+15.8*smoothstep(-.31,.91,heat));
        room-=glow;
    }
    float opacity=(1.-room)*(1.-smoothstep(.33,1.,age));
    if(opacity<.003) discard;
    // Unshaded volume passes write their integrated radiance directly.
    ALBEDO=emission*abs(burst.w)/max(.001,1.-room);
    ALPHA=opacity;
}
