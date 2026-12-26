// [FICTIONAL] One light field for the visible column and its moving shadow.
// The grain field moves through the roll. No screen-space noise or clock.
global uniform vec4 ridge_sun;
global uniform vec4 ridge_key;
global uniform vec4 ridge_fill;
global uniform vec4 ridge_air;
uniform sampler3D turbulence : filter_linear, repeat_enable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
varying flat vec4 wake;
varying flat vec3 span;
varying flat vec3 toward;
varying flat vec3 seed;
const vec3 low=vec3(-1.34,-.88,-1.38);
const vec3 high=vec3(1.34,1.45,1.32);

vec2 interval(vec3 eye, vec3 ray){
    vec3 inv=1./mix(ray,vec3(.00001),lessThan(abs(ray),vec3(.00001)));
    vec3 l=(low-eye)*inv;
    vec3 h=(high-eye)*inv;
    vec3 front=min(l,h),back=max(l,h);
    return vec2(max(.0,max(front.x,max(front.y,front.z))),min(back.x,min(back.y,back.z)));
}

vec4 gust(vec3 q){
    return textureLod(turbulence,q,.0)*2.-1.;
}

// Air rolls over an edge and back under the denser, warmer underside.
vec3 rolling(vec3 p,mat2 spin){
    p.yz-=vec2(.12,.077);
    p.yz=spin*p.yz;
    return p*vec3(.441,.496,.513)+seed+wake.x*vec3(.014,-.048,-.076);
}

float density(vec3 p,vec4 large,vec4 teeth){
    vec3 d=p+.227*large.xyz+.094*teeth.yzx;
    float foot=.874-length(vec3(d.x,d.y*1.37+.151,d.z*.91+.161));
    float head=.733-length(vec3(.87*d.x,d.y-.257,d.z-.194));
    float core=max(foot,head)+.277*large.w+.237*teeth.w;
    core-=smoothstep(.46,1.,wake.y)*(.514+.181*large.y);
    float bound=smoothstep(-.826,-.398,p.y)*(1.-smoothstep(.934,1.393,p.y));
    bound*=1.-smoothstep(.967,1.673,dot(p.xz,p.xz));
    return smoothstep(-.248,.371,core)*(.591+.619*max(core,.0))*bound;
}
