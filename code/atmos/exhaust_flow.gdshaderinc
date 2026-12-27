// [FICTIONAL] A compact 3D velocity field, shared by the two lens
// passes and the shadow. The coordinates rotate with the moving air.
global uniform vec4 ridge_sun;
global uniform vec4 ridge_key;
global uniform vec4 ridge_fill;
global uniform vec4 ridge_air;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D turbulence : filter_linear, repeat_enable;

varying flat vec4 stream;
varying flat vec3 style;
varying flat vec3 extent;
varying flat vec3 sunward;
varying flat vec3 roof;

vec2 outer(vec3 p,vec3 dir){
    float v=-dot(p,dir);
    vec3 r=p+dir*v;
    float c=1.-dot(r,r);
    if(c<=.0)return vec2(.0);
    return vec2(max(.0,v-sqrt(c)),v+sqrt(c));
}

vec4 roll(vec3 p,bool detail){
    float age=stream.y;
    float spin=stream.x;
    vec3 origin=vec3(.836,.141,.507)*style.x*9.6;
    vec3 c=p*.267+origin-roof*spin*.059-vec3(.0,.0,spin*.038);
    // Pull the top over and leave a thinner, trailing strand.
    vec3 angle=cross(roof,p)*(1.-age)*.086;
    vec4 a=textureLod(turbulence,c+angle,.0)*2.-1.;
    vec4 b=textureLod(turbulence,c*2.063+.111*a.xyz-roof*.103*age,.0)*2.-1.;
    // The edge is a torn surface. Leave space inside the ellipsoid
    // for filaments to roll past each other without a round cutout.
    vec3 rib=p+.311*a.xyz+.162*b.zxy;
    float body=.717-length(rib)+.474*a.w+.179*b.w;
    float curl=b.x;
    if(detail){
        vec4 f=textureLod(turbulence,c*4.81+.173*b.xyz+age*vec3(.24,-.31,.12),.0)*2.-1.;
        body+=.138*f.w;
        curl+=.64*f.z;
    }
    float skin=1.-smoothstep(.558,1.,dot(p,p));
    float amount=skin*smoothstep(-.139,.446,body)*max(.012,.866+.362*b.w+.319*a.x);
    return vec4(amount,body,curl,a.z);
}
