shader_type spatial;
// [FICTIONAL] Game environment and presentation model. Values are artistic approximations.
render_mode cull_disabled, diffuse_burley;
#include "res://code/terrain/basin.gdshaderinc"
global uniform float wetness;
varying vec3 world;
varying vec2 gradient;

void vertex() {
	// Regular angle and logarithmic depth keep extra vertices at the valley
	// floor where even a small step in height would be apparent in flight.
	float w = 887. + 4860. * UV.y * (.37 + .63*UV.y);
	VERTEX = vec3((UV.x*2.-1.)*w,0.,-w);
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 	vec2 p = world.xz;
 	world.y = profile_y(p) - 19.*(1.-smoothstep(887.,996.,w));
 	VERTEX.y = world.y;
 	// Differentiate the draped transition, including benches and the
 	// raised shoulder. Beyond it we have the survey's prefiltered slopes.
 	if (w < 1386.) {
 		vec2 dx = vec2(5.86,0.);
 		gradient = vec2(profile_y(p-dx)-profile_y(p+dx),profile_y(p-dx.yx)-profile_y(p+dx.yx))/11.72;
 		float t = clamp((w-887.)/109.,0.,1.);
 		gradient -= normalize(MODEL_MATRIX[2].xz)*(-114./109.)*t*(1.-t);
 	} else {
 		vec4 contour = bedrock(p);
 		vec2 slope = (contour.ba-.5)*(height_gain/.30);
 		gradient = (north*slope.x + vec2(-north.y,north.x)*slope.y)*step(189.*48.,dot(contour.rg,vec2(65280.,255.)));
 	}
}

void fragment() {
	vec2 p = world.xz;
	float w = max(abs(p.x),abs(p.y));
 	vec2 d = gradient;
	vec4 wood = texture(mosaic,p/3200.+.5);
	vec4 fine = texture(mosaic,p/1290.+.18);
	float tree = mix(wood.r, .41 + .46*fine.r, smoothstep(1260.,1580.,w));
	float fiber = (wood.a-.5) + .86*(fine.a-.5);
	float stone = smoothstep(.2,.89,length(d)+fiber*.47);
	vec3 n = normalize(vec3(d.x,1.,d.y));
	NORMAL = (VIEW_MATRIX * vec4(n,0.)).xyz;
	vec3 land = mix(vec3(.139,.114,.052),vec3(.035,.069,.019),wood.g);
	land = mix(land,vec3(.12,.076,.038),wood.b);
	vec3 leaves = mix(vec3(.022,.048,.019),vec3(.046,.067,.026),fine.g);
	if (rs_region == 1) tree = max(tree,.58);
	if (rs_region == 3) {
		land = vec3(.285,.182,.104);
		leaves = vec3(.132,.086,.059);
	} else if (rs_region == 4) {
		land = vec3(.116,.122,.105);
		leaves = vec3(.054,.062,.053);
	}
	vec3 albedo = mix(land,leaves,tree);
	albedo = mix(albedo,vec3(.133,.112,.094),stone*.81);
	float ice = smoothstep(46.,203.,world.y + 63.*fiber - 114.*stone);
	if (rs_region != 4 && !snowing) ice = smoothstep(807.,1015.,world.y - 143.*stone);
	if (snowing || rs_region == 4) ice = max(ice,(.96-.72*tree)*(.84+.37*fiber));
	albedo = mix(albedo,vec3(.69,.71,.73),ice);
	ALBEDO = albedo * clamp(1. + fiber*.98 + .24*(fine.g-.5),.52,1.68) * (1.-.17*wetness);
	ROUGHNESS = .94;
	SPECULAR = .16;
}
