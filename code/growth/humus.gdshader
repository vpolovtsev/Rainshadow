shader_type spatial;
// [FICTIONAL] Procedural world, surface response and animation use authored game values.
render_mode cull_disabled, depth_draw_never, unshaded, blend_mix;

#include "res://code/terrain/relief.gdshaderinc"

// Low-frequency sky shelter and the deeper contact at the stem. This is not
// directional sunlight: the solar shadow can move or fade out independently.
uniform sampler2D cloudlets : repeat_enable, filter_linear;
varying vec2 site;
varying flat vec4 crown;

void vertex() {
	crown = INSTANCE_CUSTOM;
	site = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
	vec3 base = MODEL_MATRIX[3].xyz;
	float span = distance(base,CAMERA_POSITION_WORLD);
	// The terrain itself switches to coarser interpolants at distance.
	float clearance = .023 + min(.19,span*.00093);
	VERTEX.y = relief(site) - base.y + clearance;
}

void fragment() {
	vec2 planar = 2.*UV-1.;
	float mottling = texture(cloudlets,site*.014).r;
	float litter = texture(cloudlets,site*.085).r;
	float root = length(planar);
	vec2 offset = .105*vec2(cos(crown.r),sin(crown.r));
	float radius = length(planar+offset);
	float falloff = clamp(.55 + .25*crown.g + .29*(mottling-.5) + .19*(litter-.5),.41,.89);
	float shade = 1.-smoothstep(.10,falloff,radius);
	float contact = 1.-smoothstep(.035,.27,root);
	ALBEDO = vec3(.009,.012,.006) * (.67 + .61*litter);
	ALPHA = crown.a * (.46*contact + shade*(.31 + .27*mottling));
}
