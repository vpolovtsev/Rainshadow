// [FICTIONAL] Shared vegetation response for standing and overturned plants.
#include "res://code/terrain/relief.gdshaderinc"
#include "res://code/terrain/pressure.gdshaderinc"

global uniform float field_time;
global uniform float wetness;
uniform sampler2D canopy : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D groves : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D micro : filter_linear_mipmap_anisotropic;
uniform sampler2D cloudlets : repeat_enable, filter_linear;
uniform sampler2D clearings : repeat_disable, filter_linear;
uniform sampler2D shelter : repeat_disable, filter_linear;
uniform sampler2D pressed : repeat_disable, filter_nearest;
uniform vec3 press_map;
uniform vec4 downdraft_a=vec4(0.);
uniform vec4 downdraft_b=vec4(0.);

// A quiet centre, an advancing curl underneath the outer blades and a
// short, turbulent recovery. World space keeps the disturbance under the
// shaft rather than attached to the camera or a tiled grass cluster.
vec3 flatten_grass(vec4 hub,vec2 p,float seed) {
	vec2 r=p-hub.xy;
	float d2=dot(r,r);
	if(hub.w<=.001 || d2>hub.z*hub.z*4.64) return vec3(0.);
	float len=sqrt(max(.0001,d2));
	vec2 radial=r/len;
	float t=len/max(.001,hub.z);
	float curl=sin(2.98*len-12.32*field_time+seed*3.);
	float wave=.77+.159*curl+.071*sin(13.21*len-18.11*field_time+seed*23.);
	float push=hub.w*wave*(1.-smoothstep(.74,2.15,t));
	float side=push*smoothstep(.077,.549,t);
	vec2 flow=radial+vec2(-radial.y,radial.x)*(.14+.18*curl);
	return vec3(flow*side,push*(.77+.17*side));
}
uniform float field_span;
uniform float snow;
uniform int species;
uniform bool ground_cover;
uniform bool swathe;
uniform bool blades;
uniform bool wild;
uniform bool sprays;
uniform sampler2DArray ribbons : filter_linear_mipmap, repeat_disable;
varying flat float group_index;
uniform float transition = 1.;
#include "res://code/growth/habitat.gdshaderinc"
uniform float pitch;
uniform float reach;
uniform float recede;
uniform float abundance;

varying vec3 grade;
varying float straw;
varying float exposure;
varying float upper;
varying float coverage;
#include "res://code/growth/rind.gdshaderinc"

#ifdef TOPPLED
#include "res://code/growth/fracture.gdshaderinc"
#endif

// The same traveling pressure front moves all strata, but not in lockstep.
// Stiff leaders lag the front, fronds ripple and fine grasses flutter fastest.
vec2 wind_at(vec2 p, vec3 offset, float phase, bool tree) {
	vec2 sweep = vec2(1.94,.62) * field_time;
	float gale = textureLod(cloudlets, (p-sweep)*.008, 0.).r;
	float wave = dot(p-sweep,vec2(1.33,.77)) + 2.6*gale;
	float pulse = sin(wave + (tree ? -.73 : 0.));
	float tip = sin(dot(offset,vec3(2.7,.93,1.73)) + phase*33. + field_time*(tree ? 3.9 : 8.3));
	float bend = .12 + gale*gale * (1.64 + .86*pulse + .23*tip);
	return vec2(bend,.29*bend + .17*gale*tip);
}

// A site belongs to the world, not the recycled mesh patch that carries it.
vec3 scatter(vec2 p) {
	vec3 r = fract(p.xyx * vec3(.1031,.11369,.13787));
	r += dot(r, r.yzx + 33.33);
	return fract((r.xxy + r.yxx)*r.zyx);
}

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float h = clamp(UV2.y, 0., 1.);
	#ifdef TOPPLED
	vec4 marking=foliage_tone;
	cambium=(VERTEX-split_at.xyz)/max(.001,split_at.w);
	above_tear=UV2.x>9.5 ? 1. : split_height(cambium);
	ground_shade=1.;
	vec2 garden=old_root.xz;
