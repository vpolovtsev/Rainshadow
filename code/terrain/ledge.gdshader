shader_type spatial;
// [FICTIONAL] The lip has a returning underside with forked roots and
// loose inclusions. Small shifts come from the same field clock as debris.
render_mode cull_disabled,diffuse_burley;
global uniform float field_time;
global uniform float wetness;
uniform bool powder=false;
uniform sampler2DArray deposits : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D heights : filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 grain;
varying float occlusion;
varying float shade;
varying vec2 fill;

void vertex(){
    float dt=max(0.,field_time-INSTANCE_CUSTOM.x);
    vec3 state=INSTANCE_CUSTOM.yzw;
    float dist=length(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
    float show=1.-smoothstep(15.,22.,dist);
    bool root=UV2.x>.5 && UV2.x<1.5;
    bool blade=UV2.x>1.5 && UV2.x<2.5;
    float phase=VERTEX.x+state.x;
    float edge=smoothstep(-.014,.15,VERTEX.z);
    VERTEX.y+=.012*sin(phase*28.)+.009*cos(9.*phase+4.*state.y);
    VERTEX.z+=.021*sin(phase*19.)+.048*(state.y-.5)*edge;
    // The underside curls up, shakes once, then rests. The field speed
    // and pause state govern both this motion and the lighter blades.
    float rise=sin(min(3.14159,dt*10.5))*exp(-dt*3.8);
    float fold=rise*(.098+.102*state.y)-.084*(1.-smoothstep(0.,.135,dt));
    VERTEX.y+=edge*fold;
    if(blade || root){
        float wave=sin(4.3*field_time+state.z*41.+VERTEX.x*7.);
        float lag=sin(dt*17.+state.x)*exp(-dt*3.6);
        VERTEX.xz+=UV.x*UV.x*(vec2(.014,.006)*wave*(blade ? 1. : .26)+vec2(.041,.034)*lag);
    }
    VERTEX.y-=(1.-show)*.37;
    vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    grain=p+state*4.;
    float lip=smoothstep(-.119,.043,VERTEX.y);
    occlusion=.57+.43*lip;
    shade=state.z*.56+UV2.y*.44;
    fill=vec2(lip,edge);
    VERTEX*=show;
}

void fragment(){
    vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
    if(dot(n,VIEW)<0.) n=-n;
    bool root=UV2.x>.5 && UV2.x<1.5;
    bool blade=UV2.x>1.5 && UV2.x<2.5;
    vec3 color;
    if(blade || root){
        vec3 green=mix(vec3(.097,.116,.026),vec3(.264,.215,.075),shade);
        vec3 fibre=mix(vec3(.112,.059,.024),vec3(.411,.265,.132),shade);
        float side=abs(UV.y);
        color=(blade ? green : fibre)*(.46+.54*UV.x)*(.97+.21*side);
        vec3 axis=NORMAL;
        if(dot(axis,n)<0.) axis=-axis;
        n=normalize(n+.66*axis);
        if(powder && blade) color=mix(color,vec3(.637,.698,.725),.51*UV.x);
    }else{
        vec3 soft=normalize(NORMAL);
        n=normalize(n+soft*sign(dot(soft,n))*1.15);
        vec3 world=mat3(INV_VIEW_MATRIX)*n;
        vec3 w=world*world;
        w*=w;
        w/=max(dot(w,vec3(1.)),.001);
        vec3 q=grain*1.376;
        vec4 base=texture(deposits,vec3(q.zy,5.))*w.x+
                  texture(deposits,vec3(q.xz,5.))*w.y+
                  texture(deposits,vec3(q.xy,5.))*w.z;
        vec4 sand=texture(deposits,vec3(q.zy*.76,8.))*w.x+
                  texture(deposits,vec3(q.xz*.76,8.))*w.y+
                  texture(deposits,vec3(q.xy*.76,8.))*w.z;
        vec4 a=texture(heights,q.zy*1.21);
        vec4 b=texture(heights,q.xz*1.21);
        vec4 c=texture(heights,q.xy*1.21);
        vec4 chip=a*w.x+b*w.y+c*w.z;
        float speck=step(2.5,UV2.x);
        color=mix(base.rgb,sand.rgb,.33+.34*speck)*(.59+.69*base.a);
        color*=mix(vec3(.617,.563,.572),vec3(.588,.579,.61),fill.x);
        color*=clamp((.46+.726*chip.b)*(.74+.78*shade+.042*speck),.35,1.84);
        color*=.83+.17*smoothstep(-.52,.86,world.y);
        if(powder) color=mix(color,vec3(.577,.638,.694),fill.x*smoothstep(.18,.92,world.y)*.83);
        vec3 perturb=vec3(0.,a.g-.5,a.r-.5)*w.x+vec3(b.r-.5,0.,b.g-.5)*w.y+vec3(c.rg-.5,0.)*w.z;
        perturb-=world*dot(perturb,world);
        n=normalize(n+mat3(VIEW_MATRIX)*perturb*1.87);
    }
    ALBEDO=color*(1.-.31*wetness)*(.53+.47*occlusion);
    AO=occlusion;
    ROUGHNESS=.946-.23*wetness;
    SPECULAR=.144;
    NORMAL=n;
}
