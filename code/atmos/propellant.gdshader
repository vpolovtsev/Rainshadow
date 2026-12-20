shader_type spatial;
// [FICTIONAL] The first exposure follows the tube. Separate drifting
// clouds spill across the frame and kick up a delayed dust sheet below.
// The scene depth clips the volume against the gun, cover and terrain.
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
    float sweep=1.-exp(-6.2*t);
    float drift=1.-exp(-1.1*t);
    half_box=vec3(4.4+7.91*sweep+4.57*drift,
                  grade.x*.5+3.2+3.82*sweep+3.54*drift,
                  4.15+5.31*sweep+4.41*drift);
    center=vec3(.0,grade.x*.5+1.03+2.27*sweep+2.37*drift,-1.46-1.36*sweep);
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
    float rise=weather.z;
    vec3 axis=vec3(.0,rise,-sqrt(max(.0,1.-rise*rise)));
    vec3 normal=vec3(.0,-axis.z,axis.y);
    float sweep=1.-exp(-6.2*t);
    float drift=1.-exp(-1.1*t);
    float jet=1.-exp(-10.4*t);
    float drop=1.-exp(-2.92*max(.0,t-.106));
    float dispersion=1.-smoothstep(.72,4.38,t);
    float opacity=dispersion*(1.12-.827*drift);
    float crest=.53+1.58*drift;
    float wash=smoothstep(.096,.36,t)*(1.-smoothstep(.67,3.8,t))*grade.w;
    vec3 wind=vec3(weather.x,.0,weather.y)*t*(.82+.38*drift);
    vec3 mouth=vec3(.0,grade.x,.0);
    vec3 plume=mouth+vec3(.0,.71*t+.46*drift,.0);
    vec3 front=plume+axis*(.443+3.37*jet+2.474*drift);
    vec3 right=plume-axis*(.72*jet+.57*drift)-normal*(.27*sweep+.53*drift);
    float span_x=.48+7.06*(1.-exp(-7.41*t))+1.13*drift;
    vec3 wing_size=vec3(.69+1.263*sweep+1.74*drift,
                        .162+1.025*sweep+1.233*drift,
                        .237+1.156*sweep+1.26*drift);
    vec3 fwd_size=vec3(.19+1.08*sweep+1.52*drift,
                       .19+1.12*sweep+1.52*drift,
                       .46+1.794*sweep+2.12*drift);
    float trail_width=.154+.194*sweep+.551*drift;
    float side_width=.173+.441*sweep+.89*drift;
    float weaken=1.-.873*smoothstep(.147,1.24,t);
    float whim=.09*sin(seed*18.6);
    vec3 offset=vec3(.19,.73,.379)*seed;
    float scatter=pow(max(dot(ray,sun),.0),5.);
    vec3 direct=ridge_key.rgb*ridge_sun.w*.31831;
    vec3 tint=vec3(.668,.715,.77);
    float interval=(finish-start)/pocket.z;
    float room=1.;
    vec3 visible=vec3(.0);

    for(int i=0;i<44;++i){
        float d=start+float(i)*interval;
        if(d>=stop || room<.012) break;
        float span=min(stop-d,interval);
        vec3 local=eye+ray*(d+.5*span);
        float h=local.y-dot(local.xz,grade.yz);
        if(h<-1.42) continue;
        vec3 p=local-wind;
        vec3 f=p-front;
        vec3 l=p-right;
        float arm_t=abs(l.x)/span_x;
        l.x*=1.+whim*sign(p.x);
        l.y+=min(arm_t,1.38)*(1.22*sweep+2.49*drift+whim*p.x);
        vec3 a=vec3(f.x,dot(f,normal),dot(f,axis))/fwd_size;
        vec3 b=vec3(abs(l.x)-span_x,l.y,l.z)/wing_size;
        float r2=min(dot(a,a),dot(b,b));
        float sheet=length((p.xz+vec2(.0,.48))*vec2(1.,1.193));
        float wave=(sheet-.62-6.63*drop)/(.72+1.82*drop);
        float across=abs(p.x);
        vec3 stem=p-plume;
        float ahead=dot(stem,axis);
        float k=length(vec2(stem.x,dot(stem,normal)))/trail_width;
        float j=length(l.yz)/(side_width*(.67+.693*arm_t));
        bool soil=abs(wave)<1.74 && h<3.04*crest && wash>.009;
        bool bridge=(k<1.61 && ahead>-.92 && dot(f,axis)<.0) ||
                    (j<1.6 && across<span_x);
        if(r2>3.43 && !soil && !bridge) continue;

        // The smaller rolls ride on top of large vortices. Signed
        // coordinates keep the two arms independent as they separate.
        float wing=smoothstep(-1.46,1.46,dot(a,a)-dot(b,b));
        vec3 q=p-vec3(.0,.66*t,.0);
        q-=axis*(jet+drift)*1.31*(1.-wing);
        q.x-=wing*clamp(p.x,-1.,1.)*(sweep+drift)*.857;
        q*=.179/(.83+.12*sweep+.41*drift);
        vec4 base=field(q*.56+offset);
        vec3 turn=q+base.xyz*.114+offset.zxy+vec3(.0,-.072,.036)*t;
        vec4 rolls=field(turn);
        vec4 fine=field((q+.061*rolls.yzw)*2.84+offset.yzx+vec3(.061,-.085,.08)*t);
        float breaks=.362*base.w+.326*rolls.w+.24*fine.w;
        vec3 bend=.338*base.yzx+.165*rolls.zxy;
        float face=length(a+bend*1.147);
        float arm=length(b+bend.zxy*1.371);
        float shape=1.-min(face,arm)+breaks;
        float smoke=smoothstep(-.246,.513,shape)*(1.-smoothstep(1.97,3.43,r2));
        smoke*=mix(1.44,weaken,wing);
        // A tapered streak between each head and the lip outlives the
        // first hard edge of the plumes. Keep continuity across their axes.
        float neck=1.-smoothstep(.12,1.73,t);
        float forward=(1.-smoothstep(.23,1.61,k-.613*breaks))*smoothstep(-.92,.43,ahead);
        forward*=1.-smoothstep(-1.1,.0,dot(f,axis));
        float shoulder=(1.-smoothstep(.18,1.6,j-.944*breaks))*(1.-smoothstep(.78,1.,arm_t));
        shoulder*=weaken*(1.14+.64*rolls.y+.355*fine.x);
        float gas=opacity*(smoke+1.374*neck*max(shoulder,forward));

        float v=h/crest-.55+.618*bend.y;
        float wall=1.-length(vec2(wave+bend.x+v*.23,v))+.966*breaks;
        float dust=smoothstep(-.31,.46,wall)*(1.-smoothstep(1.27,1.74,abs(wave)));
        dust*=smoothstep(-1.24,.16,h)*(1.-smoothstep(1.76,3.04,h/crest));
        dust*=wash*(.9-.26*drift);
        float density=gas+dust;
        if(density<.003) continue;
        // Shade the folds using a second look toward the sun. Darker
        // light in the core breaks up the chalky centres in direct light.
        float shadow=field(turn+sun*.14).w;
        vec3 lip=mix(vec3(a.x,.0,.0)+a.y*normal+a.z*axis,
                     vec3(sign(p.x)*b.x,b.yz),wing);
        float open=clamp(.39+.37*dot(lip,sun)+.51*(rolls.w-shadow)+.15*fine.x,.0,1.);
        float clear=exp(-density*1.89);
        vec3 fill=ridge_fill.rgb*(.54+.21*clear+.179*smoothstep(.0,4.,h));
        vec3 key=direct*(.176+.63*open+.298*clear+.391*scatter);
        vec3 soil_color=ground.rgb*(.62+.273*clear);
        // Warm rim on the side nearest the key, cool grey on the
        // lee side. A change in camera azimuth cannot flip the shade.
        float shadow_side=clamp(p.x*sun.x*.174,-.614,.317)*wing;
        vec3 lit=tint*(1.+shadow_side+.153*rolls.y+.089*fine.y);
        vec3 light=(fill+key)*(lit*gas+soil_color*dust)/density;
        float absorbed=room*(1.-exp(-density*span*1.418));
        visible+=light*absorbed;
        room-=absorbed;
    }
    float alpha=1.-room;
    if(alpha<.003) discard;
    ALBEDO=mix(visible/alpha,ridge_air.rgb,1.-exp(-ridge_air.w*start));
    ALPHA=alpha;
}
