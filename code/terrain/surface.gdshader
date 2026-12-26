shader_type spatial;
// [FICTIONAL] Procedural world, surface response and animation use authored game values.
render_mode world_vertex_coords, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://code/terrain/relief.gdshaderinc"

#include "res://code/terrain/pressure.gdshaderinc"

global uniform float wetness;
global uniform float field_time;
uniform sampler2DArray photos : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rut_grain : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D spoil_slope : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D survey : filter_linear_mipmap, repeat_enable;
uniform sampler2D weathering : filter_linear_mipmap, repeat_enable;
uniform sampler2D shelter : filter_linear, repeat_disable;
uniform sampler2D cloudlets : repeat_enable, filter_linear;
uniform sampler2D clearings : repeat_disable, filter_linear;
#include "res://code/growth/habitat.gdshaderinc"
uniform float field_span;
uniform sampler2D mosaic : filter_linear_mipmap, repeat_enable;
uniform float forest_edge;
#include "res://code/terrain/freight.gdshaderinc"
uniform vec3 observer;
uniform float density;
uniform int quality;
uniform bool winter;
varying vec3 ground;
varying vec4 soil_grade;
varying float pressed_y;
#include "res://code/terrain/soil.gdshaderinc"

void vertex() {
	// Coalesce every other vertex onto the parent lattice *before* the CPU
	// retires this patch. Both sides of a LOD edge use identical world samples.
	float spacing = length(MODEL_MATRIX[0].xyz) / 64.0;
	// All three odd points of a two-cell square need the same weight.
	// Moving its diagonal to the parent point before both midpoints get
	// there would turn the small triangle between them inside out.
	vec2 shift=mod(round(VERTEX.xz/spacing),2.)*spacing;
	vec2 anchor=VERTEX.xz-shift;
	vec3 gap = vec3(anchor - observer.xz, max(0.0, abs(observer.y) - 16.0));
	float boost = spacing < .25 ? 1.43 : 1.;
	float morph = smoothstep(0.85, 0.98, length(gap) / (spacing * density * boost));
	bool extra=rs_near_split(spacing,quality);
	if(extra) morph=rs_bank_morph(VERTEX.xz,anchor,observer,spacing,density);
	VERTEX.xz -= shift*morph;
	// Coalesced vertices must use identical fade distances too.
	gap.xy=VERTEX.xz-observer.xz;
	ivec4 limits = rs_bounds(VERTEX.xz);
	vec3 bench = rs_yard(VERTEX.xz,limits);
	float uncut = bench.x;
	if (bench.y<1.) uncut = rs_level(VERTEX.xz,bench,rs_edge(rs_routes(VERTEX.xz,limits)));
	vec2 dig = rs_stamp(VERTEX.xz);
	VERTEX.y = uncut+dig.x;
	soil_grade = vec4(0.,1.,0.,0.);
	if (quality>0 && dig.y>.001 && spacing<.51) {
		float h = max(.043,spacing*.68);
		if(extra) h=mix(max(.015625,spacing*.76),h,morph);
		vec2 sx = vec2(h,0.);
		vec2 sz = vec2(0.,h);
		float dx = rs_stamp(VERTEX.xz-sx).x-rs_stamp(VERTEX.xz+sx).x;
		float dz = rs_stamp(VERTEX.xz-sz).x-rs_stamp(VERTEX.xz+sz).x;
		soil_grade = vec4(normalize(vec3(dx,2.*h,dz)),smoothstep(.0,.38,dig.y));
	}
	// [FICTIONAL] Tracks are a local change to the drawn surface and
	// suspension contacts. They never alter the path grid or foundation.
	pressed_y=0.;
	if(rut_active && length(gap)<102.) {
		vec3 record=rut_address(VERTEX.xz);
		if(record.z>=0.) {
			pressed_y=rut_change(record)*(1.-smoothstep(56.,102.,length(gap)));
			VERTEX.y+=pressed_y;
		}
	}
	// Sub-centimetre grain is visual only.
	if (quality>0 && length(gap)<31.) {
		float noise_value = textureLod(rs_mounds,VERTEX.xz*.125,0.).r-.5;
		VERTEX.y += noise_value*.034*(1.-smoothstep(17.,31.,length(gap)));
	}
	ground = VERTEX;
}

struct Layer {
	vec3 color;
	vec2 normal;
	float rough;
	float grain;
};

