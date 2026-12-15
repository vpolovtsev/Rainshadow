shader_type spatial;
// [FICTIONAL] Presentation rig, movement and surface response use game values.
render_mode cull_disabled, depth_prepass_alpha, specular_disabled, blend_mix;

instance uniform bool triplet = false;
instance uniform float sweep_sign = 1.0;
instance uniform float fade_end = 190.0;
instance uniform float shutter_arc = 0.34;

varying vec3 spoke_view;
varying vec2 plane;
varying float range_fade;

void vertex() {
	// Keep +X registered to the real shadow mesh, independent of the UV
	// orientation of the plane. Retain thickness for a grazing view.
	plane = 2.0 * VERTEX.xz;
	vec3 eye = -MODELVIEW_MATRIX[3].xyz;
	vec3 local_eye = normalize(eye * mat3(MODELVIEW_MATRIX));
	float grazing = 1.0 - smoothstep(0.0, 0.16, abs(local_eye.y));
	float side = local_eye.y < 0.0 ? -1.0 : 1.0;
	VERTEX.y -= dot(VERTEX.xz, local_eye.xz) * (side * 0.034 * grazing);
	spoke_view = mat3(MODELVIEW_MATRIX) * VERTEX;
	range_fade = 1.0 - smoothstep(0.72 * fade_end, fade_end, length(eye));
}

float coverage(float point, float width, float half_travel) {
	float overlap = min(2.0 * min(width, half_travel), width + half_travel - point);
	return max(overlap, 0.0) / (2.0 * half_travel);
}

void fragment() {
	// Fold onto the nearest curved blade; no independent render-time rotation.
	vec2 q = plane;
	float r = length(q);
	vec2 arm = q.x < 0.0 ? -q : q;
	if (triplet) {
		arm = q;
		if (-0.5 * q.x + 0.8660254 * abs(q.y) > q.x) {
			float s = q.y < 0.0 ? -0.8660254 : 0.8660254;
			arm = vec2(-0.5 * q.x + s * q.y, -s * q.x - 0.5 * q.y);
		}
	}
	// The silhouette and its shadow curve the same way. Only the direction
	// of travel changes on the two opposed pairs of the suspended models.
	float offset = -0.034 * smoothstep(0.0, 0.29, r) + 0.094 * smoothstep(0.36, 1.065, r);
	float crosswise = (arm.y + offset) * sweep_sign;
	float pixel = clamp(fwidth(crosswise) * 0.51, 0.003, 0.067);
	float edge_pixel = clamp(fwidth(r), 0.004, 0.078);
	float shallow = 1.0 - smoothstep(0.08, 0.58, abs(dot(NORMAL, VIEW)));
	float width = (0.079 + 0.018 * shallow) * (1.0 - 0.526 * smoothstep(0.4, 1.0, r));
	float arc = r * shutter_arc;
	float edge = abs(crosswise - 0.07 * arc);
	// A wide exposure plus a short central interval. Each decreases in
	// density as the angular path grows; the hub alone remains opaque.
	float wide = coverage(edge, width, max(pixel, 0.50 * arc));
	float core = coverage(edge, width, max(pixel, 0.129 * arc));
	float density = mix(wide, core, 0.29);
	float tips = smoothstep(0.82 - edge_pixel, 0.875, r) * (1.0 - smoothstep(0.924, 0.953 + edge_pixel, r));
	float bevel = 1.0 - smoothstep(0.0, width * 0.78 + 0.21 * arc + pixel, abs(crosswise + width * 0.61));
	vec3 radial = spoke_view / max(length(spoke_view), 0.00001);
	float flash = smoothstep(0.52, 0.96, abs(dot(radial, vec3(0.74, 0.33, -0.58))));
	float sheen = bevel * (0.054 + 0.22 * flash) * smoothstep(0.16, 0.69, r);
	float tip_light = tips * (0.32 + 0.49 * flash);
	ALBEDO = vec3(0.007, 0.010, 0.014) + vec3(0.66, 0.76, 0.83) * sheen + vec3(0.71, 0.65, 0.53) * tip_light;
	ROUGHNESS = 0.64;
	float mask = smoothstep(0.046, 0.117, r) * (1.0 - smoothstep(0.969 - edge_pixel, 1.0, r));
	ALPHA = range_fade * mask * density;
}