#else
	vec4 marking=INSTANCE_CUSTOM;
	vec2 garden=base.xz;
#endif
	float age = marking.r;
	float phase = marking.g;
	float root = marking.b;
	float wet = .5;
	float flush = .5;
	float parcel = .55;
	float meadow = .5;
	float canopy_cover = 0.;
	float pressure = 0.;
	bool grain = species < 2;
	bool bloom = species == 3 || species == 4;
	bool rock = species == 7 || species == 12;
	bool fallen = species == 15;
	bool tree = species >= 9 && !rock && !fallen;
	bool culled = false;
	coverage = 1.;
	group_index=0.;
	vec3 stem = VERTEX;
	core_pos=VERTEX;
	if (ground_cover) {
		vec3 j = scatter(floor(base.xz*127.) + 17.*marking.xy);
		base.xz += (j.xy-.5) * (.94*pitch);
		age = fract(age+j.y);
		phase = fract(phase+j.x);
		root = fract(root+j.z);
		vec2 p = base.xz;
		if (blades) {
			vec2 local = UV;
			p += (mat3(MODEL_MATRIX)*vec3(local.x,0.,local.y)).xz;
			// Vary height, growth and fade at each root. No coordinated
			// pop at a circular tile edge as the camera crosses the field.
			vec3 seed = scatter(floor(p*369.));
			phase = fract(phase+seed.y);
			// The sedge and dry grass form tight bunches. One common
			// colony decision, separate surface heights at every foot.
			if (!(wild && rs_region>=3)) root = fract(root+seed.x);
			age = fract(age+seed.z);
			group_index=floor(8.*age);
		}
		vec3 sight = base - MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
		culled = dot(sight.xz,sight.xz) > reach*reach;
		if (!culled) {
			ivec4 bounds = rs_bounds(p);
			float edge = rs_edge(rs_routes(p,bounds));
			vec3 yard = rs_yard(p,bounds);
			float opening = textureLod(clearings, p / field_span + .5, 0.).r;
			// On the 48 m starting benches only the inner drive is bare.
			// The service walks are in clearings; the roads use their own edge.
			float apron = smoothstep(-37.,-34.,yard.z);
			// Short runners colonise cracks in the gravel. Tall material
			// stays outside the lip; windblown litter reaches the seal.
			float shoulder = (rs_region == 2 ? 2.38 : .52) + .54*phase;
			shoulder += swathe ? .64 : (species == 0 ? -.17 : .26);
			if (wild && rs_region==2) shoulder=2.06+.23*phase;
			if (fallen) shoulder = -.67;
			culled = edge < shoulder || opening < .43 || apron <= .0;
			if (!culled) {
				float close_cut = 1.-smoothstep(.49,.95,opening);
				// Do not stamp a ploughed field through the village green.
				float field = smoothstep(3.4,8.1,edge)*smoothstep(-15.,-2.,yard.z);
				vec2 crop_data = textureLod(rs_cover,rs_map(p),0.).rg;
				float crop = rs_region == 0 ? crop_data.g*field : 0.;
				if (rs_region == 0) parcel = mix(.64,crop_data.r,field);
				float damp = rs_region == 2 ? 0. : 1.-smoothstep(.46,2.3,abs(edge-2.75));
				canopy_cover = textureLod(shelter, p/field_span+.5, 0.).r;
				wet = textureLod(cloudlets,p*.0043,0.).r;
				flush = textureLod(cloudlets,p*.043 + .74,0.).r;
				float patch = smoothstep(.32,.69,.44*wet+.56*flush);
				float cover = abundance*(.59 + .78*patch + .36*damp);
				if (grain) {
					// Short grass knits neighbouring clumps together even in
					// the dry gaps. High, airy seed heads prefer damp pockets.
					if (species == 0) cover = abundance*(.68+.71*patch+.26*damp);
					else cover *= (.37+1.01*patch+.37*damp)*(1.-.19*close_cut);
					cover *= (1.-.76*canopy_cover)*smoothstep(.25,1.41,edge+.47*flush);
					meadow=rs_meadow(p,flush,wet);
					float clump=.64+.81*meadow;
					if (rs_region==3) clump=.012+1.03*meadow*meadow;
					if (rs_region==4) clump=.16+1.29*meadow;
					if (wild) {
						cover=abundance*(.16+.91*meadow);
						if (rs_region==0) cover*=.57+.55*damp-.21*close_cut;
						if (rs_region==1) cover*=.31+1.31*canopy_cover+.27*damp;
						if (rs_region==2) cover*=.51+1.09*(1.-smoothstep(2.65,3.52,edge));
						if (rs_region>=3) {
							// Test bunches at their centre. Sample the soil and wheel
							// marks separately at each blade for the actual fold.
							float colony=rs_meadow(base.xz,textureLod(cloudlets,base.xz*.043+.74,0.).r,wet);
							cover=abundance*(.19+.86*colony);
							if (rs_region==3) cover*=.69+.36*(1.-wet);
						}
						if (rs_region==4) cover*=.62+.31*damp;
					} else {
						cover*=clump;
						if (rs_region==3 && !swathe) cover*=.24;
						if (rs_region==4 && !swathe) cover*=.53;
					}
				} else if (fallen) {
					float windrow = 1.-smoothstep(.22,1.26,abs(edge-.14));
					cover = abundance*(.028+.88*windrow+.93*canopy_cover+.21*damp);
					cover *= .09+.97*smoothstep(.32,.64,flush+.14*(wet-.5));
				} else if (rock) {
					cover = abundance*(1.07-wet);
				} else {
					// Each family colonises a different moisture band, with ferns
					// in the shade, and drought scrub on the opposite slopes.
					float niche = textureLod(cloudlets,p*.046 + float(species)*.27,0.).r;
					if (species == 5) niche += canopy_cover*.42+.19*damp-.17;
					if (species == 6) niche += (.5-wet)*.78 + .12*(.5-damp);
					if (bloom) cover *= (.08+1.25*smoothstep(.42,.71,niche+.16*damp))*(1.-.81*canopy_cover);
					else cover *= smoothstep(.35,.7,niche)*(.68+.43*patch)*(1.-.78*close_cut);
				}
				cover *= apron * (1.-crop*.99);
				culled = root > cover;
				if (!culled) {
					vec2 earth = rs_stamp(p);
					float y = rs_level(p,yard,edge)+earth.x;
					// [FICTIONAL] Re-root ground cover at its pressed height.
					// Fold the short plants in a rut after transient stems recover.
					if(rut_active && dot(sight.xz,sight.xz)<10404.) {
						vec3 page=rut_address(p);
						if(page.z>=0.) {
							vec4 contact=textureLod(rut_pages,page,0.);
							float near_lane=1.-smoothstep(56.,102.,length(sight.xz));
							y+=(.024*contact.g-.062*contact.r)*near_lane;
							pressure=near_lane*smoothstep(.075,.455,contact.a);
						}
					}
					sight.y = y - MAIN_CAM_INV_VIEW_MATRIX[3].y;
					float dist = length(sight);
					float fade = 1.-smoothstep(recede,reach,dist);
					// At survey angles individual stems flatten to subpixel
					// lines. Hand them over to the scanned ground cover.
					if (blades) fade = 1.-smoothstep(recede,reach,dist+(.5-phase)*1.41);
					if (swathe) {
						fade *= smoothstep(15.,34.,dist);
						fade *= 1.-smoothstep(.26,.57,abs(sight.y)/max(.01,dist));
					}
					// Look down between individual blades at close range. The
					// narrow backdrop strips show only near the horizon, where
					// their inclination does not make lines on the ground.
					if (grain && UV2.x < 0. && !blades && !swathe) {
						float slope = abs(sight.y)/max(.01,dist);
						float view_distance=dist/max(.5,transition)+5.9*(phase-.5);
						fade *= smoothstep(6.3,14.5,view_distance)*(1.-smoothstep(.12,.41,slope));
					}
					if (!grain && !rock && !fallen && UV2.x < 0.) {
						// Broad cutouts flatten at the feet of close shrubs.
						float threshold=dist/max(.5,transition)+1.12*(phase-.5);
						fade*=smoothstep(3.47,7.93,threshold);
					}
					culled = fade <= 0. || earth.y >= 1.;
					// Lower the skyline into the field before retiring these
					// colonies; shrinking their footprint creates polka dots.
					float vigor = grain || bloom ? .79+.64*patch+.21*damp+.23*phase : .46+.86*patch+.37*damp+.29*phase;
					if (grain) {
						vigor*=.78+.34*meadow;
						if (wild) vigor=(.62+.48*patch+.32*phase+.11*damp)*(.77+.31*meadow);
					}
					if (fallen) {
						UV = vec2(.347+.165*floor(phase*3.)+.157*UV.x,.012+.41*UV.y);
						stem *= fade;
						stem.y *= .54+phase;
						coverage = fade;
					} else if (!rock) {
						float mow = 1.-close_cut*(grain || bloom ? .28 : .48);
						mow *= .34+.66*smoothstep(.51,2.75,edge+.65*phase);
						if (dist<34.) {
							vec2 pos = (p-press_map.xy)*press_map.z;
							if (all(greaterThan(pos,vec2(0.))) && all(lessThan(pos,vec2(1.)))) {
								float recovery = textureLod(pressed,pos,0.).r-field_time;
								pressure = max(pressure,smoothstep(0.,3.9,recovery)*(1.-smoothstep(18.,24.,dist)));
							}
						}
						mow *= 1.-.81*pressure;
						if (species == 6) mow *= .58+.42*smoothstep(3.,9.,dist);
						stem.y *= vigor*mow*(1.-.71*crop)*(.64+.36*apron);
						if (!blades) stem.xz *= .89+.28*patch;
						// A shrinking spray looks like a black line in an
						// overflight. Thin its silhouette while it still stands.
						stem.y *= grain && !blades && UV2.x<0. ? .76+.24*fade : .35+.65*fade;
						coverage = fade;
					} else {
						stem *= fade;
					}
					stem *= 1.-earth.y;
					base.y = y + (fallen ? .003 : (rock ? -.015 : (swathe ? -.021 : -.009)));
					// Follow the sloping shoulder separately at each end of a
					// spray, especially across the gutter and rolled curb.
					if ((!blades && UV2.x < 0. || fallen) && edge < 9.) {
						vec2 q = p + (mat3(MODEL_MATRIX)*stem).xz;
						base.y += (rs_roadbed(verge(q))-rs_roadbed(edge))*(1.-yard.y);
					}
				}
			}
		}
	}
	if (culled) {
		VERTEX = vec3(0.);
	} else {
		float dry = rs_region == 3 ? .69 : (rs_region == 4 ? .62 : .04);
		if (grain && rs_region == 0) dry += .74*(1.-smoothstep(.1,.59,parcel));
		if (tree) dry *= .42;
		if (fallen) dry = .72;
		straw = rock ? 0. : clamp(dry + .39*age + .72*(.5-wet) - .11,0.,1.);
		exposure = rock ? .72+.28*smoothstep(.04,.69,h) : mix(.36,1.13,sqrt(h));
		if (grain) exposure = (blades ? .38 : .24) + (sprays ? .62 : .76)*smoothstep(.0,.74,h);
		if (wild) {
			exposure=.38+.71*smoothstep(.0,.8,h);
			straw*=rs_region==4 ? .16 : (rs_region==3 ? .45 : .38);
		} else if (blades && rs_region>=3) {
			straw=max(straw,rs_region==3 ? .94 : .73);
		}
		grade = mix(vec3(.82,1.,.94),vec3(1.16,.99,.89),age);
		grade *= (.81+.4*phase)*(.74+.52*flush)*(1.-.36*canopy_cover);
		if (grain) grade *= mix(vec3(.61,.81,.61),vec3(1.1,.95,.76),smoothstep(.26,.82,flush+.26*age))*(1.-.28*pressure);
		if (wild) grade=mix(grade,vec3(.91,.87,.83),.52);
		if (sprays) grade*=mix(vec3(.70,.73,.65),vec3(1.),smoothstep(.31,.71,flush+.11*phase));
		if (fallen) grade *= mix(vec3(.67,.53,.37),vec3(1.52,.81,.43),age);
		if (tree || species == 8) {
			float aspect = textureLod(cloudlets, (garden+stem.xz+stem.y*.48)*.026, 0.).r;
			// Two-sided needles pass more sky light than the wood. Keep
			// some light under the crown even where cards overlap.
			float lamina=(UV2.x>=9.5 && UV2.x<21.5) ? 1. : 0.;
			float bounce=mix(COLOR.r,.31+.86*COLOR.r,lamina);
			grade *= bounce*(.61+.73*aspect);
			float pressure_light = marking.a;
			bool needle = species == 9 || species == 10;
			if (species == 8) grade *= vec3(.36,.48,.46)*(.76+.55*root);
			else if (needle) {
				grade *= species == 9 ? vec3(.71,.89,.73) : vec3(.62,.83,1.04);
				grade *= mix(vec3(.84,.97,.91),vec3(1.24,1.04,.79),age);
			} else {
				if (species == 13) grade *= vec3(1.,.89,.77);
				else if (species == 14) grade *= vec3(.79,.84,.62);
				else grade *= vec3(.59,.79,.74);
				grade *= mix(vec3(.78,.94,1.03),vec3(1.53,.87,.59),smoothstep(.21,.98,age));
			}
			// Crowded leaders lose low branches; open-grown trees spread.
			// Shape the scan and both sliced LODs with the same height ramp.
			float skirt = (1.-smoothstep(.09,.51,h))*pressure_light;
			float branch = smoothstep(.025,.29,dot(stem.xz,stem.xz));
			float taper = needle ? 1.-.61*skirt*branch : 1.+.11*(1.-pressure_light)*h;
			stem.xz *= taper*(1. + (aspect-.5)*.58*h);
			vec2 lean = vec2(phase-.5,root-.5);
			stem.y += dot(stem.xz,lean)*.31*h;
			stem.xz += lean*stem.y*.09*h;
			grade *= 1.-.33*skirt;
		}
		if (rock && rs_region != 3) grade *= vec3(.72,.92,1.12);
		mat3 m = mat3(MODEL_MATRIX);
		vec3 world_offset = m * stem;
		if (!rock && !fallen) {
			vec2 gust = wind_at(base.xz,world_offset,phase,tree);
			float bend = tree ? .013*world_offset.y : (ground_cover ? .34*world_offset.y : .089);
			if (wild) bend*=rs_region==1 ? .32 : .69;
			vec2 sway = gust*h*h*bend;
			sway += vec2(.112,.077)*pressure*h*h;
			if(ground_cover && (downdraft_a.w>0. || downdraft_b.w>0.)){
				vec3 air=flatten_grass(downdraft_a,base.xz,phase);
				if(downdraft_b.w>0.) air+=flatten_grass(downdraft_b,base.xz,phase);
				float weight=smoothstep(.03,1.,h);
				float size=max(.0,world_offset.y);
				sway=mix(sway,air.xy*size,weight*clamp(air.z*1.91,.0,1.));
				world_offset.y-=size*weight*min(.71,air.z*.664);
			}
			#ifdef TOPPLED
			// The early impulse runs up the stem. At landing, each spray
			// rebounds on a different phase before the wind subsides.
			float tip=smoothstep(.19,.92,h);
			float roll=collapse.y;
			float give=tip*collapse.z*min(1.68,.13*old_root.w);
			float shake=dot(stem.xz,vec2(1.61,3.45))+collapse.w*22.-h*5.51;
			vec3 spring=vec3(sin(shake),.64+.23*cos(shake*1.45),cos(shake*.94));
			world_offset+=spring*give;
			sway*=1.-.93*roll;
#endif
			world_offset.xz += sway;
			world_offset.y -= .14*abs(sway.x);
		}
		#ifdef TOPPLED
		if(collapse.y>.24) {
			float flex=rock ? .0 : smoothstep(1.25,3.03,length(cambium.xz));
			if (species==8) flex=1.;
			vec4 pressed_branch=land_bough(base,world_offset,flex,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
			world_offset=pressed_branch.xyz;
			ground_shade=pressed_branch.w;
		}
#endif
		// Inverse of the orthogonal, non-uniformly scaled instance basis.
		vec3 offset = base - MODEL_MATRIX[3].xyz + world_offset;
		VERTEX = (offset*m) / vec3(dot(m[0],m[0]),dot(m[1],m[1]),dot(m[2],m[2]));
		if (grain) NORMAL = normalize(NORMAL*(blades ? .78 : .44) + vec3(0.,blades ? .47 : .92,0.));
		upper = clamp((MODEL_NORMAL_MATRIX * NORMAL).y, 0., 1.);
	}
}

