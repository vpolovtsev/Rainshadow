// [FICTIONAL] Poses, appearance, damage and motion use authored game behavior.
// Body coordinates keep scorch, torn paint and depressions attached through
// suspension, banking and LOD changes. No texture edits or material copies.
instance uniform float loss : instance_index(8) = 0.;
instance uniform vec4 strike0 : instance_index(9) = vec4(0.);
instance uniform vec4 strike1 : instance_index(10) = vec4(0.);
instance uniform vec4 strike2 : instance_index(11) = vec4(0.);
instance uniform vec4 strike3 : instance_index(12) = vec4(0.);
instance uniform float fire_seed : instance_index(13) = 0.;
uniform sampler2D wear_fields : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 rest_point;
varying vec3 rest_axis;

float scar_range(vec3 p, vec4 mark) {
    return length(p-mark.xyz)/max(.0001,mark.w) + (mark.w>0. ? 0. : 100.);
}

float closest_scar(vec3 p) {
    return min(min(scar_range(p,strike0),scar_range(p,strike1)),
               min(scar_range(p,strike2),scar_range(p,strike3)));
}

vec3 wreck_sag(vec3 p) {
    vec3 fold=vec3(0.);
    if (loss>=.999) {
        float sag=smoothstep(-.1,1.7,p.y);
        fold.y-=sag*(.153+.115*sin(p.z*2.1+fire_seed)+.043*sin(p.x*6.+p.z*4.));
        fold.x+=sag*.11*cos(p.z*1.92+fire_seed);
    }
    return fold;
}

vec3 buckle(vec3 p) {
    // Continuous displacements across split normals and trim boundaries.
    vec3 fold = vec3(0.);
    if (loss > .0) {
        float r = closest_scar(p);
        fold = -normalize(p+vec3(.001))*min(.082,strike0.w*.14)*(1.-smoothstep(.0,.55,r));
#ifndef AIRFRAME_WEAR
        fold += wreck_sag(p);
#endif
    }
    return p+fold;
}

// [FICTIONAL] The masks hold coarse variation, peeling, fine pitting and
// original fracture linework. Strong surface changes stay local to the mesh.
vec3 wear_sample(vec3 local_pos, vec3 weights) {
    return texture(wear_fields,local_pos.zy).rgb*weights.x
        + texture(wear_fields,local_pos.xz).rgb*weights.y
        + texture(wear_fields,local_pos.xy).rgb*weights.z;
}

void weather_damage(vec3 p, float grit, bool pane, inout vec3 albedo,
                    inout float roughness, inout float metallic, inout float clearcoat) {
    if (loss > 0.) {
        float r = closest_scar(p);
        float scale = max(.06,strike0.w);
        vec3 q = p/scale;
        vec3 w = rest_axis*rest_axis;
        w = w*w/max(dot(w,w),.0001);
        vec3 shift = fract(fire_seed*vec3(.283,.551,.817));
        vec3 broad = wear_sample(q*.171+shift,w);
        vec3 flakes = wear_sample(q*.641+shift.zxy,w);
        float pit = flakes.b-.374;
        float dust = grit-.5;
        float stain = .74*(broad.r-.55)+.22*(broad.g-.34)+.29*(flakes.r-.55);
        float edge = r*clamp(1.+stain+.36*pit+.26*dust,.53,1.48);
        float burnt = 1.-smoothstep(.185,.94+.39*loss,edge);
        float total = smoothstep(.52,.998,loss);
        // Fine flaking exposes small flecks within the larger gray areas.
        // Low surfaces stay darker where the body meets the ground.
        float high = smoothstep(.05,1.54,q.y);
        float heat = .43+.12*high+stain+.35*pit+.17*dust;
        float veil = smoothstep(.235,.74,heat);
#ifdef AIRFRAME_WEAR
        // Airframe soot spreads from a single moving source. A wing
        // torn clear in the first instant keeps its cooler paint.
        float spread=hot_spot.w;
        vec3 relative=(p-hot_spot.xyz)*vec3(.92,1.02,.74);
        float fire=1.-smoothstep(.34+.39*spread,1.62+2.86*spread,length(relative)+stain*.86+.218*pit);
        fire*=smoothstep(.0,.27,spread);
        float pinch=dot(pinched.xyz,pinched.xyz)>.25?pinched.w-dot(pinched.xyz,p): -1.;
        float rubbed=smoothstep(-.11,.32,pinch+stain*.78)*total;
        burnt=max(burnt*.913,fire*(.73+.256*veil));
        burnt=max(burnt,total*(.041+.13*veil));
        total*=.113+.316*fire;
#else
        burnt = max(burnt,total*(.87+.13*veil));
#endif
        float pale = smoothstep(.53,.94,heat+.14*flakes.g);
        float layer = smoothstep(.42,.68,flakes.g+.44*pit);
        float rim = smoothstep(.079,.153,edge)*(1.-smoothstep(.18,.42,edge));
        float chip = rim*(.17+.83*layer);
        vec3 ash = mix(vec3(.010,.009,.008),vec3(.088,.082,.076),veil);
        ash *= .61+.33*high+.22*flakes.r;
        ash = mix(ash,vec3(.195,.187,.171),pale*(.39+.41*layer));
        ash = mix(ash,vec3(.109,.050,.025),.19*(1.-high)*layer);
        // Smoky plumes darken a few panels while patches of pale primer
        // and warm oxidised skin remain at the margins of peeled paint.
        float run = sin(3.51*q.z+1.37*q.x+fire_seed+.32*q.y);
        float mottled = .41*run+.78*stain+.29*dust+.34*pit;
        float shadow = smoothstep(.13,.49,mottled+.15*(1.-high));
        float rust = smoothstep(.53,.75,flakes.g+.36*stain+.25*(1.-high));
        float crust = smoothstep(.42,.71,broad.g+.41*stain-.18*run);
        ash = mix(ash,vec3(.262,.244,.216),.46*crust*layer*total);
        ash = mix(ash,vec3(.119,.052,.021),rust*(.25+.49*layer)*total);
        ash *= 1.-total*shadow*(.77+.13*layer);
        if (pane) ash = vec3(.005,.007,.008);
        albedo = mix(albedo,ash*clamp(.98+.49*pit+.38*dust,.53,1.32),burnt);
        albedo = mix(albedo,vec3(.226,.209,.179),chip*(.72-.61*total));
        albedo = mix(vec3(.003),albedo,smoothstep(.045,.14,edge));
        roughness = mix(roughness,clamp(.81+.19*pit+.14*flakes.r-.39*chip,.34,.98),burnt);
        metallic = mix(metallic,.055+.61*chip+.13*pale*layer,burnt);
        clearcoat *= 1.-burnt;
#ifdef AIRFRAME_WEAR
        if(!pane){
            float scratch=.5+.5*sin(p.z*116.+42.*flakes.r+14.*p.x);
            float scrape=rubbed*smoothstep(.217,.72,.36+stain+.34*scratch-.18*pit);
            vec3 scrape_tone=mix(vec3(.046,.034,.024),vec3(.242,.229,.21),layer);
            albedo=mix(albedo,scrape_tone,scrape*.86);
            metallic=mix(metallic,.783,scrape);
            roughness=mix(roughness,.341+.38*flakes.b,scrape);
            clearcoat*=1.-scrape;
        }
#endif
    }
}

