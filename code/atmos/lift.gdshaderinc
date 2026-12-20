// [FICTIONAL] World-space volume shared by the two exposures. Clip the
// integration interval against the opaque depth buffer, including the
// truck. A camera can be inside the moving bounds during a close pass.
global uniform vec4 ridge_sun;
global uniform vec4 ridge_key;
global uniform vec4 ridge_air;
global uniform vec4 ridge_fill;
uniform sampler3D turbulence : filter_linear, repeat_enable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
instance uniform vec4 cue : instance_index(0);
instance uniform vec3 drift : instance_index(1);
varying flat vec3 eye;
varying flat vec3 sun;
varying vec3 place;
varying flat vec3 half_box;
varying flat vec3 center;

vec4 eddies(vec3 q){
    return 2.*textureLod(turbulence,q,.0)-1.;
}

vec2 limits(vec3 ray, vec2 pixel, mat4 projection) {
    vec3 inv=1./mix(ray,vec3(.00001),lessThan(abs(ray),vec3(.00001)));
    vec3 a=(center-half_box-eye)*inv;
    vec3 b=(center+half_box-eye)*inv;
    vec3 low=min(a,b);
    vec3 high=max(a,b);
    float first=max(.0,max(low.x,max(low.y,low.z)));
    float last=min(high.x,min(high.y,high.z));
    float depth=textureLod(scene_depth,pixel,.0).r;
    vec4 solid=projection*vec4(2.*pixel-1.,depth,1.);
    return vec2(first,min(last,length(solid.xyz)/max(.000001,solid.w)));
}

// Skylight scatters into the shade. A second lookup toward the key
// separates thin, bright frills from the dark overlap of larger lobes.
vec3 scattering(vec3 q, float billow, vec3 normal, float density, float forward){
    float shadow=eddies(q+sun*.119).w;
    float edge=clamp(.47+.383*dot(normal,sun)+.71*(billow-shadow),.0,1.);
    float gap=exp(-density*1.48);
    vec3 direct=ridge_key.rgb*ridge_sun.w*.31831;
    return ridge_fill.rgb*(.46+.286*gap+.27*edge)
           +direct*(.117+.678*edge+.32*gap+.47*forward);
}
