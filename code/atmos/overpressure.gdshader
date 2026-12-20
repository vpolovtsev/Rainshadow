shader_type spatial;
// [FICTIONAL] Short-lived turbulent exhaust and a separate, slower wall
// of airborne soil. All dimensions and timing are for the on-screen shot.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
global uniform vec4 ridge_sun;
global uniform vec4 ridge_key;
global uniform vec4 ridge_air;
global uniform vec4 ridge_fill;
uniform sampler3D turbulence : filter_linear, repeat_enable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
instance uniform vec4 pocket : instance_index(0);
instance uniform vec4 ground : instance_index(1);
instance uniform vec4 grade : instance_index(2);
instance uniform vec4 weather : instance_index(3);
varying flat vec3 eye;
varying flat vec3 sun;
varying vec3 place;
varying flat vec3 half_box;
varying flat vec3 center;

void vertex(){
    float t=pocket.x;
    float outward=1.-exp(-2.*t);
    float push=1.-exp(-3.1*t);
    half_box=vec3(4.5+8.2*outward,4.15+4.52*outward,5.9+6.02*push);
    center=vec3(.0,1.6+1.7*outward,-1.32-1.17*push);
    VERTEX=center+VERTEX*2.*half_box;
    place=VERTEX;
    mat3 inv=transpose(mat3(MODEL_MATRIX));
    eye=inv*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
    sun=inv*ridge_sun.xyz;
}

vec4 field(vec3 p) {
    return textureLod(turbulence,p,.0)*2.-1.;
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
    float stop=min(finish,length(back.xyz)/max(.000001,back.w));
    if(stop<=start) discard;

    float t=pocket.x;
    float seed=pocket.y;
    float count=clamp((finish-start)*2.64,9.,pocket.z);
    float interval=(finish-start)/count;
    float push=1.-exp(-3.1*t);
    float sweep=1.-exp(-2.04*t);
    float lift=1.-exp(-1.25*t);
    float slab=1.-exp(-2.67*t);
    float kick=smoothstep(.018,.132,t);
    float hot=1.-smoothstep(.012,.118,t);
    float linger=(1.-smoothstep(.36,3.15,t))*smoothstep(.031,.23,t);
    float fade=(1.-smoothstep(.7,3.52,t))*kick;
    float height=grade.x;
    float sideways=1.32+5.4*sweep;
    vec3 reach=vec3(1.54+1.7*slab,1.41+1.63*slab,1.71+3.1*slab);
    vec3 middle=vec3(.0,height+1.42*lift,-1.39-3.08*push);
    vec3 wind=vec3(weather.x,.0,weather.y)*t*(.67+.33*sweep);
    vec3 offset=vec3(.19,.73,.379)*seed;
    vec3 direct=ridge_key.rgb*ridge_sun.w*.31831;
    float scatter=pow(max(dot(ray,sun),.0),5.);
    float room=1.;
    vec3 visible=vec3(.0);
    for(int i=0;i<40;++i){
        float d=start+float(i)*interval;
        if(d>=stop || room<.016) break;
        float span=min(stop-d,interval);
        vec3 local=eye+ray*(d+.5*span);
        float rise=local.y-dot(local.xz,grade.yz);
        if(rise<-1.5) continue;
        vec3 p=local-wind;
        vec3 plume=(p-middle)/reach;
        float radial=length(vec2(p.x,.78*(p.z+1.)));
        float ahead=abs(p.z+1.)/(3.27+3.2*sweep);
        float width=1.69+1.74*slab;
        float trough=(radial-sideways)/width;
        float cloud=length(plume);
        float crest=1.17+1.22*lift;
        // A cheap support bound avoids fetching the volume over empty sky.
        if(cloud>1.85 && (abs(trough)>1.71 || rise>3.23*crest || ahead>1.7)) continue;

        // Faster divergence close to the muzzle. Stretch the eddies on
        // their own trajectories so the small curls travel with the front.
        vec3 q=p;
        float front=smoothstep(.94,3.,rise);
        q.z+=front*push*2.06;
        q.y-=1.04*lift+.324*t;
        q.xz/=1.+.32*sweep;
        q*=.162/(1.+.18*lift);
        vec4 primary=field(q*.53+offset);
        vec3 curl=primary.xyz*.117;
        vec4 rolls=field(q+curl+offset.zxy+vec3(.0,-.064,.043)*t);
        vec4 fine=field((q+.064*rolls.xyz)*2.62+offset.yzx+vec3(-.056,-.069,.036)*t);
        float breaks=.37*primary.w+.28*rolls.w+.19*fine.w;
        vec3 bend=.35*primary.yzx+.19*rolls.zxy;
        float shape=length(plume+bend);
        float holes=1.-shape+breaks;
        float gas=smoothstep(-.18,.53,holes)*(1.-smoothstep(1.31,1.85,cloud));
        gas*=linger*(.91-.57*lift);
        // Faster low sheet under the ascending centre. The upper crest
        // trails the initial ground front and curls over the thinner skirt.
        float dy=rise/crest-.56+1.04*bend.y;
        float skirt=smoothstep(-1.04,.23,rise);
        float body=length(vec2(trough+.21*dy+bend.x,dy*.877));
        float wall=smoothstep(-.25,.53,1.-body+breaks);
        float floor_layer=(1.-smoothstep(.14,.79,rise))*(1.-smoothstep(.51,1.18,abs(trough*.67)));
        float silt=wall*(.81+.21*rolls.w+.16*fine.x)+.27*floor_layer;
        silt*=skirt*(1.-smoothstep(.78,1.51,ahead))*(1.-smoothstep(1.29,1.71,abs(trough)));
        silt*=fade*grade.w*(.58+.42*(1.-lift))*(1.-smoothstep(1.17,2.22,dy));
        float opacity=gas+silt;
        if(opacity<.003) continue;
        // Sample the field in the key direction for a lit lip and a shaded
        // inner face. The crest receives more sky than the compact core.
        float key_noise=field(q+.16*sun+curl+offset.zxy+vec3(.0,-.064,.043)*t).w;
        float edge=clamp(dot(plume,sun)*.33+.42*(rolls.w-key_noise)+.32,.0,1.);
        float cover=exp(-opacity*1.44);
        vec3 fill=ridge_fill.rgb*(.49+.32*cover+.16*front);
        vec3 key=direct*(.28+.53*edge+.29*cover+.37*scatter);
        vec3 dust=ground.rgb*(.44+.32*smoothstep(.0,2.3,rise)+.229*cover);
        vec3 pigment=(gas*mix(vec3(.591,.636,.677),dust,min(.81,.96*grade.w))+silt*dust)/opacity;
        vec3 light=pigment*(key+fill);
        vec3 flash=local-vec3(.0,height,-1.47);
        light+=vec3(1.,.379,.051)*(6.31*hot/(.37+dot(flash,flash)*.28));
        float absorbed=room*(1.-exp(-opacity*span*1.57));
        visible+=light*absorbed;
        room-=absorbed;
    }
    float alpha=1.-room;
    if(alpha<.003) discard;
    ALBEDO=mix(visible/alpha,ridge_air.rgb,1.-exp(-ridge_air.w*start));
    ALPHA=alpha;
}
