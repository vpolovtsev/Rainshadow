shader_type spatial;
// [FICTIONAL] Fine grains detach in a broken trail, followed by a low
// fan at first contact. Each speck has thickness and catches field light.
render_mode skip_vertex_transform, cull_disabled, diffuse_burley;
#include "res://code/atmos/trajectory.gdshaderinc"
global uniform float field_time;
global uniform float wetness;
varying flat vec3 tone;

void vertex(){
    float duration=COLOR.r*2.;
    float dt=field_time-INSTANCE_CUSTOM.w;
    float seed=COLOR.g;
    vec2 picks=fract(UV2+vec2(seed,COLOR.a*.79));
    vec2 pattern=fract(UV+vec2(COLOR.a*.413,seed*.73));
    float span=.153+.171*picks.y;
    float fall=pattern.x;
    bool impact=fall>.57;
    float release_at=duration*(impact ? 1. : .097+.853*fall);
    float age=dt-release_at;
    float lifetime=impact ? span : duration-release_at+span*.28;
    float t=clamp(age/lifetime,0.,1.);
    vec3 arc=INSTANCE_CUSTOM.xyz;
    float angle=pattern.y*6.2831853+3.4*picks.y;
    vec2 heading=normalize(vec2(.0001,.0002)-arc.xz);
    vec2 axis=vec2(cos(angle),sin(angle));
    vec3 drift=vec3(0.);
    float size=.0031+.0097*picks.x*picks.x;
    if(impact){
        drift.xz=(axis+.52*heading)*(.102+.32*picks.y)*t*(1.29-.29*t);
        drift.y=.034+4.905*span*span*t*(1.-t)-.043*t*t;
        size*=.79;
    }else{
        // Diverge continuously, initially matching the clod's velocity.
        drift=bank_offset(arc,duration,clamp(dt/duration,0.,1.));
        drift.xz+=(axis-.36*heading)*t*t*(.08+.41*picks.y);
        drift.y+=.018+.57*t*t*(1.-t)*(.35+picks.y);
    }
    bool frost=COLOR.b<.08;
    bool sand=COLOR.b>.12 && COLOR.b<.38;
    bool sealed=COLOR.b>.73;
    vec3 dark=vec3(.046,.026,.015);
    vec3 pale=vec3(.179,.112,.063);
    if(frost){dark=vec3(.128,.121,.105);pale=vec3(.691,.744,.813);}
    if(sand){dark=vec3(.145,.089,.049);pale=vec3(.397,.279,.159);}
    if(sealed){dark=vec3(.026,.026,.027);pale=vec3(.154,.137,.118);}
    tone=mix(dark,pale,pattern.y)*(1.-.27*wetness);
    float fade=smoothstep(0.,.031,age)*(1.-smoothstep(.68,1.,t));
    if(!frost && picks.x<.43*wetness) fade=0.;
    vec3 spot=MODEL_MATRIX[3].xyz+drift;
    fade*=smoothstep(.18,.46,distance(spot,CAMERA_POSITION_WORLD));
    float roll=6.1*seed+age*(8.+18.*picks.y);
    mat2 spin=mat2(vec2(cos(roll),sin(roll)),vec2(-sin(roll),cos(roll)));
    vec3 local=VERTEX;
    local.xy=spin*local.xy;
    local.yz=spin*local.yz;
    NORMAL=mat3(VIEW_MATRIX)*normalize(local);
    VERTEX=fade>.001 ? (VIEW_MATRIX*vec4(spot+local*size*fade,1.)).xyz : vec3(0.,0.,1.);
}

void fragment(){
    ALBEDO=tone;
    ROUGHNESS=.94-.31*wetness;
    SPECULAR=.18;
}
