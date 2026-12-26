// [FICTIONAL] The common silhouette is advected in world coordinates.
// Animation comes only from the fixed match clock, including during a hold.
global uniform vec4 ridge_sun;
global uniform vec4 ridge_key;
global uniform vec4 ridge_fill;
global uniform vec4 ridge_air;
uniform sampler3D turbulence : filter_linear, repeat_enable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
instance uniform vec4 bank : instance_index(0); // age, seed, radius, opacity
instance uniform vec4 feed : instance_index(1); // source in world XZ relative to centre, feed rate, samples
instance uniform vec3 grade : instance_index(2);
const vec3 LOW=vec3(-1.74,-.69,-1.6);
const vec3 HIGH=vec3(1.91,1.96,1.63);
const vec3 WIND=vec3(1.,.0,.32);

vec4 curl(vec3 q){
    return textureLod(turbulence,q,.0)*2.-1.;
}
vec2 limits(vec3 origin,vec3 axis){
    vec3 recip=1./mix(axis,vec3(.00001),lessThan(abs(axis),vec3(.00001)));
    vec3 a=(LOW-origin)*recip;
    vec3 b=(HIGH-origin)*recip;
    vec3 near_point=min(a,b), far_point=max(a,b);
    return vec2(max(.0,max(near_point.x,max(near_point.y,near_point.z))),min(far_point.x,min(far_point.y,far_point.z)));
}
vec3 above_grade(vec3 p){
    return vec3(p.x,p.y-dot(grade.xy,p.xz),p.z);
}
// Low spreading layer, a lifted fold and a denser column over the source.
// Shear increases with height. No camera-facing cards or temporal noise.
vec3 moving_coordinate(vec3 p){
    // Cap the shear accumulated by a parcel. Unbounded shear stretches
    // the final curls into long parallel bands on a slow dissipation.
    float gust=.068*(1.-exp(-.476*bank.x))+.023*sin(bank.x*1.036+bank.y);
    float slide=bank.x*.051+gust*smoothstep(.0,1.31,p.y);
    return p*.344+bank.y*vec3(.542,.819,.226)-WIND*slide-vec3(.0,bank.x*.061,.0);
}
float shape(vec3 p,vec4 warp,vec4 f){
    vec3 q=p+warp.xyz*.224+f.yzx*.116;
    q.xz-=WIND.xz*.323*max(q.y,.0);
    vec2 origin=feed.xy/max(.05,bank.z);
    vec2 d=q.xz-origin*.45;
    float hill=.94-length(vec3(q.x*.953,(q.y-.215)*1.37,q.z));
    float roll=.79-length(vec3(d.x,(q.y-.661)*.93,d.y*1.25));
    float fountain=(.228+.16*max(.0,q.y))*feed.z-length(d+vec2(.054,.021)*f.zx);
    float cap=1.24-q.y+.179*warp.w;
    float edge=max(hill,roll*.891);
    edge=max(edge,min(fountain*1.52,cap));
    float base=1.-smoothstep(-.01,.84,q.y);
    edge=max(edge,(1.142-length(q.xz))*.761-(1.-base)*.71);
    // Erosion travels into the body as the feed shuts off. Detached
    // pockets retain their own light and advect with the original field.
    float erosion=grade.z*(.713-.433*f.z-.512*warp.x);
    return edge+.332*f.w+.196*warp.w-erosion;
}
float soften(vec3 p){
    float floor_edge=smoothstep(-.513,-.051,p.y);
    vec3 rim=smoothstep(LOW,LOW+vec3(.19,.13,.19),p)*(1.-smoothstep(HIGH-vec3(.25,.25,.25),HIGH,p));
    return floor_edge*rim.x*rim.y*rim.z;
}
