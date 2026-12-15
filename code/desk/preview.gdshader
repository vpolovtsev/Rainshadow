shader_type spatial;
// [FICTIONAL] Placement-only surface. Keep edges readable without
// writing the preview into shadows or changing the field's depth.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform bool valid = true;

void fragment() {
	vec3 n = normalize(NORMAL);
	float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.4);
	float face = 0.63 + 0.37 * dot(n, normalize(vec3(-0.5,0.73,0.47)));
	vec3 tint = valid ? vec3(0.25,0.78,0.68) : vec3(1.0,0.27,0.15);
	ALBEDO = tint * (face + 0.37 * rim);
	ALPHA = 0.29 + 0.32 * rim;
}