// [FICTIONAL] Irregular seams lie below the torn sod. Project finer
// material on the sides of steep faces, independently of the plan view.
// A few washed stones show through near the lip and in aggregate pockets.
Layer exposed_bank(Layer soil, vec3 position, vec3 grade, vec3 dx, vec3 dz, vec3 work,
		float loose, float closeup, vec4 crumbs, float sheltering) {
	vec3 weights=grade*grade;
	weights*=weights;
	float walls=smoothstep(.033,.53,weights.x+weights.z);
	if(walls>.001) {
		float across=weights.x/max(.0001,weights.x+weights.z);
		vec4 a=textureGrad(photos,vec3(position.xy*.913,20.),dx.xy*.913,dz.xy*.913);
		vec4 b=textureGrad(photos,vec3(position.zy*.913,20.),dx.zy*.913,dz.zy*.913);
		vec4 embedded=mix(a,b,across);
		float strata=dot(embedded.rgb,vec3(.299,.587,.114));
		float wall=closeup*walls;
		soil.color*=mix(1.,clamp(.32+strata*2.69,.45,1.97)*(.74+.26*embedded.a),wall*.74);
		// [FICTIONAL] At very close range the stones in the horizontal
		// photograph stretch down steep faces. Wrap the loam across them
		// with the vertical coordinate and retain their directional grain.
		if(wall>.029) {
			vec2 av=position.xy*2.91, bv=position.zy*2.91;
			vec4 ax=textureGrad(photos,vec3(av,5.),dx.xy*2.91,dz.xy*2.91);
			vec4 bx=textureGrad(photos,vec3(bv,5.),dx.zy*2.91,dz.zy*2.91);
			vec4 earth=mix(ax,bx,across);
			float shadow=.56+.44*earth.a;
			vec3 umber=earth.rgb*vec3(.813,.765,.671)*shadow;
			vec4 a_h=textureGrad(spoil_slope,av*.41,dx.xy*1.193,dz.xy*1.193);
			vec4 b_h=textureGrad(spoil_slope,bv*.41,dx.zy*1.193,dz.zy*1.193);
			vec4 side=mix(a_h,b_h,across);
			soil.color=mix(soil.color,umber*(.51+.49*side.b),wall*.63);
			vec2 grade_xz=grade.xz*inversesqrt(max(.001,dot(grade.xz,grade.xz)));
			vec2 slope=vec2((1.-across)*(a_h.x-.5),across*(b_h.x-.5));
			slope-=grade_xz*(side.y-.5);
			soil.normal=mix(soil.normal,2.32*slope,wall*.676);
		}
		float height=work.x+.174+.128*(loose-.5)+.052*(crumbs.a-.45)+.117*(strata-.24);
		float seam=1.-smoothstep(.012,.066,abs(height));
		float ochre=smoothstep(.066,.53,-height);
		vec3 mineral=mix(vec3(1.),vec3(1.26,1.078,.92),ochre);
		mineral=mix(mineral,vec3(1.35,1.66,1.91),seam*(.41+.62*embedded.a));
		soil.color*=mix(vec3(1.),mineral,wall);
	}
	mat2 projection=rs_chips();
	vec2 uv=projection*position.xz;
	vec2 da=projection*dx.xz,db=projection*dz.xz;
	vec4 gravel=textureGrad(detail,vec3(uv,6.),da,db);
	vec4 tint=textureGrad(photos,vec3(uv,6.),da,db);
	float pocket=.58*work.z+.47*loose+.71*(1.-sheltering);
	float cluster=closeup*(.81-.709*walls)*(.22+.78*smoothstep(.18,.72,pocket));
	cluster*=.46+.54*smoothstep(-.62,.012,work.x);
	float reveal=gravel.w+.28*pocket+.26*(crumbs.a-.56);
	float cover=smoothstep(.72,.91,reveal)*cluster;
	float crack=smoothstep(.47,.71,reveal)*(1.-smoothstep(.69,.94,reveal));
	soil.color*=1.-.42*crack*cluster;
	vec3 shade=mix(vec3(1.),soil.color*5.,.19);
	vec3 grit=tint.rgb*vec3(.532,.441,.362)*(.47+.53*tint.a)*shade;
	soil.color=mix(soil.color,grit,cover);
	soil.normal=mix(soil.normal,(gravel.xy*2.-1.)*(projection/2.19),cover);
	soil.rough=mix(soil.rough,gravel.z,cover);
	return soil;
}

Layer scan(float layer, vec2 uv) {
	vec3 address = vec3(uv, layer);
	vec4 alb = texture(photos, address);
	vec4 map = texture(detail, address);
	return Layer(alb.rgb * (0.40 + 0.60 * alb.a), map.xy * 2.0 - 1.0, map.z, map.w);
}

Layer blend(Layer a, Layer b, float t) {
	return Layer(mix(a.color, b.color, t), mix(a.normal, b.normal, t),
		mix(a.rough, b.rough, t), mix(a.grain, b.grain, t));
}

mat2 turn(float theta) {
	vec2 cs = vec2(cos(theta), sin(theta));
	return mat2(cs, vec2(-cs.y, cs.x));
}

// Alternate between dissimilar orientations at an irregular, photographed
// breakup mask. Rotate each tangent-space normal back with its own footprint.
Layer stratum(float layer, vec2 uv, float mask) {
	Layer a = scan(layer, uv);
	mat2 rotation = mat2(vec2(-0.574, 0.819), vec2(-0.819, -0.574));
	Layer b = scan(layer, rotation * uv * 0.838 + vec2(0.273, 0.428));
	b.normal = b.normal * rotation;
	float seam = mask + (b.grain - a.grain) * 0.22;
	return blend(a, b, smoothstep(0.40, 0.59, seam));
}

float line(float distance_to_axis, float radius, float antialias) {
	return 1.0 - smoothstep(radius - antialias, radius + antialias, distance_to_axis);
}

#include "res://code/terrain/city.gdshaderinc"

