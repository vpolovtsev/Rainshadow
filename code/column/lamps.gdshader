shader_type spatial;
// [FICTIONAL] The raised lenses share the cab's wear coordinates. The
// daylight dimmer affects the glass as well as the pool on the ground.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float wetness;
global uniform float roadlight;
global uniform float field_time;
#include "res://code/aftermath.gdshaderinc"
#include "res://code/column/crease.gdshaderinc"
#include "res://code/atmos/runoff.gdshaderinc"
instance uniform float patina : instance_index(0) = 0.;
instance uniform vec4 signals : instance_index(3) = vec4(.0);
instance uniform vec4 intact : instance_index(4) = vec4(1.);
uniform sampler2D tree_line : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray cracks : filter_linear_mipmap, repeat_disable;
varying flat int kind;
varying flat int side;
varying vec3 collar;
varying vec2 aperture;

void vertex() {
    rest_point=VERTEX;
    rest_axis=NORMAL;
    VERTEX=fold_body(VERTEX);
    kind=int(round(UV2.x));
    side=int(round(UV2.y));
    collar=COLOR.rgb;
    aperture=UV;
}

// Vertical flutes in a clear glass bowl change width between stamped
// bands. A fine concentric lens spreads the light behind coloured glass.
vec3 ribs(vec2 p, float aspect, float close, float aa, bool clear) {
    vec2 coord=p*vec2(aspect,1.);
    if(!clear) {
        float r=length(coord);
        float tooth=fract(r*11.91);
        float phase=tooth*6.283185307;
        float groove=.5+.5*cos(phase+.514*sin(phase));
        vec2 radial=coord/max(r,.047);
        float edge=smoothstep(.18,.91,r);
        float fineness=1.-smoothstep(.013,.06,aa*max(1.,aspect));
        return vec3(radial*(.048-.277*groove),(.29-.47*groove)*(1.-.18*edge))*fineness;
    }
    vec2 grid=coord*vec2(6.32,2.91);
    grid.x*=mix(.842,1.12,step(.336,p.y));
    float k=smoothstep(.32,.375,abs(p.y-.043));
    float facet=fract(grid.x+.5)-.5;
    float rib=.5+.5*cos(6.2831853*facet);
    float seam=smoothstep(.395,.496,abs(facet));
    float horizontal=smoothstep(.45,.496,abs(fract(grid.y+.5)-.5));
    float fineness=1.-smoothstep(.026,.101,aa*max(1.,aspect));
    vec2 tilt=vec2(.198*facet-.174*seam,.038*sin(grid.y*6.2831853));
    vec3 panel=vec3(tilt,.137*rib-.174*seam-.104*horizontal);
    float ring=sin(length((coord-vec2(.0,.052))*vec2(.95,1.28))*78.41);
    return panel*(.78+.19*k)*fineness+vec3(.027*coord*ring,.085*ring)*close*(1.-k);
}

