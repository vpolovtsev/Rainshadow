// [FICTIONAL] Shared exterior material and close glass for game vehicles.

global uniform float wetness;
global uniform float field_time;
#include "res://code/column/wash.gdshaderinc"
#include "res://code/atmos/runoff.gdshaderinc"
#include "res://code/aftermath.gdshaderinc"
#include "res://code/column/soil.gdshaderinc"
#include "res://code/column/crease.gdshaderinc"
#include "res://code/column/window.gdshaderinc"
instance uniform vec4 loose : instance_index(1) = vec4(0.);
instance uniform vec4 arches : instance_index(15) = vec4(0.);
uniform sampler2D base : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scale_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 fixed_seat=vec2(.0);
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D rough : hint_default_white, filter_linear_mipmap;
uniform bool normal_pass = false;
uniform bool surface_pass = false;
uniform bool glass = false;
uniform bool existing_wheel = false;
uniform bool apertures = false;
instance uniform vec4 used_ports : instance_index(4) = vec4(.0);
varying flat vec2 fired;
instance uniform vec2 handwheel : instance_index(3) = vec2(.0);
uniform bool textile = false;
uniform bool trim = false;
uniform bool sand_wash = false;
uniform int livery = 0;
uniform sampler2D lettering : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 coat : source_color;
uniform vec3 fleck : source_color;
uniform float repaint = 0.0;
uniform float pattern = 0.0;
uniform float gain = 1.0;
instance uniform float patina : instance_index(0) = 0.0;

varying vec3 steel;
varying vec3 axis;
varying flat vec4 blade;
varying flat vec4 shoulder;

// [FICTIONAL] During a fall the sheet bends about a drifting fold.
// Position and normal use the same travelling wave. The CPU handles
// the larger compression and the final contact plane.
void fold_canvas(inout vec3 v, inout vec3 n, vec3 pivot, float t) {
    float strength = smoothstep(.012,.226,t)*(1.-smoothstep(.53,.91,t));
    if (strength <= .0) return;
    vec3 p = v;
    float phase = dot(pivot,vec3(3.297,2.72,.81)) + t*6.3;
    vec3 u = normalize(vec3(.615,.24,.738));
    vec3 a = normalize(vec3(-.335,.937,-.041));
    float x = dot(u,p)*5.61+phase;
    float y = dot(p,vec3(-4.48,1.33,2.18))-phase*1.34;
    float wave = .131*sin(x)+.046*sin(y);
    vec3 gradient = u*(.131*5.61*cos(x))+vec3(-4.48,1.33,2.18)*(.046*cos(y));
    vec3 wrap = mix(vec3(1.),vec3(.81,.53,.78),strength);
    v = p*wrap + a*strength*wave;
    n = normalize(n/wrap);
    vec3 g = gradient*strength/wrap;
    n = normalize(n-g*dot(n,a)/max(.32,1.+dot(g,a)));
}

void vertex() {
    blade = vec4(0.);
    shoulder = vec4(0.);
    if (glass && washer.w>0. && loose.w<.5 && loss<.78) {
        vec3 eye_offset = MODEL_MATRIX[3].xyz-MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
        if (dot(eye_offset,eye_offset)<4225.) {
            vec3 cycle = wetness>.57 ? wash_clock(field_time,patina) : vec3(.0,1.,2.);
            blade_light(cycle,blade,shoulder);
        }
    }
    if (trim && motor_running(wetness,loss,loose.w)) {
        vec3 eye_offset = MODEL_MATRIX[3].xyz-MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
        if (dot(eye_offset,eye_offset)<4225.) {
            vec3 drive = wash_clock(field_time,patina);
            if (UV.y < -30.5) wash_driven(VERTEX,NORMAL,UV.y>-31.5,drive);
            else if (UV.y > -29.5 && blade_fit.z==.0) wash_motion(VERTEX,NORMAL,COLOR.r,drive);
        }
    }
    // One donor already includes the steering wheel in its painted
    // shell. Rotate its rim and spokes about the column in rest space.
    if (existing_wheel && handwheel.y>.5) {
        vec3 hub=vec3(-.650,1.971,-2.026);
        vec3 u=VERTEX-hub;
        if (dot(u,u)<.085264 && abs(u.y+u.z)<.061) {
            vec3 n=vec3(.0,.70710678,.70710678);
            // The old polygonal loop becomes the core of the sewn grip.
            // Retain the original boss and all three spokes.
            vec3 radial=u-n*dot(n,u);
            if (dot(radial,radial)>.041) u=normalize(radial)*.255+n*dot(n,u)*.08;
            float s=sin(handwheel.x);
            float c=cos(handwheel.x);
            VERTEX=hub+u*c+cross(n,u)*s+n*dot(n,u)*(1.-c);
            NORMAL=NORMAL*c+cross(n,NORMAL)*s+n*dot(n,NORMAL)*(1.-c);
        }
    }
    // [FICTIONAL] Both ends share one bit in this particular vehicle.
    // Leave the inner wall, dark backing and metal rim on the rack as a
    // seal clears. The lid and its studs retract behind the back plate.
    fired=vec2(.0);
    if (apertures && UV.x>7.5) {
        int code=int(floor(UV.x+.5));
        int slot=(code/8)-1;
        int group=int(slot<20?used_ports.x:used_ports.y);
        if ((group & (1 << (slot%20))) != 0) {
            if (code%8==7) VERTEX.z+=VERTEX.z<.0?.347:-.347;
            fired=vec2(1.,slot+1==int(used_ports.z)?used_ports.w:.0);
        }
    }
    rest_point = VERTEX + loose.xyz;
    rest_axis = NORMAL;
    // Keep surface wear on the source coordinates before a sheet folds.
    if (loose.w >= 3.) {
        // A buckle or hem must share the same deformation as the panel.
        float t=loose.w-3.;
        fold_canvas(VERTEX,NORMAL,loose.xyz,t);
        float crease=smoothstep(.24,.984,t);
        VERTEX = mix(VERTEX,CUSTOM0.xyz,crease);
        NORMAL = normalize(mix(NORMAL,CUSTOM1.xyz,crease));
    } else if (loose.w < .5) {
        VERTEX = fold_body(VERTEX) + panel_sag(rest_point);
        if (loss >= .999 && arches.w < .5) VERTEX += press_sheet(rest_point);
        if (loss >= .999 && arches.w>.5) {
            // Keep the side channels outboard of the return run. Thin
            // rails can crease outward. The inner flange rests against
            // the edges of the shoes instead of crossing through them.
            float side=sign(rest_point.x);
            float guard=smoothstep(.12,.241,abs(rest_point.x)-arches.z)
                    *(1.-smoothstep(1.16,1.5,rest_point.y));
            VERTEX.x+=side*guard*max(.0,side*(rest_point.x-VERTEX.x)+.018);
        }
        if (loss >= .999 && fixed_seat.x>.1) {
            // Preserve the circular seat and the matching lip on the
            // moving assembly when thinner exterior plates sag.
            vec3 offset=rest_point-vec3(.0,fixed_seat);
            float lip=(1.-smoothstep(1.04,1.34,length(offset.xz)))*(1.-smoothstep(.125,.37,abs(offset.y)));
            VERTEX=mix(VERTEX,rest_point,lip);
        }
    }
    steel = loose.w>=3. ? rest_point : VERTEX + loose.xyz;
    axis = loose.w>=3. ? rest_axis : NORMAL;
}