Layer field(vec2 p, vec4 crop, vec4 ortho, float breakup, float close, float verge_band, float shade) {
	// Contour cultivation, wheelings and an unplanted headland. A rotation is
	// constant within each parcel, never across a whole survey district.
	float yield_change = (ortho.g - .51)*.31 + (ortho.a - .50)*.67 + (breakup-.5)*.27;
	float vigor = mix(crop.r, .55, verge_band*.78) + yield_change + (ortho.b-.5)*.23;
	float worked = clamp(crop.g * (1.0 - verge_band) * (1.08 - yield_change),0.,1.);
	float angle = crop.a * 2.8 - 0.35;
	mat2 frame = turn(angle);
	vec2 rows = frame * p;
	rows.y += (ortho.a - 0.5) * 2.11 + sin(rows.x*.042)*.68;
	float tram = abs(abs(mod(rows.y + 8.25, 16.5) - 8.25) - 0.81);
	float pixel = max(.015,fwidth(rows.y));
	float wheel = line(tram, 0.17, 0.07 + .46*pixel) * min(1.,.46/pixel);
	float planted = mix(.13,1.,smoothstep(.18,.73,worked+crop.r*.33));
	float row = sin(rows.y * 2.84) * .053 + sin(rows.y * .81) * .036;
	row *= (1. - smoothstep(.52,2.11,pixel))*planted*(.12+1.24*breakup);
	wheel *= (.41+.59*planted)*smoothstep(.11,.52,ortho.a+.22*breakup);
	float margin = 1.0 - smoothstep(0.04, 0.43, crop.b);
	float pass = line(abs(crop.b - 0.305), 0.018, 0.035);
	Layer meadow = stratum(12.0, p / 16.2, ortho.a);
	vec3 grass = mix(vec3(.217,.158,.059), vec3(.025,.076,.021), smoothstep(.09,.83,vigor));
	grass *= mix(vec3(1.),vec3(.66,.85,.91),shade);
	vec3 earth = vec3(.139,.092,.049) * (.79 + .48*ortho.a);
	float rock = dot(meadow.color, vec3(1.24, 5.31, 0.73));
	if (close > 0.0) {
		Layer leaf = stratum(0.0, p / 2.64, breakup);
		vec3 fiber = leaf.color * vec3(6.95, 9.17, 16.8);
		leaf.color = mix(fiber * grass, leaf.color * vec3(0.91, 1.04, 0.86), 0.22);
		Layer litter = scan(19.0, p / 2.38);
		litter.color *= mix(vec3(.44,.46,.29),vec3(.189,.36,.18),smoothstep(.17,.67,vigor));
		float cover = smoothstep(.19,.73,.77*breakup + .58*litter.grain - .43*leaf.grain - .16*verge_band + .47*shade);
		leaf = blend(leaf, litter, cover);
		// Broken sward: bare flecks become scrub, then a cohesive root mat.
		float exposed = smoothstep(.56,.89,1.-breakup + .31*(.45-vigor) - .21*leaf.grain);
		if (exposed > .006) {
			Layer loam = scan(5.,p/1.71);
			loam.color *= vec3(1.24,1.46,1.32);
			leaf = blend(leaf,loam,exposed*(.84-.24*verge_band));
		}
		if (vigor < 0.44) {
			Layer straw = scan(9.0, p / 2.35);
			straw.color *= vec3(0.59, 0.65, 0.48);
			leaf = blend(leaf, straw, 0.80 * (1.0 - smoothstep(0.18, 0.44, vigor)));
		}
		if (worked > 0.01) {
			// The photographed bed has a headland at both ends. Sample only
			// the uninterrupted run; field margins come from the parcel map.
			float along = fract(rows.x / 3.71 + 0.15 * ortho.a) - 0.5;
			Layer furrow = scan(1.0, vec2(0.18 + 1.28 * abs(along), rows.y / 2.65));
			furrow.normal.x *= sign(along);
			furrow.normal = furrow.normal * frame;
			Layer clod = scan(5.0, p / 2.24);
			furrow = blend(furrow, clod, smoothstep(0.23, 0.76, breakup) * 0.55);
			furrow.color *= vec3(1.60, 1.42, 1.39);
			leaf = blend(leaf, furrow, worked);
		}
		meadow.normal = mix(meadow.normal * 0.67, leaf.normal, close);
		meadow.rough = mix(meadow.rough, leaf.rough, close);
		meadow.grain = mix(meadow.grain, leaf.grain, close);
		meadow.color = mix(mix(grass, earth, worked), leaf.color, close);
	} else {
		meadow.color = mix(grass, earth, worked);
		meadow.normal *= 0.67;
	}
	float harvest = ((row-wheel*(.19+.21*worked)) * (1.-margin) - pass*.16) * (1.-verge_band);
	float hedgerow = 1.0 - smoothstep(0.0, 0.15, crop.b);
	float seed = clamp(rock,.04,1.16);
	meadow.color *= max(.17,1. + harvest + (ortho.b-.5)*.96 + (breakup-.5)*.58 - hedgerow*.34) * (.51 + .74*seed);
	meadow.color *= mix(vec3(1.08,1.03,.94),vec3(.81,.93,.82),smoothstep(.24,.57,ortho.a));
	meadow.rough -= wheel*.105;
	return meadow;
}

Layer wildland(vec2 p, vec4 aerial, float breakup, float close, float shade) {
	float wash = aerial.a + (aerial.r - .5)*.54 + (breakup-.5)*.36;
	float layer = 12.0;
	float span = 21.0;
	if (rs_region == 2) { layer = 13.0; }
	if (rs_region == 3) { layer = 18.0; span = 15.0; }
	if (rs_region == 4) { layer = 17.0; span = 61.0; }
	Layer wide = stratum(layer, p / span, aerial.a);
	float broad = clamp(dot(wide.color, vec3(2.0, 3.2, 0.7)), 0.12, 1.65);
	float scatter = smoothstep(0.37, 0.76, wash + (wide.grain - 0.5) * 0.42);
	float base_scan = 2.0;
	vec3 grade = vec3(0.51, 0.61, 0.43);
	if (rs_region == 1) {
		// Exposed, dry bracken; moist moss flats; real canopy footprints.
		scatter = smoothstep(.28,.75,.84-wash + .58*shade + .35*(wide.grain-.5));
		vec3 moss = mix(vec3(.126,.109,.034),vec3(.021,.064,.025),smoothstep(.18,.68,wash));
		wide.color = mix(moss,vec3(.084,.053,.028),scatter);
		wide.color *= (.38 + broad*.74) * (.44 + aerial.g*1.08);
	} else if (rs_region == 2) {
		base_scan = 10.0;
		grade = vec3(0.53, 0.51, 0.59);
		scatter = smoothstep(.26,.78,1.-wash + .14 - .53*shade);
		wide.color = mix(vec3(.042,.092,.033),vec3(.171,.143,.119),scatter) * (.43 + .74*broad);
	} else if (rs_region == 3) {
		base_scan = 3.0;
		grade = vec3(0.92, 0.79, 0.70);
		// Ochre fines settle in the washes; exposed fans bleach towards ivory.
		wide.color *= mix(vec3(1.39,1.22,1.01),vec3(.89,.64,.41),scatter);
		grade *= mix(vec3(1.07,1.04,1.),vec3(.78,.66,.56),scatter);
	} else {
		base_scan = 20.0;
		grade = vec3(0.43, 0.48, 0.51);
		wide.color = mix(vec3(.17,.139,.121),vec3(.058,.071,.044),scatter) * (.42 + broad);
		grade *= mix(vec3(1.),vec3(.46,.63,.42),scatter);
	}
	if (close > 0.0) {
		Layer floor_layer = stratum(base_scan, p / 2.17, breakup);
		floor_layer.color *= grade;
		if (rs_region == 1 || rs_region == 2) {
			Layer leaves = scan(19.0, p / 1.92);
			leaves.color *= mix(vec3(.35,.45,.24),vec3(.12,.32,.21),smoothstep(.26,.69,wash));
			float coverage = smoothstep(.08,.83,scatter + (floor_layer.grain-leaves.grain)*.82);
			floor_layer = blend(leaves, floor_layer, coverage);
		} else {
			Layer shingle = scan(6.0, p / 2.3);
			shingle.color *= rs_region == 3 ? vec3(1.30, 1.08, 0.82) : vec3(0.68, 0.77, 0.84);
			floor_layer = blend(floor_layer, shingle, 0.75 * (1.0 - scatter));
		}
		wide = blend(wide, floor_layer, close);
	}
	wide.color *= rs_region == 3 ? (0.43 + aerial.r * 0.93) : (0.71 + aerial.g * 0.53);
	return wide;
}

