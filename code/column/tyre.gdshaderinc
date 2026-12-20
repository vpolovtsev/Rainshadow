// [FICTIONAL] Raised tread, shoulder wear, wheel dish and residue.
// Both the intact tyre and the shed band keep the original material.
// For the tracked sets the rubber stencil takes the place of the tyre
// mould. Zero preserves the original pneumatic and shed-tread materials.
uniform float running=0.;
uniform sampler2D plate : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int livery=0;
uniform sampler2D mould : filter_linear_mipmap_anisotropic,repeat_enable;
void fragment() {
    vec2 plane = texel.zy + vec2(.51,-.79)*texel.x;
    vec4 grit = texture(grain,plane*.83);
    float rub = smoothstep(.56,.82,grit.b);
    float steel = smoothstep(.058,.131,COLOR.r);
    // [FICTIONAL] Use the actual dish boundary on the four trucks. Even a
    // painted-black hub is steel. Preserve the alloy and paint in the mesh.
    bool dish=pneumatic && ((livery>=130 && livery<=133) || (livery>=140 && livery<=143)) && length(texel.yz)<.574;
    if (dish) steel=1.;
    float grit_patch = smoothstep(.448,.756,grit.a+.079*weather);
    float outer = 0.;
    float burnish = 0.;
    float rub_strip = 0.;
    vec3 paint = COLOR.rgb;
    if (belt) {
        // The edge loops polish brighter than the recessed dark tread blocks.
        outer = smoothstep(.19,.252,abs(texel.x));
        burnish = outer*steel*(.41+.57*rub);
    } else {
        float radius = length(texel.yz);
        float bead = pneumatic ? .54 : (running>.0 ? running : .72);
        // A dark bead and a chalky scuff ring separate the tyre from the dish.
        // Narrow mould lines fade before they can crawl at tactical distance.
        float aa = max(fwidth(radius),.004);
        float border = 1.-smoothstep(.006,.02+aa,abs(radius-bead));
        float edge = 1.-smoothstep(.011,.028+aa,abs(radius-.887));
        float rings = 1.-smoothstep(.021,.075,aa);
        outer = smoothstep(bead,bead+.113,radius);
        rub_strip = smoothstep(.873,1.,radius);
        burnish = steel*(border*.69+.164*rub)*rings;
        vec3 cast_paint=enamel;
        if(livery==31) {
            if(weather>.776) cast_paint=vec3(.51,.289,.152);
            else if(weather<.21) cast_paint=vec3(.083,.101,.064);
            else cast_paint=vec3(.182,.223,.057);
        }
        if (dish) {
            if (livery==141 && weather>.248 && weather<.482)
                paint*=vec3(1.613,.943,.571);
            burnish*=.49;
        } else paint = mix(COLOR.rgb,cast_paint*(COLOR.r*4.8),steel*.76);
        paint *= 1.+rings*(.41*edge-.314*border);
        paint *= .73+.27*smoothstep(.27,.486,texel.x);
    }
    float wet = wetness*clamp(.29+.84*grit.b+.19*outer,0.,1.);
    float dust = (.048+.073*weather+grit_patch*(.286+.215*outer))*(1.-.43*rub_strip);
    if (dish) dust*=.621;
    vec3 earth = mix(vec3(.071,.048,.035),vec3(.205,.147,.098),grit_patch);
    paint = mix(paint,vec3(.267,.235,.189),burnish);
    // A shallow cavity and a pair of slopes, in mould coordinates.
    // Differentiate the angle from the position across the texture seam.
    vec3 relief = vec3(0.);
    float nick = 0.;
    mat3 turn = mat3(VIEW_MATRIX*MODEL_MATRIX);
    if (belt) turn = mat3(tooth_u,tooth_v,cross(tooth_u,tooth_v));
    if(pneumatic) {
        float r=max(length(texel.yz),.001);
        vec2 spoke=texel.yz/r;
        vec2 direction=vec2(spoke.y,-spoke.x);
        vec2 du=direction/(r*6.28318530718);
        vec2 dv=-spoke/.438;
        vec2 dx=vec2(dot(du,dFdx(texel.yz)),dot(dv,dFdx(texel.yz)));
        vec2 dy=vec2(dot(du,dFdy(texel.yz)),dot(dv,dFdy(texel.yz)));
        vec2 uv=vec2(.5-atan(texel.z,texel.y+.000001)*.159154943,(.956-r)/.438);
        vec4 emboss=textureGrad(mould,uv,dx,dy);
        float face=smoothstep(.39,.479,texel.x)*smoothstep(.55,.596,r)*(1.-smoothstep(.898,.932,r));
        vec3 lettering=(emboss.rgb-.5)*face;
        relief=(tooth_u*lettering.r+tooth_v*lettering.g)*.838;
        float grain_mask=clamp(emboss.a*.87+.23,0.,1.);
        paint*=max(.32,1.+lettering.b*1.16+face*.163*(grain_mask-.6));
        // A rubbed crown. Preserve a little soil in the grooves between
        // lugs, darken the fresh rubber and catch the light on bare steel.
        vec4 pore=texture(grain,plane*3.91+weather);
        float channel=1.-smoothstep(.949,.974,r);
        float powder=.146+.391*channel+.126*grain_mask+.196*(pore.a-.5);
        dust*=mix(.711,clamp(powder,.07,.76),outer);
        dust*=max(.21,1.-.88*lettering.b);
        float chips=clamp(pore.r*.65+pore.b*.73+grit.r*.24-.64,.0,1.);
        nick=smoothstep(.339,.49,chips)*steel;
        float patina=(1.-smoothstep(.012,.047,abs(r-.549)))*smoothstep(.32,.49,texel.x);
        paint=mix(paint,vec3(.097,.056,.028),.41*nick);
        paint=mix(paint,vec3(.228,.209,.193),.35*patina*smoothstep(.336,.65,pore.a));
        paint*=mix(.786,1.126,pore.a);
        if(r>.886) {
            float line=pore.a*1.9+texel.x*33.+plane.y*2.88;
            float slit=(1.-smoothstep(.084,.271+fwidth(line),abs(sin(line))))*smoothstep(.914,.989,r);
            paint*=1.-.157*slit;
            dust*=1.-.21*slit;
        }
    }
    if (bruise>.001){
        // Dark socket and short, pale strands cross the separated shoulder.
        float cuts=grit.b+.32*(grit.r-grit.a);
        float tear=smoothstep(.12,.39,bruise*(.56+.81*cuts));
        float cord=(1.-smoothstep(.16,.42,abs(sin(218.*plane.x+63.*plane.y+2.35*cuts))));
        float exposed=tear*smoothstep(.61,.787,cuts)*cord;
        paint=mix(paint,vec3(.006,.005,.005)+vec3(.21,.127,.069)*exposed,tear);
        dust*=1.-tear*.94;
    }
    if (running>.0) {
        // [FICTIONAL] Fine scratches and compacted earth in the rolling
        // coordinates keep their orientation while each hub turns.
        vec4 pore = texture(grain,plane*3.219+vec2(.71,.38)*weather);
        vec4 scuff = texture(sediment,plane*.942+weather*.365);
        float baked = smoothstep(.47,.734,scuff.a+.243*(grit.a-.5));
        float rub_edge = smoothstep(.593,.84,pore.b+.32*(scuff.b-.5));
        float pit = smoothstep(.523,.804,pore.a+.31*(grit.a-.5));
        if(belt) {
            float raised=smoothstep(.024,.043,weather-texel.y);
            float pin=outer*steel*(.34+.63*smoothstep(.46,.75,grit.b));
            paint=mix(paint,vec3(.147,.127,.093),.384*pit);
            paint=mix(paint,vec3(.393,.374,.31),pin*.74);
            paint*=.719+.44*grit.b+.24*scuff.b;
            dust+=.369*baked*(1.-.63*pin)*(.85-.35*raised);
            burnish+=.318*pin;
        } else {
            float radius=length(texel.yz);
            float soft=smoothstep(.47,.79,grit.a+.371*(scuff.a-.51));
            float crease=1.-smoothstep(.001,.021+fwidth(radius),abs(radius-running));
            float grime=pit*.373+soft*.361;
            float dry=smoothstep(.258,.481,texel.x);
            paint*=.75+.46*pore.b-.239*grime;
            paint*=1.-.42*crease-.17*(1.-dry);
            paint=mix(paint,vec3(.394,.354,.246),rub_edge*.167*steel);
            dust+=.328*baked*dry+.116*grime;
            if(running<1.) {
                // Mould numbers run along the outer lip. Derive gradients
                // before the wrap to avoid a dark seam in the small mips.
                float phi=atan(texel.y,texel.z);
                vec2 arc=vec2(phi*.637,(1.-radius)/max(.06,1.-running));
                vec2 cell=vec2(floor(weather*4.),3.);
                vec2 slope=vec2(texel.z,-texel.y)*.637/max(.04,radius*radius);
                vec2 dx=vec2(dot(dFdx(texel.yz),slope),dFdx(arc.y));
                vec2 dy=vec2(dot(dFdy(texel.yz),slope),dFdy(arc.y));
                vec2 tray=vec2(fract(arc.x)*.973+.014,clamp(arc.y,.013,.987));
                float raised=textureGrad(mould,(tray+cell)*.25,dx*.25,dy*.25).r;
                raised*=(1.-smoothstep(.39,.487,abs(arc.y-.5)))*dry;
                float height=1.-smoothstep(.027,.13,fwidth(radius));
                paint*=1.+raised*.82*height;
                dust+=raised*height*.16;
                grit.rg+=vec2(dFdx(raised),dFdy(raised))*.284*height;
            }
        }
        grit.rg+=(pore.rg-.5)*.789+(scuff.rg-.5)*.33;
        dust=clamp(dust,.0,.759);
    }
    float occlusion = mix(.874,.572,contact);
    ALBEDO = mix(paint,earth,dust)*(.615+.712*grit.b)*occlusion*(1.-wet*(.21+.42*dust));
    float finish = mix(.837-.163*rub-.132*rub_strip,.592-.321*burnish,steel);
    ROUGHNESS = clamp(finish+.178*dust-.363*wet,.203,.956);
    METALLIC = (belt ? .33+.347*burnish : .093*steel+.677*burnish)*(1.-dust);
    if (dish) METALLIC=max(METALLIC,(.12+.323*smoothstep(.119,.54,COLOR.r))*(1.-dust));
    CLEARCOAT = wet*(.31+.28*steel);
    CLEARCOAT_ROUGHNESS = .192+.22*dust;
    if (pickup.x+pickup.y>.002) {
        vec4 clay = texture(sediment,plane*(belt ? 1.53 : .69)+vec2(.37,.61)*weather);
        float bed = belt ? .83-.26*burnish : .29+.66*outer-.15*rub_strip;
        float mask = clamp(1.07*bed+1.67*(clay.b-.49)+.59*(grit.b-.44),.034,1.);
        clinging(clay,mask*loading,ALBEDO,ROUGHNESS,METALLIC,CLEARCOAT);
        grit.rg += (clay.rg-.5)*mask*loading;
    }
    vec3 burned = vec3(.016,.014,.012)*(.46+grit.b);
    burned = mix(burned,vec3(.103,.089,.074),steel*(.09+.57*grit_patch));
    if (pneumatic && burnout>.71) {
        float rust = smoothstep(.26,.73,grit.b+.28*weather-.16);
        vec3 scaled=mix(vec3(.009,.008,.007),mix(vec3(.046,.039,.034),vec3(.112,.068,.037),rust),steel);
        burned=mix(burned,scaled*(.87+.42*grit.b),smoothstep(.71,1.,burnout));
    }
    ALBEDO = mix(ALBEDO,burned,burnout*.93);
    ROUGHNESS = mix(ROUGHNESS,.93,burnout);
    CLEARCOAT *= 1.-burnout;
    if (running>.0) {
        // The sleeve rotates with the mesh. On the loaded run both
        // tangents instead follow the grade and the return around the
        // terminal. Carry the same photographed steel across a break.
        vec2 uv=belt ? vec2(texel.x+.497*texel.y,texel.z-.327*texel.y) :
                             texel.zy+vec2(.51,-.63)*texel.x;
        vec4 plate_grain=texture(plate,uv*(belt ? 1.12 : .516)+vec2(.724,.486)*weather);
        float bare=smoothstep(.16,.78,plate_grain.a);
        float blotch=smoothstep(.29,.612,plate_grain.b+.13*grit.a-.064);
        float temper=steel*(belt ? .93 : .718);
        float ground_side=belt ? smoothstep(.018,.043,weather-texel.y) : .0;
        float polish=clamp(.56*bare+.37*outer+.26*ground_side,.0,1.);
        vec3 tint=mix(vec3(.093,.054,.025),vec3(.215,.202,.183),polish);
        float worn=temper*(.092+.52*blotch)*(belt ? .982 : .183+.51*burnish);
        ALBEDO=mix(ALBEDO,tint*(.41+.774*plate_grain.b),worn*(1.-.27*wet));
        ALBEDO*=.697+.605*plate_grain.b;
        vec2 pit=plate_grain.rg-.502;
        vec3 grain_axis=belt ? vec3(pit.x,.41*pit.x-.33*pit.y,pit.y) :
                               vec3(.34*pit.x-.48*pit.y,pit.y,pit.x);
        relief+=turn*grain_axis*(.452+.663*temper);
        ROUGHNESS=clamp(ROUGHNESS+temper*(.155-.268*blotch-.147*polish),.21,.982);
        METALLIC=mix(METALLIC,.38+.38*polish,worn);
    }
    if (running>.0 && burnout>.18) {
        // Bright crests, dark recessed pads and pockets of transferred
        // earth survive the loss. Avoid a uniform coat over every tooth.
        vec4 metal_grain=texture(grain,plane*1.54+vec2(.22,.15)*weather);
        float grainy=.42*grit.a+.58*metal_grain.a;
        float iron=smoothstep(.38,.72,grainy+.136*outer);
        float polished=clamp(burnish*.79+.23*iron,.0,1.);
        vec3 heated=mix(vec3(.022,.019,.018),vec3(.138,.077,.041),iron);
        vec3 ridge=mix(heated,vec3(.174,.171,.162),polished);
        float heat=smoothstep(.39,.95,burnout)*(.41+.46*steel);
        ALBEDO=mix(ALBEDO,ridge*(.632+.74*grit.b),heat);
        ROUGHNESS=mix(ROUGHNESS,.901-.38*polished,heat);
        METALLIC=mix(METALLIC,.22+.55*polished,heat);
    }
    if (scar.w>.0 && (steel>.0 || belt)) {
        vec3 delta=(texel-scar.xyz)/scar.w;
        vec4 pits=texture(grain,plane*7.93+weather*.314);
        float d=length(delta)+.58*(pits.a-.5)+.436*(grit.b-.5);
        float rub_edge=(1.-smoothstep(.09,.238,abs(d-.69)))*smoothstep(.36,.64,pits.b);
        float stain=(1.-smoothstep(.54,1.23,d))*(belt?1.:steel);
        vec3 oxidation=mix(vec3(.022,.015,.011),vec3(.115,.066,.031),pits.a);
        vec3 iron=mix(oxidation,vec3(.48,.41,.32),rub_edge);
        ALBEDO=mix(ALBEDO,iron*(.57+.61*pits.b),stain);
        METALLIC=mix(METALLIC,.27+.54*rub_edge,stain);
        ROUGHNESS=mix(ROUGHNESS,.77-.42*rub_edge,stain);
        float lip=1.-smoothstep(.0,.26+fwidth(d),abs(d-.608));
        float hole=(1.-smoothstep(.08,.54,d))*(.593+.389*pits.b);
        ALBEDO*=1.-.761*hole;
        relief+=turn*delta*stain*(.68+lip*.62-1.17*hole);
    }
    if (loose_rubber) {
        // Inner liner, cut section and exposed cords keep distinct
        // surfaces even after the crown darkens. Fade the weave with
        // the footprint of the pixel, before diagonal lines shimmer.
        float s=texel.x*65.8;
        float t=UV.x*631.;
        float detail=1.-smoothstep(.4,2.35,max(fwidth(s),fwidth(t)));
        vec4 ash=texture(grain,plane*2.71+vec2(weather,.2));
        float charred=clamp((ash.b-.23)*1.97,.0,1.)*burnout;
        ALBEDO*=mix(.81,1.23,ash.a);
        if (UV.y>.83) {
            ALBEDO=COLOR.rgb*mix(.61,1.43,grit.a)*(.9-.24*charred);
            ROUGHNESS=.41+.28*charred;
            METALLIC=.81;
        } else if (UV.y>.345) {
            ALBEDO=COLOR.rgb*(.83+1.1*ash.a)*(.89+.35*grit.b);
            ROUGHNESS=.91;
            METALLIC=.0;
        } else if (UV.y>.11) {
            float plies=sin(s+t)*sin(t-s);
            vec2 dz=vec2(sin(2.*s),sin(2.*t))*detail;
            relief+=.082*(tooth_v*dz.x+tooth_u*dz.y);
            ALBEDO=mix(ALBEDO,COLOR.rgb*(.91+.52*grit.b),.44);
            ALBEDO*=1.+.37*plies*detail+.18*charred;
            ROUGHNESS=clamp(.724+.21*grit.b+.079*detail*plies,.57,.97);
        } else {
            ALBEDO=mix(ALBEDO,earth*(.57+.43*ash.a),.34*charred*grit_patch);
            ALBEDO*=1.-.29*charred*(1.-rub_strip);
        }
    }
    if (!FRONT_FACING) {
        NORMAL = -NORMAL;
    }
    vec2 slope = grit.rg-vec2(.502);
    vec3 wear = vec3(.51*slope.x-.79*slope.y,slope.y,slope.x);
    NORMAL = normalize(NORMAL+turn*wear*(.49+.71*dust)+relief);
    ROUGHNESS=clamp(ROUGHNESS+.113*nick,.19,.962);
}
