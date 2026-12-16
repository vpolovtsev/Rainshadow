shader_type spatial;
// [FICTIONAL] Broken crust with blue shade in the undercut, shaded
// grains and dirt on the torn underside. One mesh per active half.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2DArray photos : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray detail : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float wetness;
instance uniform float opacity=1.;
varying vec4 noise_id;
varying vec3 local_point;
varying vec3 across;
varying vec3 along;

void vertex(){
    noise_id=INSTANCE_CUSTOM;
    // Chip edges have different breaks even on two equal pieces.
    float angle=atan(VERTEX.z,VERTEX.x);
    float nick=.095*sin(angle*3.+INSTANCE_CUSTOM.r*6.28)
            +.072*sin(angle*5.+INSTANCE_CUSTOM.g*6.28+VERTEX.y*2.);
    VERTEX.xz*=1.+nick;
    VERTEX.y+=nick*.41*length(VERTEX.xz);
    local_point=VERTEX;
    across=normalize(MODELVIEW_MATRIX[0].xyz);
    along=normalize(MODELVIEW_MATRIX[2].xyz);
    if(opacity<INSTANCE_CUSTOM.b) VERTEX=vec3(.0);
}

void fragment(){
    vec2 patch_uv=UV*.087+noise_id.xy*1.859;
    vec4 ice=texture(photos,vec3(patch_uv,4.));
    vec4 fine=texture(detail,vec3(patch_uv.yx*4.37,4.));
    vec2 relief=2.*fine.rg-1.;
    vec3 n=normalize(NORMAL);
    vec3 offset=across*relief.x+along*relief.y;
    n=normalize(n+.644*(offset-dot(n,offset)*n));
    float up=clamp(.37+.63*dot(n,VIEW_MATRIX[1].xyz),.0,1.);
    float top=smoothstep(-.47,.19,local_point.y+.147*(ice.a-.45));
    float grit=(1.-smoothstep(.41,.85,fine.w))*(.26+.63*noise_id.r);
    float pearl=smoothstep(.755,.94,fine.w);
    vec3 white=mix(vec3(.534,.608,.67),vec3(.861,.889,.912),fine.w);
    vec3 tint=mix(vec3(.6,.656,.693),vec3(.96,.977,1.),top);
    float exposed=mix(.738,1.,up);
    exposed*=.779+.154*noise_id.g+.081*noise_id.a;
    ALBEDO=mix(white,.975*ice.rgb,.281)*tint*exposed*(1.-.21*wetness-.284*grit);
    ROUGHNESS=clamp(.541+.36*fine.z-.277*wetness-.25*pearl,.264,.916);
    SPECULAR=.233+.227*pearl;
    AO=.551+.417*top;
    NORMAL=n;
}
