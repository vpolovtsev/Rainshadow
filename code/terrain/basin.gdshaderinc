// [FICTIONAL] Procedural world, surface response and animation use authored game values.
// XZ in metres, north in the source survey. 16-bit height is byte-packed in
// RG for linear filtering; BA is the gradient before regional scaling.
#include "res://code/terrain/relief.gdshaderinc"
uniform sampler2D valley : filter_linear, repeat_disable;
uniform sampler2D mosaic : filter_linear_mipmap, repeat_enable;
uniform vec2 north;
uniform float height_gain;
uniform float forest_edge;
uniform bool snowing;

vec4 bedrock(vec2 p) {
	vec2 m = vec2(dot(p,north),dot(p,vec2(-north.y,north.x)));
	return textureLod(valley, .5 + m/12000., 0.);
}

float profile_y(vec2 p) {
	float w = max(abs(p.x),abs(p.y));
	float valley_floor = textureLod(rs_elevation,rs_map(p),0.).r * rs_grade;
	float level = dot(bedrock(p).rg,vec2(65280.,255.)) / 48. - 197.;
	// Intersect the original terrain in a narrow, non-playable overlap. The
	// canopy and the hills use the very same height at either side of it.
	float basin = mix(valley_floor, max(-8.,level)*height_gain+14.,smoothstep(982.,1380.,w));
	return basin + smoothstep(950.,1040.,w)*4.;
}
