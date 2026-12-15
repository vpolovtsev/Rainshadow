// [FICTIONAL] The luminous volume and its shadow share the same
// wind, moving field, age, region of support and depth bounds.
global uniform vec4 ridge_sun;
global uniform vec4 ridge_key;
global uniform vec4 ridge_air;
global uniform vec4 ridge_fill;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D turbulence : filter_linear, repeat_enable;
instance uniform vec4 plume : instance_index(0);
instance uniform vec4 fuel : instance_index(1);
instance uniform vec2 draft : instance_index(2);
const float FLOOR=-.83;
const float GROW=.397;

void plane_hit(float p, float d, float limit, inout vec2 span){
    float t=(limit-p)/(abs(d)<.000001?.000001:d);
    if(d<-.000001) span.x=max(span.x,t);
    else span.y=min(span.y,t);
}

vec3 bend(vec3 q){
    return vec3(q.x-q.y*draft.x,q.y,q.z-q.y*draft.y);
}

vec2 segment(vec3 p,vec3 d,float limit){
    vec2 span=vec2(.0,limit);
    float width=2.33*plume.z;
    plane_hit(p.y,d.y,plume.w,span);
    plane_hit(-p.y,-d.y,-FLOOR,span);
    plane_hit(p.x-p.y*GROW,d.x-d.y*GROW,width,span);
    plane_hit(-p.x-p.y*GROW,-d.x-d.y*GROW,width,span);
    plane_hit(p.z-p.y*GROW,d.z-d.y*GROW,width,span);
    plane_hit(-p.z-p.y*GROW,-d.z-d.y*GROW,width,span);
    return span;
}

// R, G, B carry a soft curl. A is a folded scalar field. A smaller
// moving octave splits up the edge of the broad rolls without adding
// an exposure pattern to the image.
vec4 flow(vec3 position){
    return textureLod(turbulence,position,.0)*2.-1.;
}

vec3 rolling(vec3 p,float altitude,float time,vec3 drift){
    // Stretch the three axes together so each lifted roll stays round.
    float roll=1./(1.+.071*altitude);
    float loft=log(1.+.071*altitude)*14.08451;
    return vec3(p.x*roll,loft-time*2.67,p.z*roll)*.149+drift;
}
vec4 coarse(vec3 q,float time){
    return flow(q*.564+vec3(.0,.032*time,.0));
}
float ceiling_fade(float y){
    return 1.-smoothstep(.68,.998,y/plume.w);
}