float rounded(vec2 p, vec2 size, float radius) {
    vec2 edge = abs(p) - size + radius;
    return 1.0 - smoothstep(radius-.016,radius+.016,length(max(edge,0.0)));
}

// [FICTIONAL] Stencils in the local frame of the panel. Lettering wraps
// only at its own edges. A freed panel keeps the same identifier.
vec3 apply_ink(vec3 paint, vec3 p, vec3 n, float id, vec4 mark, float amount) {
    if (abs(n.x)<.717 || id>1.5) return paint;
    float size=.0;
    float row=.0;
    vec2 mid=vec2(.0);
    if (livery==131 && abs(p.x)>.989) {
        mid=vec2(1.643,1.343);
        size=.49;
    } else if (livery==133 && abs(p.x)>1.109) {
        row=1.;
        mid=vec2(-.914,1.729);
        size=.398;
    } else if (livery==140 && abs(p.x)>1.289 && p.y<1.8) {
        row=1.;
        mid=vec2(-.93,1.574);
        size=.431;
    } else if (livery==141 && abs(p.x)>1.4 && p.y<1.298) {
        mid=vec2(.554,.935);
        size=.521;
    } else if (livery==142 && abs(p.x)>1.348 && p.y<1.567) {
        mid=vec2(.03,1.272);
        size=.515;
    } else if (livery==143 && abs(p.x)>1.141 && p.y<1.31) {
        mid=vec2(-.314,.876);
        size=.56;
    } else if (livery==30) {
        if (abs(p.x)>1.69 && p.y<1.67) {
            row=1.;
            mid=vec2(1.652,1.384);
            size=.522;
        }
    } else if (livery==31) {
        if (abs(p.x)>1.636 && p.y<1.696) {
            mid=vec2(.601,1.346);
            size=.618;
        }
    } else if (livery==32) {
        if (abs(p.x)>1.393 && p.y>1.748) {
            mid=vec2(.771,2.004);
            size=.606;
        }
    } else if (livery==33) {
        if (abs(p.x)>1.631 && p.y<1.371) {
            mid=vec2(-.934,.955);
            size=.317;
        }
    } else if (livery==20) {
        if (abs(p.x)>1.79 && p.y<1.39) {
            row=p.z<.2?2.:1.;
            mid=vec2(p.z<.2?-.569:1.795,.993);
            size=row>1.?1.372:.517;
        }
    } else if (livery==21) {
        if (abs(p.x)>1.439 && p.y>1.47) {
            mid=vec2(.926,1.876);
            size=1.009;
        }
    } else if (livery==22) {
        if(abs(p.x)>1.088 && p.y>1.27) {
            mid=vec2(.341,1.707);
            size=.893;
        }
    } else if (livery==23) {
        if(abs(p.x)>1.84 && p.y<1.4){
            mid=vec2(-.353,1.129);
            size=.458;
            row=.0;
        }
    }
    if(size<.01) return paint;
    vec2 pos=(p.zy-mid)*vec2(-sign(p.x),-2.)/size;
    vec2 s=vec2(floor(4.*patina),row);
    vec2 coord=.25*(s+pos+.5);
    float keep=1.-smoothstep(.442,.49,max(abs(pos.x),abs(pos.y)));
    float tooth=smoothstep(.367,.816,mark.a+.479*(mark.b-.5));
    vec3 ink=texture(lettering,coord).rgb*keep*(.959-.573*tooth)*amount;
    vec3 body=mix(paint,vec3(.602,.59,.517),ink.r);
    body=mix(body,vec3(.023,.022,.019),ink.g);
    return mix(body,vec3(.659,.32,.044),ink.b);
}