Layer service(vec2 p, float breakup, float close, float wear, vec4 crust) {
	Layer track = stratum(14.,p/23.,breakup);
	float loose = .28*breakup + .72*crust.a - .21*wear;
	if (close > 0.) {
		// Fines and angular rammed stone form most of the shoulder. Larger
		// river stones gather in streaks, not an even scatter of white dots.
		Layer fine = scan(8.,p/1.57);
		fine.color *= vec3(.79,1.08,1.39);
		Layer ballast = stratum(13.,p/5.48,breakup);
		ballast.color *= vec3(.87,.94,1.02);
		fine = blend(fine,ballast,smoothstep(.15,.77,loose + .56*(ballast.grain-fine.grain)));
		Layer shale = scan(6.,p/.69);
		shale.color *= vec3(.73,.77,.78);
		float exposed = smoothstep(.45,.84,loose + .53*(shale.grain-fine.grain));
		fine = blend(fine,shale,.78*exposed);
		fine.color *= .31 + dot(track.color,vec3(1.62,1.83,1.24));
		if (wear > .001) {
			Layer silt = scan(11.,p/2.48);
			silt.color *= vec3(1.31,1.81,2.14);
			fine = blend(fine,silt,wear*smoothstep(.14,.79,breakup+.24*silt.grain)*.76);
		}
		track = blend(track,fine,close);
	}
	vec3 stone = vec3(1.,1.04,1.04);
	if (rs_region == 1) stone = vec3(.73,.81,.72);
	if (rs_region == 2 || rs_region == 4) stone = vec3(.77,.99,1.22);
	if (rs_region == 3) stone = vec3(1.31,1.11,.89);
	track.color *= stone * (.83 + .34*loose - .24*wear);
	track.rough = clamp(track.rough + .16*(loose-.5) - .22*wear,.4,.99);
	return track;
}

Layer macadam(vec2 p, vec4 route, float close, float breakup, float aa, vec4 crust, float twin, float wear) {
	Layer tar = stratum(15.,p/27.,breakup);
	if (close > 0.0) {
		Layer chips = stratum(7.0, p / 3.51, breakup);
		chips.color *= vec3(1.01, 1.03, 1.13) * (0.63 + 2.35 * tar.color.g);
		tar = blend(tar, chips, close);
	}
	float hairline = line(abs(twin - 0.091), 0.034, aa + 0.024) * min(1.0, 0.08 / aa);
	float edge_fill = smoothstep(2.70, 3.54, route.x + .41*(tar.grain-.5) + .82*(breakup-.5));
	vec4 seal = texture(survey,p/329.);
	float repairs = smoothstep(.576,.619,seal.a + .24*(breakup-.5) + .081*(crust.r-.5));
	float fissure = crust.b*smoothstep(.13,.63,seal.g+.17*edge_fill)*(1.-.81*repairs);
	float divots = smoothstep(.58,.78,(1.-tar.grain)*.56 + .23*seal.r + .21*crust.a + .29*edge_fill);
	tar.color *= vec3(.54,.518,.459)*(.87 - .24*wear - .13*hairline - .31*repairs + .28*edge_fill + .29*seal.b);
	tar.color = mix(tar.color,vec3(.066,.044,.023)*(.41+seal.g),divots*.76);
	tar.color *= (1.-.77*fissure)*(.86 + .28*crust.r);
	tar.grain -= .38*fissure + .17*divots;
	tar.rough = mix(.83,tar.rough,.71) - wear*.13 - .124*repairs + .12*divots;
	float white = line(abs(route.x - 3.05), 0.062, aa);
	float dash = line(abs(mod(route.z, 9.0) - 4.5), 1.62, aa);
	float center = line(route.x, 0.068, aa) * dash;
	float crossing = smoothstep(4.7, 5.2, route.w) * smoothstep(3.4, 4.5, route.y);
	float flake = smoothstep(.265,.76,tar.grain + .66*(breakup-.5) + .39*(crust.r-.5) - .20*repairs);
	float paint = min(1.,(white+center)*crossing*flake*.69) * min(1., .145/aa);
	vec3 stripe=vec3(.58,.546,.468);
	// [FICTIONAL] Trunk paving weathers into the local substrate. Fine
	// aggregate works over the edges and the paint breaks at wheel ruts.
	if (rs_region==1) {
		float fines=smoothstep(.82,3.58,route.x+.67*(seal.g-.5));
		tar.color=mix(tar.color,vec3(.124,.112,.085)*(.45+.89*crust.a),.56*fines);
		paint*=.31*step(.2,center);
	} else if (rs_region==2) {
		white=line(abs(route.x-2.961),.061,aa);
		paint=min(1.,(white+center)*crossing*flake*.69)*min(1.,.145/aa);
		float edge_strip=line(abs(route.x-2.811),.032,aa);
		float clear=smoothstep(7.24,7.69,route.w)*smoothstep(6.27,6.86,route.y);
		paint=max(paint,edge_strip*crossing*flake*.32*min(1.,.106/aa))*clear;
		stripe=vec3(.72,.68,.61);
	} else if (rs_region==3) {
		float sand=smoothstep(.54,3.9,route.x+1.8*(breakup-.5)+.82*seal.r);
		tar.color=mix(tar.color,vec3(.32,.235,.141)*(.48+.66*crust.a),.63*sand);
		tar.grain=mix(tar.grain,crust.a,.41*sand);
		paint*=.67-.6*sand;
		stripe=mix(stripe,vec3(.82,.51,.16),step(.23,center));
	} else if (rs_region==4) {
		paint*=.22;
		tar.color*=vec3(.83,.96,1.09)*(.89+.39*seal.r);
		tar.rough+=.073;
	}
	tar.color = mix(tar.color,stripe * (.82 + .36*seal.g),paint);
	tar.rough += 0.08 * paint;
	return tar;
}

// One pulse per loose cell. The wave dies inside its cell so there is no
// neighbour search or extra normal texture; only resolves on nearby water.
vec2 rainfall(vec2 p, float aa) {
	vec2 grid = p*2.8;
	vec3 key = fract(floor(grid).xyx*vec3(.1031,.11369,.13787));
	key += dot(key,key.yzx+33.33);
	key = fract((key.xxy+key.yxx)*key.zyx);
	vec2 q = fract(grid)-.5 + .35*(key.xy-.5);
	float radius = length(q);
	float life = fract(key.z + field_time*(1.23+.55*key.y));
	float pulse = radius-.41*life;
	float wake = sin(pulse*79.) * (1.-smoothstep(.01,.105,abs(pulse)));
	return q/max(.03,radius) * wake * .063 * (1.-smoothstep(.08,.54,life)) * (1.-smoothstep(.003,.016,aa));
}

