shader_type spatial;
// [FICTIONAL] Street paint, per-panel road dirt and stripped finishes.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://code/hamlet/fold.gdshaderinc"
#include "res://code/hamlet/parked_palette.gdshaderinc"
#include "res://code/column/lens.gdshaderinc"
uniform sampler2D enamel : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int region=0;
uniform bool frost=false;
varying flat float kind;
varying vec3 axis;
varying flat vec3 paint;

void vertex() {
    local=VERTEX;
    axis=NORMAL;
    porch=squeeze.x>.0 ? shade_origin : MODEL_MATRIX[3].xz;
    group=UV2.x;
    kind=UV2.y-120.;
    paint=kerb_colour(porch,region);
    vec3 damage;
    VERTEX=fold_car(VERTEX,UV2,damage);
    wear=damage;
}

void fragment() {
    int m=int(kind+.5);
    float seed=kerb_age(porch);
    float loss=wear.x;
    float crush=wear.y;
    vec3 view_dx=dFdx(VERTEX),view_dy=dFdy(VERTEX);
    vec3 n=normalize(NORMAL);
    if(dot(n,VIEW)<.0) n=-n;
    if(loss>.0) {
        vec3 bent=cross(view_dx,view_dy);
        bent*=inversesqrt(max(dot(bent,bent),1.e-19));
        if(dot(bent,n)<.0) bent=-bent;
        n=normalize(mix(n,bent,loss*(.344+.507*crush)));
    }
    float span=max(length(view_dx),length(view_dy));
    vec3 w=abs(axis);
    w*=w; w*=w;
    w/=max(.0001,dot(w,vec3(1.)));
    vec3 coord=local*.763+vec3(seed*2.04,seed,0.);
    vec4 peel=texture(enamel,coord.zy)*w.x+texture(enamel,coord.xz)*w.y+texture(enamel,coord.xy)*w.z;
    vec2 grain=peel.rg-.5;
    vec3 d=vec3(0.,grain.y,grain.x)*w.x+vec3(grain.x,0.,grain.y)*w.y+vec3(grain.x,grain.y,0.)*w.z;
    float age=peel.b-.51;
    float lower=1.-smoothstep(.19,.56+.45*seed,local.y+age*.61);
    float grime=clamp(lower*(.58+.71*age)+.13*seed+.21*(peel.a-.5),0.,1.);
    float road=region==3?.69:(region==2?.32:.48);
    float water=wetness*(.53+.47*max(axis.y,.0));
    float gloss=.0;
    float metal=.036;
    float rough=.621;
    float response=.25;
    vec3 c=COLOR.rgb*COLOR.rgb;
    if(m==0) {
        c*=paint*(1.14+.088*age);
        metal=.271;
        rough=.218+seed*.089;
        gloss=.112;
        response=.124;
    } else if(m==2) {
        // The dark shoulder, tread blocks and bead have different roughness.
        vec2 q=vec2(local.x*43.,(local.z+local.y)*36.);
        float tread=smoothstep(.171,.33,abs(fract(q.y+abs(fract(q.x*.27)-.5)*1.2)-.5));
        float block=(1.-smoothstep(.48,.88,w.x))*(1.-smoothstep(.004,.036,span))*tread;
        c*=.83+.72*block+.22*age;
        response=1.11;
        rough=.799;
    } else if(m==3||m==10||m==9){
        metal=m==9?.96:.731;
        rough=m==9?.092:(m==10?.431:.299);
        gloss=m==9?.76:.197;
    } else if(m==4||m==5) {
        vec2 q=2.*UV-1.;
        vec2 center=q;
        if(m==4) {
            center.x=q.x<.205 ? (q.x+.397)*1.49 : (q.x-.599)*2.44;
            center.y-=.051*sin(3.12*UV.x);
        }
        float pixel=max(length(dFdx(center)),length(dFdy(center)));
        vec3 flute=ribs(center,m==4?1.27:1.92,1.-smoothstep(.015,.077,pixel),pixel,m==4);
        float cup=length(center+VIEW.xy*.162+flute.xy*.47);
        float bowl=.5+.5*cos(cup*13.89);
        float rim=1.-smoothstep(.82,.999,max(abs(q.x),abs(q.y)));
        float shield=1.-smoothstep(.122,.181,cup);
        if(m==4) {
            float wall=smoothstep(.59,.74,cup)*(1.-smoothstep(.78,.884,cup));
            float reflectivity=.5+.5*sin(17.*q.y+2.11*q.x+flute.y);
            float clear=clamp(.115+.156*center.y+.085*bowl+.276*flute.z+.168*reflectivity,.0,.51);
            c*=.041+rim*clear*(1.-.83*shield);
            c+=vec3(.097,.111,.117)*wall*reflectivity;
            c*=.44+.51*smoothstep(.054,.192,abs(center.y-.35));
            n=normalize(n+vec3(.067*center.x,.135*center.y,0.));
        } else {
            c*=.172+rim*(.39+.2*bowl+flute.z+.171*q.y);
        }
        rough=.218;
        metal=.38;
        gloss=m==4?.134:.102;
        response=.09;
        n=normalize(n+vec3(flute.xy,.0));
    } else if(m==8) {
        // A blank registration with a faint border and unreadable ink.
        vec2 edge=min(UV,vec2(1.)-UV);
        float rim=smoothstep(.012,.033,min(edge.x,edge.y*.29));
        float x=UV.x*12.+.24;
        float stamp=fract(floor(x)*.764+seed*13.);
        float marks=step(.18,fract(x))*step(.24,edge.y)*step(.126,edge.x);
        marks*=step(.571,fract(1.41*UV.y+.26*stamp))+step(.75,fract(3.*x+stamp));
        c*=mix(.173,.621,rim)*(1.-.66*min(1.,marks));
        rough=.416;
    } else if(m==7) {
        rough=.91;
        c*=.538;
    }
    vec3 dust=region==3 ? vec3(.31,.229,.15) : vec3(.114,.096,.075);
    c=mix(c,dust*(.49+.55*peel.a),grime*road);
    if(loss>.0){
        float fleck=clamp(peel.a*.6+peel.b*.44+.21*wear.z,.0,1.);
        float bare=smoothstep(.39,.76,fleck+.211*crush);
        float scorch=clamp(.64*crush+.196+.116*wear.z+.16*peel.b,.0,1.);
        vec3 burn=vec3(.021,.016,.012)+vec3(.128,.047,.016)*fleck*fleck;
        vec3 shell=mix(c,vec3(.318,.277,.218)*(.51+peel.a),bare);
        if(m==2||m==1||m==7) shell=c*.61;
        if(m==4||m==5) shell=mix(shell,vec3(.012,.013,.014),smoothstep(.18,.66,crush+age));
        if(squeeze.x>.0) {
            // Folded paint exposes steel and chalk at the creases.
            float ridge=smoothstep(.48,.95,abs(wear.z)+age*.41);
            float marks=clamp(crush*1.37-.56+age*.311,.0,1.)*smoothstep(.28,1.14,local.y);
            vec3 rub=mix(c*(.947-.18*ridge),dust*(.764+.422*peel.a),.077*crush+marks*.485);
            float hairline=smoothstep(.904,1.,abs(wear.z)*(.83+.32*peel.a));
            if(m==0||m==3||m==10) {
                rub=mix(rub,vec3(.304,.281,.224),hairline*(.325+.358*fleck));
                metal=max(metal,hairline*.71);
            }
            c=mix(c,rub,loss);
        } else c=mix(c,mix(shell,burn,scorch),loss);
        rough=mix(rough,.826,loss);
        response+=loss*1.26;
        metal*=1.-.53*loss;
    }
    n=normalize(n+mat3(VIEW_MATRIX*MODEL_MATRIX)*d*response);
    vec3 reflected=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
    float fresnel=pow(1.-clamp(dot(VIEW,n),.0,1.),4.);
    if(frost) c=mix(c,vec3(.573,.616,.644),smoothstep(.37,.95,axis.y+age)*.53);
    if(gloss>.001) EMISSION=kerb_sky(reflected)*gloss*(.45+fresnel*1.78)*(1.-grime*.62)*(1.-loss*.931);
    NORMAL=n;
    ALBEDO=c*(1.-water*.176);
    ROUGHNESS=clamp(rough+age*.079+grime*.243-water*.166,.088,.95);
    METALLIC=metal;
    SPECULAR=.347;
}
