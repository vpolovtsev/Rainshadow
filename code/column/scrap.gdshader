shader_type spatial;
// [FICTIONAL] Interior metal and the underside of separated game turrets.
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D scale_map : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float tint : instance_index(0);
varying vec3 local;
varying vec3 outward;

void vertex(){
    local=VERTEX;
    outward=NORMAL;
}
void fragment(){
    vec3 n=normalize(outward);
    vec3 w=n*n;
    w*=w;
    w/=max(.0001,w.x+w.y+w.z);
    vec3 q=local*vec3(1.297,-1.297,1.297)+tint;
    vec4 x=texture(scale_map,q.zy);
    vec4 y=texture(scale_map,q.xz);
    vec4 z=texture(scale_map,q.xy);
    vec4 grit=x*w.x+y*w.y+z*w.z;
    vec3 slope=vec3(.0,.502-x.g,x.r-.502)*w.x+
               vec3(y.r-.502,.0,y.g-.502)*w.y+
               vec3(z.r-.502,.502-z.g,.0)*w.z;
    vec3 groove=mat3(VIEW_MATRIX*MODEL_MATRIX)*slope;
    NORMAL=normalize((FRONT_FACING?NORMAL:-NORMAL)+1.034*groove);
    float deep=1.-smoothstep(-.612,-.036,local.y);
    float scale=smoothstep(.34,.87,grit.a+.28*(.5-grit.b));
    vec3 stain=mix(vec3(.68,.531,.44),vec3(1.03,.99,.946),scale);
    ALBEDO=COLOR.rgb*stain*(.48+1.09*grit.b)*(.98-.3*deep);
    ROUGHNESS=clamp(.881+.154*deep-.379*grit.b+.129*(1.-scale),.381,.976);
    METALLIC=.19+.52*scale*(1.-.783*deep);
    SPECULAR=.32+.19*scale;
}
