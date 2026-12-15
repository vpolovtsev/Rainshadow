shader_type spatial;
// [FICTIONAL] Sweep the original tyre through a table of 33 cross sections.
// Local height stays in world metres. Colour and grit travel with the rubber.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://code/column/soil.gdshaderinc"
#include "res://code/column/pressure.gdshaderinc"
instance uniform float release_weight : instance_index(3) = 0.;

global uniform float wetness;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D movement : filter_nearest, repeat_disable;
const bool belt=false;
const bool loose_rubber=true;
const vec4 scar=vec4(0.);
const bool pneumatic=true;
const vec3 enamel=vec3(.173,.154,.106);
varying vec3 texel;
varying float weather;
varying float loading;
varying float burnout;
varying float contact;
varying float bruise;
varying vec3 tooth_u;
varying vec3 tooth_v;

vec4 curve(int col,int row,float weight){
    vec4 a=texelFetch(movement,ivec2(col,row),0);
    vec4 b=texelFetch(movement,ivec2(col+1,row),0);
    return mix(a,b,weight);
}
void vertex(){
    float u=clamp(UV.x,0.,1.);
    float index=u*32.;
    int i=min(31,int(index));
    float w=index-float(i);
    int j=INSTANCE_ID*3;
    vec4 crown=curve(i,j,w);
    vec4 across=curve(i,j+1,w);
    vec4 rim=curve(i,j+2,w);
    vec3 tangent=normalize(cross(across.xyz,rim.xyz))*length(rim.xyz);
    vec2 radial=vec2(cos(u*6.2831853),sin(u*6.2831853));
    vec2 arc=vec2(-radial.y,radial.x);
    tooth_u=normalize(mat3(MODELVIEW_MATRIX)*-tangent);
    tooth_v=normalize(mat3(MODELVIEW_MATRIX)*-rim.xyz);
    texel=VERTEX;
    weather=INSTANCE_CUSTOM.x;
    loading=INSTANCE_CUSTOM.y>.5?pickup.y:pickup.x;
    burnout=across.w;
    float held_contact=0.;
    float original=0.;
    vec4 load_set=texelFetch(movement,ivec2(INSTANCE_ID,textureSize(movement,0).y-1),0);
    // Unload the contact patch as the wheel comes up. The cut in
    // the sidewall travels with the lettering throughout the roll.
    if (release_weight>.0 || load_set.z>.0) {
        vec3 prior=pressure_shape(VERTEX,load_set.xy,0.,load_set.z,load_set.w,held_contact,original);
        VERTEX=mix(VERTEX,prior,release_weight);
    }
    vec3 p=across.xyz*VERTEX.x+rim.xyz*(dot(VERTEX.yz,radial)-.91);
    p+=tangent*dot(VERTEX.yz,arc);
    if (UV.y>.35) p*=smoothstep(.0,.58,rim.w);
    VERTEX=crown.xyz+p;
    contact=1.-smoothstep(.0,.11,VERTEX.y-crown.w);
    VERTEX.y=max(VERTEX.y,crown.w);
    contact=mix(contact,held_contact,release_weight);
    bruise=max(original,rim.w*(1.-smoothstep(.005,.082,min(u,1.-u))));
    vec3 n=across.xyz*NORMAL.x/max(.001,dot(across.xyz,across.xyz));
    n+=(rim.xyz*dot(NORMAL.yz,radial)+tangent*dot(NORMAL.yz,arc))/max(.001,dot(rim.xyz,rim.xyz));
    NORMAL=normalize(n);
}
#include "res://code/column/tyre.gdshaderinc"