void fragment() {
	bool proxy = UV2.x < 0. && !blades;
	bool bouquet=sprays || (wild && UV2.x < -3.5);
	bool rock = species == 7 || species == 12;
	bool grain = species < 2;
	vec4 leaf;
	float rough = .78;
	#ifdef TOPPLED
	// 0 intact, 1 rooted base, 2 broken crown and end, 3 shrubs, 4 stones.
	if(collapse.x>1.5 && collapse.x<2.5 && above_tear<.0) discard;
	bool splinter=UV2.x>21.5;
	if(splinter) {
		leaf=vec4(open_wood(cambium,COLOR.r),1.);
		rough=.81;
	} else
#endif
	if (blades) {
		leaf = vec4(COLOR.rgb,1.);
		// Separate the sunlit vein and thin margins from the green
		// lamina. Attenuate the relief before the blade is a pixel wide.
		float flank=COLOR.a*2.-1.;
		float size=1.-smoothstep(.18,.97,fwidth(flank));
		float vein=1.-smoothstep(.02,.21,abs(flank));
		float rim=smoothstep(.64,1.,abs(flank));
		leaf.rgb*=1.+size*(.21*vein+.13*rim-.11*flank-.063);
		NORMAL_MAP=vec3(.5+.31*flank,.5,1.);
		NORMAL_MAP_DEPTH=.78*size;
		rough = .69-.13*size*vein;
		if (bouquet) {
			vec2 axis=vec2(COLOR.a,UV2.y);
			vec3 bunch=texture(ribbons,vec3(axis,group_index),-.26).rgb;
			leaf.rgb*=.56+1.14*bunch.g;
			leaf.a=bunch.r;
			NORMAL_MAP=vec3(bunch.b,.5,1.);
			NORMAL_MAP_DEPTH=.38;
		}
	} else if (proxy) {
		leaf = texture(groves, UV, species >= 8 ? -.63 : -.32);
	} else {
		float slot = round(UV2.x);
		vec2 tile = vec2(mod(slot,4.),floor(slot/4.))*.25;
		float scale = .25;
		if (slot >= 14.) {
			// 14..21 occupy the final two tiles as quarter-resolution crops.
			slot -= 14.;
			scale = .125;
			tile = vec2(.5,.75) + scale*vec2(2.*floor(slot*.25)+mod(slot,2.),mod(floor(slot*.5),2.));
		}
		vec2 atlas = tile + fract(UV)*scale;
		vec2 dx = dFdx(UV)*scale;
		vec2 dy = dFdy(UV)*scale;
		leaf = textureGrad(canopy, atlas, dx, dy);
		if (grain && UV2.x < 2.) {
			vec3 dry = textureGrad(canopy, atlas + vec2(.5,0.), dx, dy).rgb;
			leaf.rgb = mix(leaf.rgb, dry, straw);
		}
		vec3 fiber = textureGrad(micro,atlas,dx,dy).rgb;
		NORMAL_MAP = vec3(fiber.rg,1.);
		NORMAL_MAP_DEPTH = rock ? 1. : .52;
		rough = fiber.b;
	}
	if (!FRONT_FACING && (proxy || grain)) NORMAL = -NORMAL;
	ALPHA = leaf.a * coverage;
	if (proxy) {
		vec3 surface = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
		ALPHA *= smoothstep(.09,species >= 8 ? .46 : .32,abs(dot(surface,VIEW)));
	}
	#ifdef TOPPLED
	if(!splinter && !rock) ALPHA *= smoothstep(.19,.5,length(VERTEX));
#else
	if (species >= 8 && species < 15 && !rock) ALPHA *= smoothstep(.86,2.05,length(VERTEX));
#endif
	ALPHA_SCISSOR_THRESHOLD = bouquet ? .29 : (proxy ? (grain ? .3 : .33) : .45);
	ALPHA_ANTIALIASING_EDGE = .17;
	ALPHA_TEXTURE_COORDINATE = UV * (proxy ? 4096. : (UV2.x < 14. ? 1024. : 512.));
	if (bouquet) ALPHA_TEXTURE_COORDINATE=vec2(COLOR.a*128.,UV2.y*256.);
	float luminance = dot(leaf.rgb, vec3(.21,.71,.08));
	vec3 base = leaf.rgb;
	if (proxy || blades || !grain || UV2.x >= 2.) base = mix(base,vec3(1.51,1.06,.6)*luminance,straw);
	if (grain) base *= vec3(.87,1.12,1.01)*(swathe ? .8 : .91);
	if (species==3 || species==4) base*=.74;
	if (species >= 8 && !rock) base = mix(base,vec3(luminance),.19);
	base *= grade*exposure;
	float plant_light = exposure;
	// Near the ground, chipped ridges catch the light even on the shaded side.
	if(species>=9 && !rock && species<15 && !proxy && UV2.x<9.5) {
		float distance_gain=1.-smoothstep(7.,25.,length(VERTEX));
		if(distance_gain>.0) {
			float pitch_wood=species==14 ? 1.17 : (species==11 ? .91 : 1.56);
			base=base*(1.+.58*distance_gain)+vec3(.014,.012,.009)*distance_gain;
			wood_relief(VERTEX,core_pos*pitch_wood,distance_gain,NORMAL,base);
			plant_light+=distance_gain*(1.-plant_light)*.25;
		}
	}
	#ifdef TOPPLED
	if(splinter) {
		base=leaf.rgb*vec3(.9,.83,.75);
		plant_light=.86;
	} else if(!rock && !proxy && collapse.x>.5) {
		float dry=(.5+.5*sin(cambium.z*32.+cambium.x*12.23))*smoothstep(-.28,.67,above_tear);
		float scuff=(1.-smoothstep(.022,.19+.26*dry,abs(above_tear)))*step(UV2.x,9.5);
		base=mix(base,vec3(.27,.134,.047),scuff*(.17+.64*dry));
	}
	base*=ground_shade;
#endif
	float cap = snow * smoothstep(.46,.97,upper) * smoothstep(.23,.88,plant_light);
	base = mix(base,vec3(.52,.58,.61),cap*(grain ? .25 : .52));
	ALBEDO = base * (1.-.16*wetness);
	AO = clamp(.47 + .51*plant_light,0.,1.);
	ROUGHNESS = clamp(rough*.75+.19-.23*wetness,.32,.96);
	SPECULAR = rock ? .32 : .17;
	bool thin_leaf=(species==8 || (species>=9 && species<15 && (proxy || (UV2.x>=9.5 && UV2.x<21.5))));
	BACKLIGHT = rock ? vec3(0.) : base*(thin_leaf ? .44 : (blades ? .43 : (grain ? .27 : .09)));
}
