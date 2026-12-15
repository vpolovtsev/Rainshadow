shader_type spatial;
// [FICTIONAL] Hard flakes retain a relatively smooth upper seal and a
// porous broken side. All surface detail turns with its supporting flake.
render_mode cull_disabled, diffuse_burley;
global uniform float wetness;
global uniform float field_time;
uniform sampler2DArray deposits : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray scree : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D heights : filter_linear_mipmap, repeat_enable;
uniform bool powder=false;
varying vec3 local;
varying float tone;

void vertex() {
    vec3 rand=INSTANCE_CUSTOM.yzw;
    float t=clamp((field_time-INSTANCE_CUSTOM.x-.049*rand.z)/(.19+.126*rand.y),.0,1.);
    float arch=4.*t*(1.-t);
    float jiggle=sin(dot(VERTEX.xz,vec2(14.83,13.71))+rand.x*19.7);
    if (UV2.x>1.5) {
        // Pin the supported heel. Clear the broken course with the nose.
        float over=smoothstep(-.04,.32,VERTEX.z);
        float roll=sin(VERTEX.x*23.+rand.y*17.2+VERTEX.z*2.47);
        VERTEX.z+=(.062*jiggle+.031*roll)*over;
        VERTEX.y+=.014*roll*over;
        local=mat3(MODEL_MATRIX)*VERTEX+rand*7.87;
        tone=.775+.32*rand.z;
        VERTEX.y+=.021*arch-.14*(1.-smoothstep(0.,.31,t));
    } else {
        float span=length(MODEL_MATRIX[2].xyz);
        float large=smoothstep(.07,.28,span);
        float tilt=mix(.28,.13,large)*arch*(rand.y-.19);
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
}

// [FICTIONAL] Sample the true face after the vertex deformations. A
// change of plane at the adjoining triangle must not affect the mip.
vec2 chart(vec3 p,vec3 n) {
    return n.y>=max(n.x,n.z)?p.xz:vec2(n.x>=n.z?p.z:p.x,p.y);
}

void fragment() {
    vec3 dx=dFdx(local);
    vec3 dy=dFdy(local);
    vec3 n=abs(cross(dx,dy));
    vec2 profile=chart(local,n);
    vec2 u=chart(dx,n);
    vec2 v=chart(dy,n);
    vec2 p=profile/3.27;
    vec4 surface=textureGrad(deposits,vec3(p,7.),u/3.27,v/3.27);
    vec4 wear=textureGrad(detail,vec3(p,7.),u/3.27,v/3.27);
    vec4 rock=textureGrad(gravel,vec3(profile*2.427,3.),u*2.427,v*2.427);
    vec4 stone=textureGrad(scree,vec3(profile*2.427,3.),u*2.427,v*2.427);
    vec4 smear=textureGrad(heights,profile*.641,u*.641,v*.641);
    vec3 tar=surface.rgb*vec3(.418,.42,.464)*(.536+.74*smear.b);
    float mineral=dot(rock.rgb,vec3(.275,.562,.163));
    float rubble=smoothstep(.336,.71,stone.a+.178*(smear.a-.5));
    vec3 inclusion=mix(vec3(mineral),rock.rgb,.455)*(.364+.359*smear.a);
    vec3 grit=mix(tar*.666,inclusion,rubble*(.38+.52*rock.a));
    vec3 face=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
    if(dot(face,VIEW)<.0) face=-face;

    float cap=clamp(UV2.x,.0,1.);
    float open=.51+.49*smoothstep(.023,.963,UV2.y);
    vec3 finish=mix(grit,tar,cap);
    if(UV2.x>1.5) {
        float band=floor(UV2.x+.5);
        cap=band==2.?1.:.0;
        if(band==2.) finish=tar;
        if(band==3.) finish=tar*.756+grit*.193;
        if(band==4.) finish=grit;
        if(band==5.) finish=grit*.545;
        if(band==6.) finish=mix(inclusion,grit,.418);
        open=(band==5.?.455:band==4.?.95:1.)*UV2.y;
    }
    vec3 loose=mix(vec3(.042,.033,.026),vec3(.11,.093,.068),smear.b);
    finish=mix(finish,loose,smoothstep(.679,.914,smear.a+.162*(tone-.91))*.722);
    finish*=tone*(.41+.59*open)*(1.-wetness*.39);
    if(powder) finish=mix(finish,vec3(.5,.56,.64),.14*open*smear.b);
    vec2 slope=mix((stone.rg-.5)*1.838,(wear.rg-.5)*2.089,cap)+.514*(smear.rg-.5);
    vec3 x=dFdx(VERTEX);
    vec3 y=dFdy(VERTEX);
    float side=sign(u.x*v.y-u.y*v.x);
    vec3 tangent=x*v.y-y*u.y;
    vec3 across=y*u.x-x*v.x;
    tangent*=side*inversesqrt(max(dot(tangent,tangent),1.e-18));
    across*=side*inversesqrt(max(dot(across,across),1.e-18));
    NORMAL=normalize(face+tangent*slope.x+across*slope.y);
    ALBEDO=finish;
    AO=(.53+.47*open)*mix(.86+.14*rock.a,surface.a,cap);
    ROUGHNESS=mix(.89,.52+.39*wear.b,cap)-.36*wetness;
    SPECULAR=.17+.04*cap;
}
