shader_type spatial;
// [FICTIONAL] Procedural world, surface response and animation use authored game values.
render_mode cull_disabled, diffuse_lambert, specular_disabled, alpha_to_coverage;
#include "res://code/terrain/basin.gdshaderinc"
uniform sampler2D groves : source_color, filter_linear_mipmap;
uniform float meters;
varying vec3 tint;

void vertex() {
	vec2 p = MODEL_MATRIX[3].xz;
	float extent = max(abs(p.x),abs(p.y));
	float taper = smoothstep(forest_edge-14.,forest_edge+41.,extent);
	float keep = rs_region == 1 ? 1. : (rs_region == 4 ? .37 : .84);
	if (taper < .09 || INSTANCE_CUSTOM.a > keep) {
		VERTEX = vec3(0.);
	} else {
		VERTEX *= taper/meters;
		float root = profile_y(p) - .24 - smoothstep(990.,1420.,extent)*1.4;
		// Transform rows are prepacked in metres of desired tree height.
		VERTEX.y += root / MODEL_MATRIX[1].y;
	}
	float front = clamp(UV2.y,0.,1.);
	float shade = (.36 + .73*front) * (.96 - .34*INSTANCE_CUSTOM.g + .32*INSTANCE_CUSTOM.b);
	float skirt = 1.-smoothstep(.09,.51,front);
	VERTEX.xz *= 1.-skirt*INSTANCE_CUSTOM.g*(meters > 7. ? .48 : .13);
	tint = mix(vec3(.41,.59,.61),vec3(1.01,.88,.56),INSTANCE_CUSTOM.r)*shade;
}

void fragment() {
	vec4 sample_tree = texture(groves,UV);
	vec3 paint = sample_tree.rgb*tint;
	if (snowing || rs_region == 4) {
		float cap = smoothstep(.28,.93,UV2.y+.24*sample_tree.g);
		paint += vec3(.21,.236,.25)*cap;
	}
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = paint;
	ROUGHNESS = .97;
	ALPHA = sample_tree.a;
	ALPHA_SCISSOR_THRESHOLD = .32;
	ALPHA_ANTIALIASING_EDGE = .26;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(groves,0));
}
