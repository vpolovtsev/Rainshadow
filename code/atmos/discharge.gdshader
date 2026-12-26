shader_type spatial;
// [FICTIONAL] A very brief luminous pocket travelling through a shared
// turbulence field. The effect lives in the world after the gun withdraws.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D turbulence : filter_linear, repeat_enable;
instance uniform vec4 burst : instance_index(0);
instance uniform float footprint : instance_index(1) = 1.;
instance uniform float ports : instance_index(2)=.0;
varying flat vec3 eye;
varying vec3 place;
varying flat vec3 center;
const vec3 half_box=vec3(2.76,2.76,3.54);

void vertex(){
    // The first exposure clings to the lip. In subsequent frames
    // the bright pocket breaks free and advances over the ground.
    float sweep=ports<.5 && burst.w>.0 ? smoothstep(.146,.917,burst.x) : .0;
    center=vec3(.0,.367,-2.36)*sweep;
    VERTEX=center+VERTEX*2.*half_box;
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
    vec3 u=(center-half_box-eye)*inv;
    vec3 v=(center+half_box-eye)*inv;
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
    bool small=ports>.5;
    float radius=pale?.328+.46*grow:(small?.54+grow*.821:.69+grow*1.145);
    float offset=pale?.22+.319*grow:(small?.51+.935*grow+.37*age:.743+1.05*grow+3.49*age);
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
        p.y-=(small?.22:.48)*age;
        p/=radius;
        if(small) p.xy*=1.717;
        if(pale) p.x*=.48;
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
        if(small) {
            // Short fingers divide at the lip. A dim gap separates
            // the next bright pocket from the first one.
            float theta=atan(p.y,p.x+.0001);
            float lobe_gain=pow(max(.0,cos(ports*theta+burst.y*1.37)),3.);
            float spoke=.866-abs(forward-.289)*2.73-length(p.xy)*.782+.322*breaks;
            // The source can still glint when the outer flame is
            // faint. Preserve the dark interval beyond the crown.
            float lip=1.34-abs(forward-.134)*5.39-length(p.xy)*1.97;
            heat=max(heat-.575*exp(-36.*pow(abs(forward-.746),2.)),
                max(lip,spoke+1.02*lobe_gain-.427));
            heat-=.719*smoothstep(.154,.873,age);
        }else if(pale){
            // Lateral light spreads into the twin clouds of exhaust.
            float twin=1.32-length(vec3((abs(p.x)-.663)*1.14,p.y*1.66,p.z*1.18));
            heat=max(heat*.71,twin+breaks-.41*age);
        }else{
            heat+=.167*curl.w+.097*billow.x;
        }
        heat-=.83*smoothstep(.3,1.,age);
        float density=smoothstep(-.19,.52,heat)*(1.-smoothstep(1.58,2.09,core));
        float glow=(1.-exp(-density*w*2.46))*room;
        vec3 warm=mix(vec3(1.,.052,.004),vec3(1.,.295,.023),smoothstep(-.2,.57,heat));
        vec3 color=mix(warm,vec3(1.,.91,.617),smoothstep(.59,1.19,heat));
        if(pale) color=mix(color,vec3(1.,.813,.65),.35);
        emission+=glow*color*(1.23+15.8*smoothstep(-.31,.91,heat));
        room-=glow;
    }
    float opacity=(1.-room)*(1.-smoothstep(.33,1.,age));
    if(opacity<.003) discard;
    // Unshaded volume passes write their integrated radiance directly.
    ALBEDO=emission*abs(burst.w)/max(.001,1.-room);
    ALPHA=opacity;
}