void fragment() {
#ifdef CAB_VIEW
    ALPHA=1.;
#endif
    vec3 w = abs(axis);
    w *= w;
    w *= w;
    w /= max(0.0001, w.x+w.y+w.z);
    vec3 uv = steel * vec3(1.0, -1.0, 1.0) + patina;
    float pitch = textile ? .64 : .81;
    vec4 detail = texture(grain,uv.zy*pitch)*w.x + texture(grain,uv.xz*pitch)*w.y
                + texture(grain,uv.xy*pitch)*w.z;
    mat3 local_view = mat3(VIEW_MATRIX*MODEL_MATRIX);
    if (!FRONT_FACING) {
        NORMAL = -NORMAL;
    }
    if (loss >= .999 && loose.w < .5 && arches.w < .5) {
        vec3 surface = cross(dFdx(VERTEX),dFdy(VERTEX));
        surface *= inversesqrt(max(dot(surface,surface),1.e-16));
        if (dot(surface,NORMAL)<0.) surface = -surface;
        NORMAL = normalize(mix(NORMAL,surface,.63));
    }
    vec2 abrasion = detail.rg-vec2(.502);
    vec3 scuff = vec3(0.0,-abrasion.y,abrasion.x)*w.x + vec3(abrasion.x,0.0,abrasion.y)*w.y
               + vec3(abrasion.x,-abrasion.y,0.0)*w.z;
    vec3 opening_tint = vec3(.006,.007,.008);
    if (glass) {
        // Keep opaque depth. The opposite window, seat and dash move by different
        // amounts, while a continuous outside reflection travels across the cab.
        bool windscreen = UV.y > 1.5;
        vec2 pane = UV - vec2(0.,windscreen ? 2. : 0.);
        vec3 local_eye = transpose(local_view)*VIEW;
        float cosine = clamp(dot(VIEW,NORMAL),0.,1.);
        vec3 glass_plane = NORMAL;
        vec2 ray = vec2(w.x>w.z ? local_eye.z : local_eye.x,local_eye.y)/(.43+cosine);
        float seal = rounded(pane-.5,vec2(.478,.465),.047);
        vec3 dry = vec3(.0);
        vec4 drops = vec4(.0);
        float footprint = max(length(dFdx(rest_point)),length(dFdy(rest_point)));
        if (wetness>.57 && UV.x>=-.5 && footprint<.014 && seal>0.) {
            if (windscreen && motor_running(wetness,loss,loose.w)) {
                dry = wash_trace(rest_point.xy,wash_clock(field_time,patina));
            }
            // Local axes continue across the centre of the cab and over
            // the shallow bends of a truck windscreen. The hinge clock
            // and the stroke chart are shared by both sides.
            float height = .464;
            if (windscreen && washer.w>.0) {
                height = abs(blade_fit.y)*(linkage.w<.5 ? .403 : (linkage.w<1.5 ? .646 : .542));
            }
            vec2 place = vec2(w.x>w.z ? rest_point.z : rest_point.x,(1.-pane.y)*height);
            float index = 73.*patina + (w.x>w.z ? sign(rest_point.x)*13. : 0.);
            drops = rain_glass(place,height,field_time,index,dry,footprint)*wetness*seal;
            vec3 slope = w.x>w.z ? vec3(.0,-drops.y,drops.x) : vec3(drops.x,-drops.y,.0);
            vec3 change = local_view*slope;
            NORMAL = normalize(NORMAL+change-NORMAL*dot(NORMAL,change));
            ray += vec2(drops.x,-drops.y)*.22;
        }
        vec2 far_pane = pane-.71*ray+vec2(steel.x*.23+steel.z*.12,.038);
        vec2 seat = pane-.37*ray+vec2(steel.x*.097,.014*steel.z);
        float opening = rounded(far_pane-vec2(.47,.59),vec2(.54,.32),.071);
        float post = 1.-smoothstep(.021,.041,abs(far_pane.x-.57));
        float rest = rounded(seat-vec2(.52,.49),vec2(.145,.143),.086);
        float chair = rounded(seat-vec2(.52,.094),vec2(.257,.225),.12);
        float dash = 1.-smoothstep(.077,.116,pane.y-.14*ray.y-.056*sin(3.7*pane.x));
        vec3 interior = mix(vec3(.009,.014,.016),vec3(.148,.171,.158),opening*(1.-post));
        interior = mix(interior,vec3(.034,.029,.022),max(rest,chair));
        interior = mix(interior,vec3(.014,.016,.014),dash);
        opening_tint = interior*vec3(.19,.21,.24)*(.83+.59*opening)+vec3(.002);
        // Cool daylight in the upper panes, warm ground and dusty corners below.
        // The slight bow in the glass spreads the horizon across a narrow pane.
        vec3 reflected = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
        vec2 sky = vec2(dot(reflected.xz,vec2(.78,-.63))+.087*steel.x+.07*steel.z,
                        .495-reflected.y*.605-(pane.y-.5)*.18);
        vec3 plain = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,glass_plane);
        vec2 horizon = vec2(dot(plain.xz,vec2(.78,-.63))+.087*steel.x+.07*steel.z,
                             .495-plain.y*.605-(pane.y-.5)*.18);
        // Sample the original footprint. Differentiating a droplet's
        // steep rim would average the whole panorama into a grey line.
        vec3 outside = textureGrad(base,vec2(sky.x,clamp(sky.y,.013,.987)),dFdx(horizon),dFdy(horizon)).rgb;
        float fresnel = pow(1.-cosine,4.);
        float edge = 1.-rounded(pane-.5,vec2(.422,.389),.082);
        float dust = .36*edge+smoothstep(.501,.836,detail.a);
        if (windscreen) {
            vec2 sweep = vec2((pane.x-.5)*1.43,pane.y-.013);
            float wiped = 1.-smoothstep(.833,.864,length(sweep));
            dust *= 1.-.81*wiped;
        }
        float beads = wetness*smoothstep(.588,.847,detail.b)*(1.-dry.x);
        dust *= 1.-.74*dry.x;
        dust *= .65-.43*wetness;
        float shade = 1.-.49*smoothstep(.758,.985,pane.y);
        vec3 tint = mix(interior*.68,vec3(.274,.216,.155),dust*.45);
        vec3 glint = outside*vec3(.88,.98,1.)*(.166+.33*fresnel)*(1.-.43*dust);
        if (UV.x<-.5) {
            // The lower cluster is fluted lens glass with a recessed reflector.
            vec2 lens = vec2(UV.x+2.,UV.y)-.5;
            float flutes = .78+.22*sin(lens.x*78.);
            tint = vec3(.68,.633,.49)*flutes*(1.-smoothstep(.17,.65,length(lens)));
            glint *= .27;
            seal = 1.;
        }
        ALBEDO = mix(vec3(.012,.012,.01),tint*shade+.38*glint,seal);
        ALBEDO *= 1.-.58*drops.z;
        EMISSION = glint*seal*shade*(1.-.64*drops.z);
        EMISSION += vec3(.729,.843,.971)*drops.w*(.243+.65*outside.g);
        if (windscreen && blade.z>.0 && footprint<.034) {
            float cover = mix(blade_shade(rest_point.xy,blade,shoulder),1.,smoothstep(.018,.034,footprint));
            EMISSION *= cover;
            ALBEDO *= cover;
        }
        METALLIC = 0.;
        ROUGHNESS = mix(.71,.169+.223*dust-.068*wetness+.12*beads,seal);
        SPECULAR = .43;
        NORMAL = normalize(NORMAL+local_view*scuff*(.024+.26*beads));
#ifdef CAB_VIEW
        // Let real seats and a skinned occupant replace the distant
        // seat shapes. Keep the thicker seal and lower optics opaque.
        float near_cab=1.-smoothstep(15.,24.,length(VERTEX));
        float pane_mask=UV.x<-.5 ? .0 : seal*near_cab;
        float deposit=clamp(.35*dust+.226*drops.z,.0,.566);
        float tint_alpha=clamp(.316+.61*fresnel+deposit+.176*(1.-shade),.178,.941);
        ALPHA=mix(1.,tint_alpha,pane_mask);
        vec3 film=mix(vec3(.024,.032,.033),vec3(.253,.205,.146),dust*.31);
        ALBEDO=mix(ALBEDO,film*(1.-drops.z*.477)+glint*.147,pane_mask);
        EMISSION*=mix(1.,.713/max(.13,ALPHA),pane_mask);
#endif
    } else if (textile) {
        // Dry thread scatters light broadly. Wet canvas absorbs rather than glazing
        // over like the enamel next to it; the shoulder folds retain a faint sheen.
        float wet = wetness*clamp(.52+.38*axis.y+.95*(detail.b-.5),.19,1.);
        float lint = pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.);
        float stains = 1.-smoothstep(.58,2.37,steel.y+.89*(detail.b-.5));
        vec3 duck = mix(COLOR.rgb,vec3(.154,.106,.063),stains*(.11+.38*detail.b));
        ALBEDO = duck*(.54+.963*detail.b)*(1.-.44*wet)+vec3(.032,.028,.019)*lint;
        ROUGHNESS = clamp(.946-.29*wet-.122*detail.b,.49,.98);
        SPECULAR = .31;
        NORMAL = normalize(NORMAL+local_view*scuff*.67);
    } else {
        vec3 paint = COLOR.rgb * gain;
        // [FICTIONAL] The track studies carry a visibility-weighted ground
        // coat, finish class and exposed-edge measure from the art bake.
        float surface_id = livery>0 ? floor(UV.x+.5) : 0.;
        if (apertures) {
            surface_id=mod(surface_id,8.);
            if (surface_id>6.5) surface_id=1.;
        }
        if (livery==0 && (!trim || (UV.y < -8. && UV.y > -29.5))) {
            paint *= texture(base,trim ? UV+vec2(0.,12.) : UV).rgb;
        }
        float mid = dot(paint,vec3(.24,.63,.13));
        // A broadly brushed second coat. Measured paint breakup follows three
        // different spatial scales; paint seams and recesses retain contrast.
        vec2 sheet = vec2(steel.x*.728+steel.z*.569,steel.z*.039-steel.y*.302)+patina;
        vec4 runs = texture(grain,sheet);
        if (repaint>0.) {
            float lobe = sin(steel.x*2.85+steel.y*2.9+cos(steel.z*1.9))
                       + cos(steel.z*3.1+sin(steel.y*3.0+steel.x*1.7)*1.5);
            float cut = smoothstep(.23,.54,lobe+(detail.b-.5)*.84+(runs.a-.5)*.92);
            vec3 pigment = mix(coat,fleck,cut*pattern);
            paint = mix(paint,pigment*clamp(pow(max(mid,.001)*8.9,.66),.08,1.41),repaint);
        }
        if (livery>0) {
            // Oblique projection keeps a patch in register as it bends over
            // a corner. Sample the stepped field with normal texture gradients.
            vec2 screenprint = vec2(steel.z+.719*steel.x, -steel.y+.691*steel.x)*.142+patina;
            if ((livery==21 || livery==31 || livery==131 || livery==141) && surface_id<.5) {
                vec3 print_rgb=texture(base,screenprint).rgb;
                paint *= print_rgb / vec3(.185,.205,.057);
                if (livery==131) paint *= vec3(.821,.794,.858);
            } else if (surface_id<.5) {
                float soft = smoothstep(.342,.64,runs.a+.063*(detail.b-.5));
                float sun = smoothstep(.2,.88,axis.y)*(.47+.62*runs.b);
                vec3 layer = mix(vec3(.884,.882,.855),vec3(1.052,1.045,1.061),soft);
                if (livery==133) {
                    // Buff paint fades most at exposed roof corners and in
                    // wide patches above the wheels. Keep the doors warmer.
                    float fade=smoothstep(.274,.831,runs.a+.291*(detail.b-.5)+sun*.387);
                    layer *= mix(vec3(.753,.69,.592),vec3(1.066,1.049,1.017),fade);
                }
                if (livery==22 || livery==32) {
                    float stain = sin(steel.x*2.1+steel.y*1.3+sin(steel.z*2.8))
                                + cos(steel.z*2.97+steel.x*3.31+patina*9.);
                    float variation=smoothstep(.19,.32,stain+.6*(runs.a-.5));
                    layer *= mix(vec3(.856,.899,.863),vec3(1.02,.997,.947),variation);
                }
                if (livery==33) {
                    // Long olive or desert bands across a different base coat.
                    // Project in body space, including the independent side panels.
                    vec3 q=steel*vec3(.896,1.31,1.94);
                    float patch=sin(q.z+.77*sin(q.x+q.y*1.3)+6.*patina)
                               +.39*cos(q.x*2.131+q.z*1.91-.93*q.y)+.317*(runs.a-.5);
                    float blur=clamp(fwidth(patch),.04,.35);
                    float bar=smoothstep(.021-blur,.086+blur,patch);
                    vec3 band=patina>.65 ? vec3(.319,.36,.427) : vec3(.83,.544,.461);
                    vec3 cover=patina>.65 ? vec3(.801,.957,.73) : vec3(1.61,1.51,1.51);
                    layer*=mix(cover,band,bar);
                }
                paint *= layer + vec3(.094,.085,.062)*sun;
                if(livery==20) paint *= vec3(.761,.624,.498);
                if(livery==30) paint *= vec3(.943,.861,.716);
            }
        }
        float track = 1.-smoothstep(.37,1.947,steel.y-.73*(runs.a-.5)-.58*(detail.a-.5));
        float lips = trim && UV.y>8. ? 1. : 0.;
        float chips = smoothstep(.728,.932,detail.b+.24*(runs.b-.5)+.205*lips);
        float silt = smoothstep(.453,.814,detail.a+.53*(runs.a-.5));
        float streak = smoothstep(.51,.801,runs.a+.28*(detail.b-.5))*(1.-abs(axis.y));
        float dirt = track*(.093+.63*silt+.11*runs.b)+.127*streak;
        if (sand_wash) {
            // Rain drags the chalk coat down the leading slopes. Use local axes
            // so that one run crosses adjacent panels without a break at UV seams.
            // Water breaks into rivulets; a uniform projected stripe across a
            // whole panel reads as wood grain, particularly at a low angle.
            vec2 runoff = vec2(steel.x*.73 + steel.z*.081, steel.z*.17 - steel.y*.29);
            runoff += .034*(runs.ba-.5) + .012*(detail.ab-.5);
            vec4 stain = texture(grain,runoff+patina);
            float leading = smoothstep(.07,.72,-axis.z);
            float wash = smoothstep(.34,.73,stain.b+.27*(detail.a-.5)+.23*(runs.a-.5));
            float soil = smoothstep(.47,.77,stain.a+.36*(runs.b-.5)+.29*(detail.a-.5));
            paint *= 1.+(.13+.17*leading)*(wash-.5);
            dirt += (1.-dirt)*soil*(.06+.36*leading)*(.29+.71*track);
            chips = max(chips,leading*soil*smoothstep(.71,.87,detail.a));
        }
        if (livery>0) {
            paint=apply_ink(paint,rest_point,rest_axis,surface_id,detail,.96);
            // Edge rubbing leaves a thin bright line and intermittent undercoat.
            // Do not let a wide shot turn an entire small fitting into a glint.
            float footprint = max(length(dFdx(steel)), length(dFdy(steel)));
            float rim = smoothstep(.69,1.015,UV.y)*(.99-smoothstep(.015,.091,footprint)*.76);
            float eroded = smoothstep(.596,.849,detail.a+.49*(runs.a-.5)-.45*(detail.b-.5));
            float dusting = smoothstep(.33,.692,runs.a+.41*(detail.a-.5));
            paint *= 1.+rim*.177;
            chips = max(.37*chips,rim*eroded*.713);
            // The lower valance catches a broader tide line. Stains run
            // down both faces of a fold in this sheet's own coordinate frame.
            float apron=track*smoothstep(.56,1.47,abs(steel.x));
            vec2 veil=vec2(steel.z*.809+steel.x*.52,-steel.y*.245)+.153*patina;
            vec4 blot=texture(grain,veil+.027*(runs.ab-.49));
            float drain=smoothstep(.4,.728,blot.a+.283*(detail.a-.5));
            float polish=smoothstep(.49,.752,blot.b+.32*(runs.a-.5));
            dirt=dirt*(.54+.29*track)+.072*streak;
            dirt=clamp(dirt+(.11*dusting+.273*drain*polish)*apron,.0,.84);
            float dry_patch=1.-.117*drain-.213*apron*(1.-polish);
            paint*=dry_patch*(.926+.145*blot.b);
            chips=max(chips,apron*rim*smoothstep(.547,.782,detail.b+.3*(runs.a-.5)));
        }
        // Dry paint remains dielectric. Bare metal breaks through at chips and
        // folded lips, while a rough mineral crust dulls even a polished rim.
        float shade = mix(.38,1.,smoothstep(.24,1.31,steel.y));
        float film = wetness*clamp(.34+.53*axis.y+.38*(detail.b-.4)+.46*streak,.12,1.);
        vec3 earth = mix(vec3(.085,.056,.036),vec3(.221,.164,.101),silt);
        float reveal = chips*(1.-dirt);
        vec3 worn = mix(paint,vec3(.272,.243,.201),reveal*.79);
        worn = mix(worn,earth,dirt);
        float mottling = (.651+.697*detail.b)*(.793+.423*runs.b)*(.955+.089*patina);
        ALBEDO = max(vec3(.003),worn*shade*mottling)*(1.-film*(.109+.417*dirt));
        float roughness = clamp(.61+dirt*.359+(detail.b-.5)*.34-reveal*.326+.082*streak,.29,.934);
        float metal = .018+.764*reveal;
        if (surface_pass) {
            vec3 packed = texture(rough,UV).rgb;
            metal = max(metal,packed.b*(.42-.33*dirt));
            roughness = mix(roughness,packed.g,.352*(1.-dirt));
        }
        METALLIC = metal;
        ROUGHNESS = mix(roughness,.208,film*.79);
        CLEARCOAT = .73*film;
        CLEARCOAT_ROUGHNESS = .152+.148*dirt;
        if (normal_pass) {
            NORMAL_MAP = texture(relief,UV).rgb;
            NORMAL_MAP_DEPTH = .79;
        }
        NORMAL = normalize(NORMAL+local_view*scuff*(.274+.49*dirt));
        if (livery>0 && surface_id>1.5) {
            if (surface_id<2.5) {
                METALLIC=.451+.164*detail.b;
                ROUGHNESS=clamp(.588-.233*film+.16*(detail.a-.5),.251,.769);
                ALBEDO=mix(paint*(.709+.566*detail.b),ALBEDO,.347);
            } else if (surface_id<3.5) {
                // Coated vision blocks, lamp lenses and dark hatch glass. Use
                // the active sky and reflection probes, never a baked glint.
                float grazing=pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.);
                float soil=smoothstep(.46,.761,detail.a+.238*track);
                ALBEDO=mix(paint*(.871+.39*detail.b),vec3(.163,.116,.068),.112*soil);
                ALBEDO+=vec3(.021,.04,.058)*grazing;
                METALLIC=.227;
                SPECULAR=.69;
                ROUGHNESS=.132+.173*soil-.053*film;
                CLEARCOAT=.901;
                CLEARCOAT_ROUGHNESS=.106;
            } else if (surface_id>4.5) {
                // Scanned bark and end grain, with the original sunlight and
                // rain. The wrap gradients stay continuous at the underside.
                vec3 timber=rest_point;
                if(livery==33) {
                    timber=vec3(rest_point.z-.78,rest_point.y-1.492,1.769-rest_point.x)/.817
                          +vec3(.0,.657,3.476);
                }
                vec2 r=timber.yz-vec2(.657,3.476);
                vec2 uv_log;
                vec2 dx;
                vec2 dy;
                if(surface_id<5.5) {
                    vec2 a=vec2(-r.y,r.x)*(.0795775/max(.001,dot(r,r)));
                    uv_log=vec2(timber.x*.619,.25+atan(r.y,r.x)*.0788);
                    dx=vec2(dFdx(timber.x)*.619,dot(a,dFdx(r)));
                    dy=vec2(dFdy(timber.x)*.619,dot(a,dFdy(r)));
                } else {
                    uv_log=vec2(timber.x>.0?.75:.25,.75)+r*1.72;
                    dx=dFdx(r)*1.72;
                    dy=dFdy(r)*1.72;
                }
                vec3 fibre=textureGrad(base,uv_log,dx,dy).rgb;
                vec3 wood=paint*(.353+fibre*3.61);
                ALBEDO=mix(wood,earth,.23*dirt)*(1.-.35*film);
                ROUGHNESS=.923-.34*film;
                SPECULAR=.233;
                METALLIC=.0;
            } else {
                ALBEDO=mix(paint,ALBEDO,.43);
                ROUGHNESS=.846-.22*film;
                SPECULAR=.28;
                METALLIC=.0;
            }
        }
        if (trim && UV.y < -29.5) {
            // Dark enamel, damp castings and the bright edges of the pins.
            ALBEDO = paint*(.65+.51*detail.b)*(.94-.12*film);
            METALLIC = smoothstep(.042,.17,mid)*.61;
            ROUGHNESS = clamp(.49-.19*film+.24*(detail.b-.48),.19,.62);
        }
    }
    // [FICTIONAL] The leading wheel leaves a fan across the lower door.
    // A belt carries a lower, continuous line between the two ends.
    if (pickup.x+pickup.y>.002) {
        float side = smoothstep(-.34,.34,steel.x);
        float film = mix(pickup.x,pickup.y,side);
        float edge = smoothstep(.15,.92,abs(steel.x)/max(.25,arches.z));
        float y = max(0.,steel.y);
        vec2 offset = steel.z-arches.xy-vec2(.61,.43)*y;
        float arch = 1.-smoothstep(.33,1.22+.36*y,min(abs(offset.x),abs(offset.y)));
        float band = smoothstep(arches.x-.7,arches.x+.08,steel.z)*(1.-smoothstep(arches.y,arches.y+.74,steel.z));
        float spray = mix(arch,max(.65*arch,.54*band),arches.w);
        vec2 q = vec2(steel.z+.46*steel.x-.1*y,steel.y+.38*steel.x);
        vec4 chips = texture(sediment,q/.97+patina);
        float edge_height = .29+.47*film+(.43+.39*film)*spray*edge;
        float top = edge_height-y+.6*(chips.b-.5)+.7*(detail.a-.5);
        float bank = smoothstep(-.11,.19,top);
        float spots = smoothstep(.65,.85,chips.b+.22*(detail.b-.5))*smoothstep(-.59,.12,top);
        float coverage = film*clamp(bank*.91+spots,0.,1.);
        if (glass) coverage *= .24*spots;
        if (textile) coverage *= .65;
        clinging(chips,coverage,ALBEDO,ROUGHNESS,METALLIC,CLEARCOAT);
        NORMAL=normalize(NORMAL+local_view*vec3(chips.g-.5,chips.r-.5,chips.g-.5)*(.69*coverage));
    }
    if (apertures && fired.x>.5) {
        float carbon=smoothstep(.12,.74,detail.a+.29*detail.b-.07*axis.z);
        ALBEDO=mix(ALBEDO,ALBEDO*.056+vec3(.0031,.0028,.0022),.661+.337*carbon);
        float heat=fired.y*fired.y;
        EMISSION+=vec3(.857,.084,.007)*heat*(.24+.53*detail.b);
        ROUGHNESS=mix(.677,.899,carbon);
        METALLIC*=.14;
        CLEARCOAT*=.19;
    }
    if (loss > .0 && textile) {
        // Broken cloth keeps a matte weave with frayed pale fibers.
        // Never apply rust, bare metal or polished chips to canvas.
        float mark = closest_scar(rest_point);
        float soot = 1.-smoothstep(.15,1.16,mark + .61*(detail.b-.48));
        float age = loose.w<.5 ? 1.+loose.w : clamp(mod(loose.w-1.,2.),.0,1.);
        float spill = smoothstep(.54,.972,loss)*(.22+.56*age);
        float fray = smoothstep(.44,.89,detail.a+.38*detail.b);
        float stain = max(soot,spill*(.69+.33*fray));
        vec3 yarn = mix(vec3(.009,.008,.007),vec3(.059,.051,.039),fray);
        ALBEDO = mix(ALBEDO,yarn*(.74+.46*detail.b),stain);
        ALBEDO += vec3(.029,.028,.022)*smoothstep(.73,.89,detail.b)*stain;
        if (loose.w>3.) {
            vec2 bias=rest_point.zy+rest_point.x*vec2(.71,.593);
            vec4 stress=texture(grain,bias*1.88+patina);
            float wring = smoothstep(3.04,3.58,loose.w);
            float edge = smoothstep(.29,1.04,UV2.x+.57*(stress.b-.51));
            float scar = smoothstep(.41,.912,.18*UV2.y+.44*stress.a+.31*detail.a+.29*edge);
            float smoke = smoothstep(.38,.731,stress.b+.32*(UV2.y-.47)+.23*edge);
            vec3 ash = vec3(.014,.013,.011)*(.58+stress.b+.49*smoke);
            ALBEDO = mix(ALBEDO,ash,(.17+.49*edge+.27*scar)*wring);
            ALBEDO *= mix(vec3(1.),vec3(.43,.54,.57)*(.77+.54*stress.a),wring);
            ALBEDO += vec3(.054,.046,.034)*edge*wring*smoothstep(.74,.91,stress.b);
            vec3 seam=cross(dFdx(VERTEX),dFdy(VERTEX));
            seam*=inversesqrt(max(dot(seam,seam),1.e-18));
            if (dot(seam,NORMAL)<.0) seam=-seam;
            NORMAL=normalize(mix(NORMAL,seam,.26*smoothstep(3.3,3.96,loose.w))+local_view*scuff*.54*wring);
        }
        ROUGHNESS = max(.81,ROUGHNESS);
        METALLIC = .0;
        CLEARCOAT = .0;
    } else if (loss > .0) {
        vec3 finish = ALBEDO;
        float roughness = ROUGHNESS;
        float metal = METALLIC;
        weather_damage(rest_point,detail.b,glass,ALBEDO,ROUGHNESS,METALLIC,CLEARCOAT);
        if (!glass && loss >= .999) {
            // Charring spreads out from a mark. Chipped paint between
            // folds survives longer on the intact, cooler returns.
            float t = loose.w<.5 ? 1.+loose.w : clamp(mod(loose.w-1.,2.),.0,1.);
            float mask = smoothstep(.39,1.64,closest_scar(rest_point));
            vec3 p = rest_point*vec3(2.48,2.06,1.59);
            float wave = .49+.29*sin(dot(p,vec3(.74,.67,.49))+fire_seed)+.41*(detail.b-.45);
            if (arches.w>.5) {
                // Spectrally cool scale with a warm, rough oxidised margin.
                // Sample the same iron over the retained and released parts.
                vec3 q=rest_point*vec3(.328,-.328,.328)+fract(fire_seed*vec3(.31,.77,.51));
                vec4 large=texture(scale_map,q.zy)*w.x+texture(scale_map,q.xz)*w.y
                          +texture(scale_map,q.xy)*w.z;
                vec3 micro_uv=1.713*uv+q.zxy*.061;
                vec4 x=texture(scale_map,micro_uv.zy);
                vec4 y=texture(scale_map,micro_uv.xz);
                vec4 z=texture(scale_map,micro_uv.xy);
                vec4 iron=x*w.x+y*w.y+z*w.z;
                vec3 groove=vec3(.0,.502-x.g,x.r-.502)*w.x+
                            vec3(y.r-.502,.0,y.g-.502)*w.y+
                            vec3(z.r-.502,.502-z.g,.0)*w.z;
                float flecks=iron.b-.46;
                float exposed=smoothstep(.318,.876,large.a+.443*flecks);
                float flake=smoothstep(.42,.86,iron.a+.21*(detail.b-.49));
                float dust=clamp(large.b*.62+.38*iron.b,.0,1.);
                float peak=smoothstep(.27,.85,dust+.253*(wave-.46));
                float streak=sin(.431*rest_point.x+.691*rest_point.z+fire_seed);
                float keep_coat=smoothstep(.42,.854,large.a*.481+.226*iron.a+.22*wave+.146*streak);
                float protected_part=mask*smoothstep(.21,.48,keep_coat+.196*flake);
                float high_area=smoothstep(.34,1.78,rest_point.y);
                float chimney=1.-smoothstep(.96,2.37,length(rest_point.xz-vec2(.0,fixed_seat.y))+.59*(large.b-.51));
                float column=clamp(.58*chimney+.6*(1.-mask)+.37*high_area,.0,1.);
                float burn=t*(.44+.46*column-.31*protected_part);
                float residue=mix(.24,.84,smoothstep(.14,.98,mask));
                vec3 core=mix(vec3(.014,.015,.014),vec3(.16,.158,.151),peak);
                vec3 oxide=mix(vec3(.031,.022,.017),vec3(.178,.102,.069),dust);
                float blacken=smoothstep(.486,.882,.63*column+.31*wave+.29*large.b-.22*flake);
                vec3 steel_tint=mix(oxide,core,clamp(.14+exposed,.0,1.));
                steel_tint=mix(steel_tint,vec3(.013,.012,.011),.77*blacken);
                steel_tint*=.782+.487*flake+.517*flecks;
                vec3 surface=mix(ALBEDO,steel_tint,clamp(burn*(.736+.31*residue),.0,1.));
                float intact_area=mask*mix(.625,.518-.427*column+.433*protected_part,t);
                ALBEDO=mix(surface,finish*(.712+.292*dust),intact_area);
                ROUGHNESS=mix(mix(.944,.458,flake*exposed),roughness,intact_area);
                METALLIC=mix(.093+.36*exposed*flake,metal,intact_area);
                NORMAL=normalize(NORMAL+local_view*groove*(.61+.61*burn));
            } else {
                float saved = mask*mix(.74,.11+.31*smoothstep(.41,.81,wave),t);
                ALBEDO = mix(ALBEDO,finish*mix(.53,.89,wave),saved);
                ROUGHNESS = mix(ROUGHNESS,roughness,saved*.73);
                METALLIC = mix(METALLIC,metal,saved);
            }
        }
    }
    if (loss>0. && !glass && !textile && loose.w<.5) {
        fold_finish(rest_point,FRONT_FACING ? rest_axis : -rest_axis,local_view,detail.b,
                    cross(dFdx(VERTEX),dFdy(VERTEX)),VIEW,NORMAL,ALBEDO,ROUGHNESS,METALLIC,CLEARCOAT);
    }
    if (glass && loss>0.) {
        float charred = smoothstep(.64,.97,loss);
        float near_mark = 1.-smoothstep(.33,1.86,closest_scar(rest_point));
        float phase = dot(rest_point.xz,vec2(1.71,2.05))+fire_seed;
        float broken = max(near_mark,smoothstep(.37,.83,loss)*(.74+.23*cos(phase)));
        EMISSION *= (1.-.9*broken)*(1.-charred);
        if (UV.x>=-.5) {
            // Side-window and windscreen surfaces share the same inset seal.
            // A partial fracture catches light before the pane darkens.
            vec2 pane = UV - vec2(0.,UV.y>1.5 ? 2. : 0.);
            float inside = rounded(pane-.5,vec2(.46,.452),.057);
            vec4 split = vehicle_glass(pane,dFdx(pane),dFdy(pane),COLOR);
            float seam = inside*(1.-charred);
            float gap = seam*split.r;
            float edge_light = seam*split.b;
            float crack = seam*split.g;
            ALBEDO = mix(ALBEDO,opening_tint,gap);
            ALBEDO = mix(ALBEDO,vec3(.021,.023,.022),crack*.92);
            ALBEDO = mix(ALBEDO,vec3(.59,.63,.61),edge_light*.81);
            ROUGHNESS = mix(ROUGHNESS,.685,max(crack,edge_light));
            SPECULAR *= 1.-.97*gap;
            EMISSION *= 1.-gap;
            vec3 turn = vec3(split.a*.19,split.a*.49,-split.a*.15);
            NORMAL = normalize(NORMAL+local_view*turn*seam);
            float cut = smoothstep(.03,.112,min(min(pane.x,1.-pane.x),min(pane.y,1.-pane.y))+.084*(detail.a-.62));
            ALBEDO = mix(ALBEDO,opening_tint,inside*charred*cut);
            SPECULAR *= 1.-inside*charred*.89;
#ifdef CAB_VIEW
            float chips=smoothstep(.0,.72,max(crack,edge_light));
            float hole=max(gap,inside*charred*cut);
            float fractured=mix(ALPHA,.97,chips)*(1.-hole);
            ALPHA=mix(ALPHA,fractured,1.-smoothstep(15.,24.,length(VERTEX)));
#endif
        }
    }
}
