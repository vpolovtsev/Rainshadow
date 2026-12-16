shader_type spatial;
// [FICTIONAL] Flecks from an intermittent release bend with the moving
// column and lose colour as they cool. No sampling of display time.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/plume.gdshaderinc"
varying flat vec3 coal;

vec3 track(float t,vec2 outflow,float speed,float drop,float turn,float angle,float drift){
    float lift=1.-exp(-t*1.96);
    float high=speed*lift+.76*t-drop*t*t;
    float p=turn*t+angle;
    float sway=sin(p+turn*.37)*.37;
    float time=plume.x-t;
    vec2 loop=vec2(cos(p),sin(p));
    vec2 wind=draft*(high*.76+drift*t);
    vec2 rim=outflow*(.47+drift*(.48+lift*1.04));
    vec2 gust=vec2(.41*sin(time*5.72+angle*.45)+.38*cos(time*3.7),.45*cos(time*4.14));
    vec2 foot=wind+rim+lift*(loop*(.37+.15*drift)+gust);
    return vec3(foot.x,high-.17+lift*sway,foot.y);
}

// Integrate to the eye across the same tilted hull used for the main
// pass. Near flecks can shine through thin smoke along a broken edge.
float reveal(vec3 pos,vec3 toward,float dist){
    vec3 p=bend(pos);
    vec3 d=bend(toward);
    vec2 clip=segment(p,d,dist);
    if (clip.y<=clip.x) return 1.;
    float step_size=(clip.y-clip.x)/6.;
    float depth=.0;
    vec3 drift=plume.y*vec3(.193,.291,.443);
    for(int i=0;i<6;i++){
        vec3 q=p+d*(clip.x+(float(i)+.5)*step_size);
        float radius=1.06*plume.z+.192*max(.0,q.y);
        vec3 field=rolling(q,max(q.y,.0),plume.x,drift);
        vec4 curl=coarse(field,plume.x);
        vec4 b=flow(field+.094*curl.xyz);
        float edge=length(q.xz/radius+.33*curl.xz+.147*b.zx);
        float density=1.-edge+.37*b.w+.26*curl.w;
        float soot=smoothstep(.11,2.,q.y)*fuel.y;
        float flame=fuel.x*(1.-smoothstep(.38,2.61,q.y));
        depth+=smoothstep(-.16,.47,density)*ceiling_fade(q.y)*(soot+flame);
    }
    return exp(-1.71*step_size*depth);
}

void vertex(){
    float time=plume.x;
    float phase=plume.y;
    // A few tight gusts followed by quieter, independent grains.
    float interval=2.14+.49*COLOR.g;
    float offset=mix(UV2.x*interval,.17+.26*UV2.y,1.-step(.26,UV2.x));
    offset+=.075*sin(phase+COLOR.a*5.1);
    float wave=floor((time-offset)/interval);
    float age=time-offset-wave*interval;
    vec4 pick=fract(COLOR+wave*vec4(.316,.713,.523,.192)+phase*vec4(.217,.137,.423,.619));
    float life=.41+pick.a*(.76+.874*UV2.y);
    float dim=1.-smoothstep(.38,1.,age/life);
    float spark=smoothstep(.0,.042,age)*dim*fuel.x*fuel.z;
    coal=vec3(.0);
    if (wave<.0 || spark<.012 || pick.g>fuel.x*1.41){
        VERTEX=vec3(.0);
    }else{
        float az=6.283185*pick.x+.77*sin(4.8*(time-age)+phase);
        vec2 outflow=vec2(cos(az),sin(az));
        float speed=1.63+pick.y*4.18;
        float drop=.31+pick.b*1.96;
        float turn=mix(3.71,6.86,UV2.y)*sign(COLOR.a-.5);
        float drift=.35+1.57*COLOR.b;
        float trail=.009+.017*pick.b;
        vec3 point=track(age,outflow,speed,drop,turn,az,drift);
        vec3 prev=track(age-trail,outflow,speed,drop,turn,az,drift);
        vec3 line=point-prev;
        vec3 eye=CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz;
        vec3 ray=eye-point;
        float d=length(ray);
        ray/=max(.0001,d);
        float survive=reveal(point,ray,d);
        vec3 perp=cross(ray,line);
        vec3 side=perp*inversesqrt(max(dot(perp,perp),.0000001));
        vec3 head=cross(side,ray);
        float size=.0036+.0092*pow(pick.b,2.);
        float width=max(size,.00057*d);
        spark*=smoothstep(.32,.64,d)*smoothstep(-.22,.25,point.y)*survive*size/width;
        spark*=smoothstep(-.17,.34,sin(age*32.7+pick.r*55.))*.62+.38;
        float hot=smoothstep(.18,.94,dim*(.57+pick.a*.6));
        coal=mix(vec3(3.31,.146,.009),vec3(11.79,3.39,.193),hot)*spark;
        vec3 mid=track(age-UV.y*trail,outflow,speed,drop,turn,az,drift);
        VERTEX=mid+width*(side*UV.x+head*(1.-2.*UV.y));
    }
}

void fragment(){
    float strip=1.-smoothstep(.03,1.,abs(UV.x));
    float head=smoothstep(.0,.24,UV.y)*(1.-smoothstep(.28,1.,UV.y));
    ALBEDO=coal*strip*head;
    ALPHA=1.;
}