// [FICTIONAL] A breached road exposes a dark broken seal, angular
// aggregate, then the warmer ground below. Keep the fracture network
// fixed in world space through overlapping edits and changes in the grid.
vec4 broken_seal(vec2 p, float aa, float grit, vec4 crust) {
	vec2 q = p*vec2(3.46,4.19)+vec2(.26*grit+.093*crust.a,.254*(crust.a-.51)-.124*grit);
	vec2 cell = floor(q);
	vec2 offset = fract(q);
	float nearest = 20.;
	float next = 20.;
	vec3 piece = vec3(.0);
	for (int y=-1;y<=1;y++) {
		for (int x=-1;x<=1;x++) {
			vec2 coord = vec2(float(x),float(y));
			vec3 k = fract((cell+coord).xyx*vec3(.1183,.1327,.1741));
			k += dot(k,k.yzx+13.73);
			k = fract((k.xxy+k.yxx)*k.zyx);
			vec2 v = (coord-offset)+.17+.66*k.xy;
			float d = dot(v,v);
			if (d<nearest) {
				next = nearest;
				nearest = d;
				piece = k;
			} else next = min(d,next);
		}
	}
	float seam = sqrt(next)-sqrt(nearest);
	float width = clamp(aa*4.,.029,.26);
	float gap = 1.-smoothstep(.012-width,.059+width,seam+.077*grit);
	float broken = 1.-smoothstep(.08,.29+width,seam+.23*grit);
	return vec4(piece.xy-.5,piece.z,clamp(.71*gap+.29*broken,.0,1.));
}

Layer broken_road(Layer soil, Layer aggregate, vec2 p, vec3 work,
				  vec4 crust, float grit, float aa, float close, float pavement) {
	float age = smoothstep(-.59,-.043,work.x+.097*grit);
	float show = age*pavement;
	if (show<=.001) return soil;
	vec4 plate = vec4(.0,.0,.5,.11);
	if (close>.002) {
		vec4 chips = texture(weathering,p*.264+vec2(.37,.23));
		plate = mix(plate,broken_seal(p,aa,chips.a-.5,chips),close);
		plate.w = max(plate.w,chips.b*.9*close);
	}
	float tear = smoothstep(.3,.69,.36*(1.-plate.z)+.31*plate.w+.39*work.z+.27*(1.-aggregate.grain));
	float mineral = smoothstep(.28,.71,aggregate.grain+plate.x*.34+grit*.23);
	float intensity = dot(soil.color,vec3(.28,.58,.14));
	vec3 binder = vec3(.026,.032,.042)*(.39+2.43*intensity);
	vec3 ballast = vec3(.094,.091,.084)*(.42+2.69*intensity);
	vec3 color = mix(binder,ballast,tear*(.39+.53*mineral));
	color *= .60+.52*plate.z+.48*grit+.25*aggregate.grain;
	color *= 1.-.84*plate.w;
	// Bright points are the fresh faces of broken stones. The sides
	// of the larger flakes go dark. Keep the original relief intact.
	float grit_face = smoothstep(.56,.82,aggregate.grain+.28*grit+.14*crust.r);
	color += vec3(.047,.047,.046)*grit_face*(1.-plate.w)*close;
	float ledge = show*(.995-.091*tear);
	soil.color = mix(soil.color,color,ledge);
	soil.rough = mix(soil.rough,.839-.149*grit_face+.118*plate.w,ledge);
	soil.normal = mix(soil.normal,soil.normal*.61+aggregate.normal*.69+plate.xy*(.45+.72*plate.w),ledge);
	return soil;
}

#include "res://code/terrain/work_plots.gdshaderinc"