void fragment() {
    vec2 q=aperture;
    vec2 du=dFdx(q), dv=dFdy(q);
    float pixel=max(length(dFdx(rest_point)),length(dFdy(rest_point)));
    float grain_size=max(length(du),length(dv));
    float close=1.-smoothstep(.016,.079,grain_size);
    bool head=kind==1;
    bool amber=kind==2 || kind==5;
    bool tail=kind==4 || kind==7;
    bool backing=kind==6;
    float connected=kind>=4 ? (side==0 ? intact.z : intact.w) : (side==0 ? intact.x : intact.y);
    float blink=side==0 ? signals.z : signals.w;
    vec2 local=rest_point.xy+rest_point.z*vec2(.117,.25);
    vec4 dirt=texture(grain,local*1.31+patina);
    mat3 axes=mat3(VIEW_MATRIX*MODEL_MATRIX);
    vec3 eye=transpose(axes)*VIEW;
    float facing=clamp(dot(NORMAL,VIEW),.0,1.);
    float edge=pow(1.-facing,4.);
    float wear=loss*(.69+.48*dirt.a);
    float night=clamp((roadlight-.28)*1.389,.0,1.);
    ALBEDO=vec3(.0);
    EMISSION=vec3(.0);
    METALLIC=.0;
    SPECULAR=.43;
    if(kind==0) {
        // Painted recess, turned rim and polished edge of the bezel.
        float metal=collar.y;
        ALBEDO=vec3(.012,.013,.014)+vec3(.7,.688,.65)*metal*metal*(.46+.85*dirt.b);
        METALLIC=.107+.84*metal;
        ROUGHNESS=.55-.35*metal-.094*wetness;
        NORMAL=normalize(NORMAL+axes*vec3(dirt.rg-.5,.0)*.09);
    } else {
        vec3 glass_tint=vec3(.69,.748,.739);
        vec3 bulb=mix(vec3(1.,.714,.391),vec3(.89,.93,1.),.21+.54*patina);
        float drive=roadlight*(head?1.:.225);
        float power=head?7.3:2.84;
        if(amber) {
            glass_tint=vec3(.672,.139,.008);
            bulb=vec3(1.,.258,.013);
            drive=max(.11*roadlight,blink);
            power=3.72;
        }
        if(tail) {
            glass_tint=vec3(.384,.006,.003);
            bulb=vec3(1.,.017,.004);
            drive=(kind==7?.151:.219)*roadlight+signals.x*.93;
            power=kind==7?2.19:3.08;
        }
        if(backing) {
            drive=signals.y;
            power=3.9;
        }
        float radius=mix(max(abs(q.x),abs(q.y)),length(q),collar.x);
        float lip=1.-smoothstep(.804,.998,radius);
        float circle=length(q);
        vec2 offset=vec2(eye.x,eye.y)*(.23+.144*(head?1.:.0));
        vec2 optic=q+offset;
        float aspect=max(.29,collar.b*4.);
        vec3 flute=ribs(q,aspect,close,grain_size,head || kind==3 || backing);
        float highlight=pow(max(.0,1.-length(optic+flute.xy*.46)),2.6);
        float cup=.5+.5*cos((circle+.083*flute.z)*13.6+.81*optic.y);
        float fold=.66+.18*cup+.185*q.y+flute.z;
        float shield=1.-smoothstep(.075,.155,abs(optic.x)+.68*abs(optic.y));
        vec3 inner=glass_tint*(.031+lip*(max(.0,fold)*.391+.156*cup))*(1.-.61*shield);
        vec4 drops=vec4(.0);
        if(wetness>.57 && pixel<.012) {
            drops=rain_glass(vec2(rest_point.x,.18-.135*q.y),.36,field_time,patina+float(kind),vec3(.0),pixel);
        }
        vec3 perturbed=normalize(NORMAL+axes*vec3(flute.xy+vec2(drops.x,-drops.y),.0));
        vec3 reflected=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,perturbed);
        vec2 sky=vec2(.317*reflected.x+.18*reflected.z+.59,clamp(.45-.63*reflected.y,.015,.985));
        vec3 outside=textureLod(tree_line,sky,clamp(log2(max(1.,grain_size*379.)),.0,7.)).rgb;
        float scratch=.0;
        float hole=.0;
        if(connected<.95) {
            vec2 at=clamp(q*.45+.5,vec2(.0),vec2(1.));
            int variant=(int(patina*53.)+kind*2+side*9)&15;
            vec4 split=textureGrad(cracks,vec3(at,float(variant)),du*.45,dv*.45);
            float amount=smoothstep(.03,.74,1.-connected);
            scratch=amount*close*max(split.y,split.z);
            hole=amount*smoothstep(split.r-.1,split.r+.11,.81-connected)*lip;
        }
        float cloud=clamp(.041+wear*.34+.51*smoothstep(.748,.95,dirt.a),.0,.806);
        float spread=head ? .23+.34*cup+.82*flute.z : .49+.18*cup+flute.z;
        float center=1.-smoothstep(.089,.212,abs(optic.y-.03));
        float power_scale=(.058+.942*lip)*max(.045,spread+.18*center+2.84*highlight);
        float brightness=power_scale*power*drive*connected*(.23+.77*facing*facing);
        vec3 sheen=outside*(.085+.315*edge)*(1.-.84*night);
        vec3 spark=vec3(.732,.88,1.)*drops.w*(.32-.298*night);
        vec3 emit=bulb*brightness*(1.-.5*cloud)*(1.-.39*drops.z);
        ALBEDO=mix(inner,vec3(.114,.089,.061),cloud)*(.76+.36*dirt.b);
        ALBEDO=mix(ALBEDO,vec3(.009,.011,.013),hole);
        EMISSION=(emit+spark+sheen)*(1.-hole)+vec3(.37,.411,.434)*scratch*(1.-.71*night);
        ROUGHNESS=clamp(.164+.25*cloud-.081*wetness+.58*hole,.096,.91);
        SPECULAR=.475*(1.-hole);
        CLEARCOAT=.46*(1.-hole);
        CLEARCOAT_ROUGHNESS=.108;
        float screw=.0;
        if(!head && kind!=3 && collar.x<.5 && close>.0) {
            vec2 seat=q-vec2(sign(q.x)*(.92-.136/aspect),kind==7?.0:-.597);
            seat.x*=aspect;
            float dist=length(seat);
            float slot=1.-smoothstep(.009,.03,abs(.73*seat.x+.67*seat.y));
            float button=1.-smoothstep(.071,.093,dist);
            vec3 bright=vec3(.315,.29,.238)*button*(.59+.29*seat.y/.091)*(1.-.871*slot);
            screw=(1.-smoothstep(.107,.124,dist))*close;
            ALBEDO=mix(ALBEDO,bright,screw);
            METALLIC=.63*screw;
            EMISSION*=1.-screw;
        }
        NORMAL=normalize(mix(perturbed,NORMAL,max(hole,screw)));
    }
    weather_damage(rest_point,dirt.b,true,ALBEDO,ROUGHNESS,METALLIC,CLEARCOAT);
}
