// [FICTIONAL] Bounded integration common to the plume and its shadow.
global uniform vec4 ridge_sun;
global uniform vec4 ridge_key;
global uniform vec4 ridge_fill;
global uniform vec4 ridge_air;
uniform sampler3D field_light : filter_linear, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
instance uniform vec4 region : instance_index(0);
instance uniform vec4 lattice : instance_index(1);
instance uniform vec4 tile : instance_index(3);

vec2 interval(vec3 p,vec3 direction){
    vec3 recip=1./mix(direction,vec3(.000001),lessThan(abs(direction),vec3(.000001)));
    vec3 a=-p*recip;
    vec3 b=(1.-p)*recip;
    vec3 first=min(a,b),last=max(a,b);
    return vec2(max(.0,max(first.x,max(first.y,first.z))),min(last.x,min(last.y,last.z)));
}

vec4 optics(vec3 p){
    p=clamp(p,.5/lattice.xyz,1.-.5/lattice.xyz);
    p=p*tile.w+tile.xyz;
    p.z*=region.w;
    return textureLod(field_light,p,.0);
}