void fragment() {
	vec2 p = ground.xz;
	float distance_m = distance(ground, observer);
	float close = 1.0 - smoothstep(31.0, quality == 0 ? 57.0 : 126.0, distance_m);
	vec3 rock_dx=dFdx(ground),rock_dz=dFdy(ground);
	vec2 terrain_dx=rock_dx.xz,terrain_dz=rock_dz.xz;
	float footprint=max(length(terrain_dx),length(terrain_dz));
	float aa = max(0.009, 0.51 * footprint);
	ivec4 addresses = rs_bounds(p);
	vec4 route = rs_routes(p, addresses);
	vec3 yard = rs_yard(p, addresses);
	float edge = rs_edge(route);
	vec3 work = rs_damage(p);
	vec4 aerial = texture(survey, rs_map(p));
	vec4 mid = texture(survey,p/167.);
	float breakup = mid.a*.63 + mid.r*.37;
	vec2 domain = p + (aerial.ag-.5)*.61;
	vec2 grain_uv = mat2(vec2(.844,.536),vec2(-.536,.844)) * (domain + (aerial.ga-.5)*1.38);
	vec4 crust = texture(weathering,grain_uv/13.6);
	float grit = crust.r-.5;
	float shade = texture(shelter,p/field_span+.5).r;
	// Keep edge breakup out of fully exposed soil, including through roads.
	float fringe = 2.1*work.y*(1.-work.y);
	float damage = smoothstep(.10,.88,work.y+(breakup-.5+.92*grit)*fringe);
	damage = max(damage, .95*smoothstep(.052,.164,abs(work.x)));
	float bank = (breakup-.50)*2.25 + grit*.69 + (aerial.g-.52)*1.17 + (crust.a-.5)*1.25;
	float shoulder = 1. - smoothstep(.02,1.77,edge+bank);
	// Worn shoulders lead to the loading doors, not through the back
	// wall. Keep the wheel paths only where a vehicle can actually pass.
	float forecourt = 1.-smoothstep(-37.,-34.,yard.z+.83*bank);
	float apron = forecourt;
	vec3 service_lane=vec3(0.);
	float gravel = line(abs(route.y-.95+grit*.14+.27*(mid.a-.5)),.245,.205+aa);
	gravel *= smoothstep(.12,.63,mid.g+.21*grit)*smoothstep(3.35,5.63,route.x);
	if (dot(p,p)<174.*174.) {
		vec4 track=rs_service(p);
		vec2 local=track.xy;
		float freight=track.z;
		float paving=track.w;
		float band=1.-smoothstep(-.46,.33,freight+grit*.27);
		float stripe=line(abs(abs(local.y)-2.62),.074,.025+aa);
		float tyre=line(abs(abs(local.y)-1.151+.041*grit),.273,.096+aa);
		float cut=line(abs(fract((local.x+.0019*local.y)*.282)-.5)*3.546,.016,.009+aa);
		service_lane=vec3(band,stripe,tyre*.347+cut*.361);
		apron = max(apron,1.-smoothstep(-.44,1.39,paving+bank*.74));
		float tire = line(abs(abs(local.y)-1.15+.28*grit),.25,.22+aa);
		gravel = max(gravel,tire*(1.-smoothstep(-.11,1.2,freight)));
		route.w = min(route.w,max(0.,freight));
	} else if (yard.z < -20.) {
		for (int i = addresses.z; i < addresses.w; i++) {
			vec4 plot = texelFetch(rs_network,rs_texel(i),0);
			if (plot.w < 40.) continue;
			vec2 forward = -normalize(plot.xy);
			vec2 q = p-plot.xy;
			vec2 local = vec2(dot(q,forward),dot(q,vec2(-forward.y,forward.x)));
			float walk = max(abs(local.x-4.)-5.72,abs(local.y-17.)-7.6);
			float drive = max(abs(local.x-9.03)-2.92,abs(local.y-3.65)-14.87);
			float gate = 1.-smoothstep(-.52,1.98,min(walk,drive)+.94*bank);
			apron = max(apron,gate);
			gravel = max(gravel,gate*line(abs(abs(local.x-9.03)-.99+grit*.21),.26,.28+aa));
			route.w = min(route.w,max(0.,drive+1.8));
		}
	}
	float hardstanding = max(shoulder,apron);
	float gutter = 1.-smoothstep(0.,1.4,abs(edge-2.4));
	gutter *= rs_region == 2 ? 0. : 1.-yard.y;
	float pavement = 1.-smoothstep(3.29-aa,3.65+aa,route.x + .54*(breakup-.5) + .37*grit + .29*(crust.a-.5));
	pavement *= 1.-.32*apron*smoothstep(2.38,3.37,route.x+bank*.47);
	// Fully sealed pixels never have to evaluate the gravel underneath.
	Layer mat;
	if (pavement < 1. && hardstanding < 1.) {
		float roadside = 1.-smoothstep(.77,9.54,edge+1.4*bank+(aerial.a-.5)*6.1);
		roadside = max(roadside,(1.-smoothstep(-20.,-3.,yard.z))*.47);
		if (rs_region == 0) {
			vec4 crop = textureLod(rs_cover,rs_map(p),0.);
			mat = field(domain,crop,aerial,breakup,close,roadside,shade);
		} else {
			mat = wildland(domain,aerial,breakup,close,shade);
		}
		if (gutter > 0.) {
			float cut = smoothstep(.13,.94,gutter + .74*(breakup-.5) + .59*grit + .37*(crust.a-.5));
			Layer silt = scan(5.,domain/2.45);
			mat = blend(mat,silt,cut * (rs_region == 3 ? .32 : .66));
			mat.color *= 1.-.27*gutter;
		}
		// A grazed or mown lip grades into the damper ditch. Fibres catch
		// loose particles along it, rather than an airbrushed gravel fade.
		float straw = roadside*smoothstep(.43,.78,crust.a+.31*(breakup-.5)+.23*grit);
		mat.color *= mix(vec3(1.),vec3(1.36,1.06,.77),straw*(1.-gutter));
		mat.color *= 1.-.23*shade;
		// Keep the dark thatch under a colony after its tips recede.
		// Exclude paved plots, shoulders, tilled rows and the bare earth
		// of a fresh cut. Ruts and the snow layer sit above this colour.
		if (distance_m < 72.) {
			float opening=textureLod(clearings,p/field_span+.5,0.).r;
			float patch=rs_meadow(p,textureLod(cloudlets,p*.043+.74,0.).r,textureLod(cloudlets,p*.0043,0.).r);
			float sward=smoothstep(.38,.89,opening)*smoothstep(.37,2.26,edge+bank*.33);
			if (rs_region==0) sward*=1.-textureLod(rs_cover,rs_map(p),0.).g*smoothstep(3.4,8.1,edge);
			float contact=clamp(.37+.81*patch+.43*(.52-mat.grain),0.,1.);
			if (rs_region==3) contact=patch*patch*.61;
			if (rs_region==4) contact*=.78;
			mat.color*=1.-sward*contact*(.45-.17*shade)*(1.-smoothstep(22.,72.,distance_m));
		}
	}
	if (pavement < 1. && hardstanding > 0.) {
		Layer base = service(domain,breakup,close,gravel,crust);
		base.color *= (1.-apron*(.45-.39*mid.g)) * (.72 + .51*mid.a);
		// Dust on the outer lip and the darker sheared joint against the seal.
		float joint = line(abs(edge-.07+grit*.14),.089,.14+aa);
		base.color *= 1.-.35*joint*smoothstep(.25,.68,mid.g+.22*crust.a);
		if (rs_region < 2) {
			float ridge = (1.-smoothstep(.07,.67,route.y+.53*bank))*smoothstep(4.,6.,route.x);
			base.color *= mix(vec3(1.),vec3(.46,.77,.36),ridge*(1.-apron));
		}
		if (hardstanding == 1.0) {
			mat = base;
		} else {
			float contrast = (base.grain - mat.grain)*2.53 + (crust.a-.5)*1.61;
			mat = blend(mat, base, smoothstep(0.06, 0.94, hardstanding + contrast * hardstanding * (1.0 - hardstanding)));
		}
	}
	if (rs_region == 2 && pavement < 1. && edge > -3. && edge < 2.6 && forecourt < 1.) {
		// City lanes are sealed; precast paving and a rolled lip flank both
		// road classes. Long slab joints run independently of the traffic.
		Layer slab = stratum(7.0, domain / 3.9, breakup);
		float kerb = line(abs(edge - 0.29), 0.12, aa);
		float walk = smoothstep(0.04, 0.20, edge);
		slab.color *= mix(vec3(0.95, 1.0, 1.06), vec3(1.74, 1.80, 1.87), walk);
		slab.color *= (1. + .36*kerb)*(1.-.51*crust.b)*(.86+.28*crust.a);
		slab.grain -= .34*crust.b;
		mat = blend(mat, slab, (1.0 - forecourt) * (1.0 - smoothstep(1.93, 2.27, edge + grit * 0.12)));
	}
	float wear = 0.;
	if (pavement > 0.) {
		float twin = abs(abs(route.x-1.65)-.91 + (breakup-.5)*.24);
		wear = line(twin,.23,.26+aa)*(.61+.68*breakup);
		Layer top = macadam(domain,route,close,breakup,aa,crust,twin,wear);
		if (pavement == 1.) mat = top;
		else mat = blend(mat,top,pavement);
	}
	// Broken yellow elastic paint on the shoulders of the reinforced
	// transfer lane, with joints and paired dark wheel tracks.
	if (service_lane.x>0. && pavement<1.) {
		float mask=service_lane.x*(1.-pavement);
		vec3 colour=mix(mat.color*.43,vec3(.081,.075,.067),.42+.11*mid.g);
		colour*=1.-service_lane.z;
		float paint=service_lane.y*smoothstep(.19,.78,mid.g+grit*.31+.13);
		colour=mix(colour,vec3(.468,.302,.059),paint);
		mat.color=mix(mat.color,colour,mask);
	}
	if(rs_region==2 && edge<2.42 && forecourt<1.) {
		mat=paving_detail(mat,p,route,edge,grit,aa,crust,wear,close,terrain_dx,terrain_dz);
	}
	// Broken needles, dry leaves and soil under the dripline and in drifts
	// along the road. Only resolve this layer where the debris is exposed.
	if (close > 0. && rs_region != 3) {
		float drift = (1.-smoothstep(.09,1.49,abs(edge-.49+bank*.6))) * (1.-pavement);
		// Forest already has a full leaf bed under its canopy.
		float duff = rs_region == 1 ? drift*.93 : max(shade,drift*.62);
		duff *= smoothstep(.36,.74,crust.a+.36*(mid.g-.5)-.22*grit);
		if (duff > .015) {
			Layer litter = scan(2.,domain/1.01);
			litter.color *= vec3(.48,.51,.46);
			mat = blend(mat,litter,close*smoothstep(.07,.88,duff+.24*(litter.grain-mat.grain)));
		}
	}
	if(has_gardens && distance_m<531.){
		mat=work_plot(mat,p,crust,aa,close,terrain_dx,terrain_dz,hardstanding);
	}
	if (winter || rs_region == 4) {
		Layer ice = stratum(16.0, domain / 73.0, aerial.a);
		float trap = ice.grain + .64*(aerial.a-.5) + .32*(breakup-.5) + .23*gutter - .29*shade;
		float drive = line(abs(abs(route.x - 1.65) - 0.91), 0.34, 0.31 + aa);
		float frost = smoothstep(0.29, 0.68, trap - hardstanding * 0.25 - pavement * (0.20 + 0.25 * drive));
		ice.color = mix(vec3(0.25, 0.285, 0.315), vec3(0.78, 0.83, 0.89), ice.grain);
		if (close > 0.0) {
			Layer powder = stratum(4.0, domain / 3.38, breakup);
			powder.color *= vec3(1.07, 1.07, 1.00);
			ice = blend(ice, powder, close);
		}
		mat = blend(mat, ice, frost);
	}
	float cavities=1.;
	if (damage > 0.0) {
		// Exposed compacted subsoil in the bowl, gravel and overturned
		// clods on the shoulder. Use unwarped metric UVs so normal detail
		// is stable on the sides of the cut while the camera moves.
		vec2 soil_point=p;
		if(quality>0 && distance_m<14.) {
			vec3 grade=normalize(soil_grade.xyz);
			soil_point+=rs_grain_offset(p,observer-ground,grade,footprint,damage,quality);
		}
		float closeup=quality==0 ? 0. : 1.-smoothstep(5.,18.,distance_m);
		vec2 soil_uv=soil_point+.13*(crust.ag-.5)*(1.-closeup);
		Layer soil = stratum(5.,soil_uv/2.82,breakup);
		Layer compacted = scan(11.,soil_uv/3.24);
		Layer aggregate = scan(8.,soil_uv/2.07);
		float basin = 1.-smoothstep(-.68,-.10,work.x+.12*(soil.grain-.5));
		float broken = smoothstep(-.035,.21,work.x+.15*grit+.11*(aggregate.grain-.5));
		soil = blend(soil,compacted,.68*basin);
		soil = blend(soil,aggregate,clamp(.41*broken+.19*gravel+.32*work.z,0.,1.));
		float open_earth = smoothstep(-.72,.13,work.x);
		soil.color *= mix(vec3( .41,.40,.38),vec3(.85,.82,.76),open_earth);
		soil.color *= .97+.24*work.z;
		soil.normal *= 1.19+.19*work.z;
		soil.rough = max(.66,soil.rough);
		if (quality>0 && distance_m<52.) {
			vec4 crumbs = textureGrad(spoil_slope,soil_point/2.84,terrain_dx/2.84,terrain_dz/2.84);
			if(distance_m<26.) {
				float muted=rs_bank_light(soil_point);
				float settle=(1.-smoothstep(10.,26.,distance_m))*smoothstep(.03,.82,damage);
				cavities=mix(1.,muted*(.59+.41*crumbs.b),settle);
				soil.color*=mix(1.,cavities,.54);
			}
			float fade = 1.-smoothstep(23.,52.,distance_m);
			soil.normal += (crumbs.rg-.5)*1.57*fade;
			vec4 fine_soil = textureGrad(spoil_slope,soil_point.yx*1.35,terrain_dx.yx*1.35,terrain_dz.yx*1.35);
			soil.normal += (fine_soil.gr-.5)*.67*(1.-smoothstep(5.,19.,distance_m));
			soil.color *= mix(1.,( .46+.54*crumbs.b)*(.79+.4*crumbs.a),fade);
			soil.rough += fade*(.09-.16*crumbs.a);
			if(closeup>.001) {
				vec3 point=vec3(soil_point.x,ground.y,soil_point.y);
				soil=exposed_bank(soil,point,normalize(soil_grade.xyz),rock_dx,rock_dz,work,
					.44*breakup+.56*crust.r,closeup,crumbs,cavities);
			}
			damage = clamp(damage+(crumbs.a-.53)*damage*(1.-damage)*2.5,0.,1.);
		}
		float hard = pavement;
		if (rs_region==2) hard=max(hard,1.-smoothstep(1.77,2.42,edge+.16*grit));
		if (hard>.01) {
			float local_detail = quality>0 ? 1.-smoothstep(32.,64.,distance_m) : .0;
			soil=broken_road(soil,aggregate,soil_point,work,crust,grit,aa,local_detail,hard);
		}
		mat = blend(mat,soil,damage);
	}
	// Puddles preferentially collect in cuts, compressed tracks and ditches.
	// Compute the broad grade without the coarse triangle edges of a
	// shallow wheel print. Restore its finer slope in texture space.
	vec3 raw_ground=ground-vec3(0.,pressed_y,0.);
	vec3 face = normalize(cross(dFdx(raw_ground), dFdy(raw_ground)));
	if (face.y < 0.0) { face = -face; }
	face = normalize(mix(face,soil_grade.xyz,.72*soil_grade.w));
	float soak = clamp(wetness, 0.0, 1.0);
	vec2 grain_dx=dFdx(p)/1.74;
	vec2 grain_dz=dFdy(p)/1.74;
	float wheel=0.;
	float rim=0.;
	if(rut_active && distance_m<94.) {
		vec3 page=rut_address(p);
		if(page.z>=0.) {
			vec4 memory=textureLod(rut_pages,page,0.);
			float nearby=1.-smoothstep(48.,94.,distance_m);
			wheel=memory.r*nearby;
			rim=memory.g*nearby;
			float cover=clamp(nearby*memory.a+rim,0.,1.);
			if(cover>.005) {
				vec4 speck=textureGrad(rut_grain,p/1.74,grain_dx,grain_dz);
				float scuff=clamp(1.36*cover*(.69+.63*speck.b),0.,1.);
				float snow=(winter || rs_region==4)?1.:0.;
				vec3 clay=mix(vec3(.056,.029,.015),vec3(.114,.071,.039),float(rs_region==3));
				vec3 powder=mix(mat.color*vec3(.56,.65,.78),vec3(.79,.84,.88),rim);
				vec3 stain=mix(clay*(.53+.89*speck.b),powder,snow);
				float print=mix(.71,.54,snow)*(1.-pavement*(1.-damage)*.89);
				mat.color=mix(mat.color,stain,scuff*print);
				mat.color*=1.+.19*rim-.37*memory.b*nearby;
				mat.rough=mix(mat.rough,speck.a-.14*wheel,scuff);
				mat.normal=mix(mat.normal,(speck.rg-.5)*1.84,scuff*.78);
				mat.normal+=rut_slope(page)*nearby*(1.-smoothstep(28.,78.,distance_m));
			}
		}
	}
	float pool = 0.;
	float film = 0.;
	vec3 slope = vec3(mat.normal.x,0.,mat.normal.y);
	slope -= face*dot(slope,face);
	vec3 n = normalize(face + slope*mix(.86,.42,pavement*(1.-damage)));
	if (soak > .42) {
		float channel = gutter*(1.-smoothstep(.08,.73,abs(edge-2.4)+.14*grit));
		float lip = rs_region == 2 ? 1.-smoothstep(.06,.38,abs(edge+.08)) : 0.;
		float bed = .61*(crust.g-.5) + .29*(mid.a-.5) - .19*(aerial.a-.5) + .103*(mat.grain-.51);
		float water = -.336 + .134*hardstanding + .103*gravel + .074*wear + .045*pavement;
		water += .337*channel + .113*lip - .26*min(work.x,0.) + .274*wheel - .132*rim;
		float depth = water-bed;
		// A broad dark drying margin, then the narrow meniscus. Do not
		// turn the sides of the ditch or a fresh cut into a tilted mirror.
		float rain = smoothstep(.42,.92,soak);
		film = rain*smoothstep(-.22,.009,depth);
		pool = rain*smoothstep(-.024,.033,depth)*smoothstep(.986,.998,face.y);
		vec2 waves = vec2(0.);
		if (quality > 0 && pool > .01 && distance_m < 24. && aa < .016) {
			waves = rainfall(p,aa) * (1.-smoothstep(12.,24.,distance_m));
		}
		n = mix(n,vec3(waves.x,1.,waves.y),pool*.98);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n,0.)).xyz);
	float variation = .68 + .23*aerial.a + .21*breakup + .34*(mid.g-.5) + .20*(crust.a-.5);
	float grass = smoothstep(.34,2.2,edge+bank)*smoothstep(23.,56.,distance_m);
	if (!winter && rs_region < 3) variation *= 1.-grass*(.31-.16*mid.g);
	// Transition to the same crown and field coverage which extends up the
	// hills. This belt starts outside the playable area, even at ten players.
	float extent = max(abs(p.x),abs(p.y));
	if (extent > forest_edge-14. && rs_region != 3) {
		vec4 wood = texture(mosaic,p/3200.+.5);
		float crown = wood.r * (rs_region==4 ? .47 : 1.);
		if (rs_region==1) crown = max(.57,crown);
		vec3 pasture = mix(vec3(.139,.114,.052),vec3(.035,.069,.019),wood.g);
		pasture = mix(pasture,vec3(.12,.076,.038),wood.b);
		vec3 valley = mix(pasture,vec3(.022,.042,.014),crown);
		if (winter || rs_region==4) valley = mix(vec3(.51,.54,.58),vec3(.098,.114,.107),crown);
		float belt = smoothstep(forest_edge-14.,forest_edge+97.,extent);
		mat.color = mix(mat.color,valley*(.47+1.09*wood.a),belt*(1.-.84*pavement));
		variation = mix(variation,1.,belt*.76);
	}
	ALBEDO = mat.color * variation * (1.-soak*(winter ? .12 : .28)-film*.24-pool*.15);
	ROUGHNESS = mix(clamp(mat.rough+.07*(1.-close)-soak*(.15+pavement*.09)-film*.17,.23,.99),.127,pool);
	AO=mix(cavities,1.,max(pool,wheel*.83));
	SPECULAR = mix(.28+.14*soak,.37,pool);
}
