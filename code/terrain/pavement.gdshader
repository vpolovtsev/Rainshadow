shader_type spatial;
// [FICTIONAL] Hard flakes retain a relatively smooth upper seal and a
// porous broken side. All surface detail turns with its supporting flake.
render_mode cull_disabled, diffuse_burley;
global uniform float wetness;
global uniform float field_time;
uniform sampler2DArray deposits : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D heights : filter_linear_mipmap, repeat_enable;
uniform bool powder=false;
varying vec3 local;
varying float tone;

void vertex() {
    vec3 rand=INSTANCE_CUSTOM.yzw;
    float t=clamp((field_time-INSTANCE_CUSTOM.x-.049*rand.z)/(.19+.126*rand.y),.0,1.);
    float arch=4.*t*(1.-t);
    float span=length(MODEL_MATRIX[2].xyz);
    float large=smoothstep(.07,.28,span);
    float tilt=mix(.28,.13,large)*arch*(rand.y-.19);
    float jiggle=sin(dot(VERTEX.xz,vec2(14.83,13.71))+rand.x*19.7);
    VERTEX.xz*=1.+.168*jiggle+.097*rand.y;
    VERTEX.x+=VERTEX.z*(rand.z-.5)*.57;
    VERTEX.y+=.051*jiggle;
    float rim=dot(VERTEX.xz,vec2(1.,rand.z-.5));
    VERTEX.y+=rim*.126;
    local=mat3(MODEL_MATRIX)*VERTEX+rand*7.87;
    tone=.65+.57*rand.z;
    VERTEX.y+=tilt*VERTEX.z;
    VERTEX.y+=arch*(.55+1.32*rand.x)*(1.-.59*large)-(1.-smoothstep(.0,.21,t))*.71;
}

void fragment() {
    vec2 p=local.xz+local.y*vec2(.42,-.33);
    vec3 asphalt=texture(deposits,vec3(p*1.98,7.)).rgb;
    vec3 aggregate=texture(deposits,vec3(p*3.49,6.)).rgb;
    vec4 wear=texture(heights,p*2.51);
    float gray=dot(asphalt,vec3(.267,.61,.123));
    float ballast=dot(aggregate,vec3(.267,.61,.123));
    vec3 tar=vec3(.019,.021,.024)*(.37+4.23*gray);
    vec3 base=vec3(.035,.029,.026)*(.21+2.83*ballast);
    vec3 face=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
    if (dot(face,VIEW)<.0) face=-face;
    float open=smoothstep(.079,1.,UV2.y);
    float bright=smoothstep(.24,.63,ballast+.41*wear.a-.22)*(.61+.39*open);
    vec3 finish=mix(base,tar,UV2.x)+bright*vec3(.049,.047,.044);
    finish*=(.43+.62*open)*tone*(.57+.74*wear.b)*(1.-wetness*.36);
    if (powder) finish=mix(finish,vec3(.5,.56,.64),.14*open*wear.b);
    vec2 slope=(wear.rg-.5)*mix(1.28,.51,UV2.x);
    vec3 grit=mat3(VIEW_MATRIX)*vec3(slope.x,.0,slope.y);
    NORMAL=normalize(face+grit-face*dot(grit,face));
    ALBEDO=finish;
    AO=.54+.46*open;
    ROUGHNESS=.91-.069*UV2.x-.36*wetness;
    SPECULAR=.17+.04*UV2.x;
}
