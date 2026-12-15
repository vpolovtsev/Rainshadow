shader_type spatial;
// [FICTIONAL] Presentation rig, movement and surface response use game values.
render_mode cull_disabled, depth_prepass_alpha, specular_disabled;

// Painted width, integrated exposure in radians, tail flag. Both silhouettes
// move with their real parent transform, including on a paused camera orbit.
instance uniform vec3 exposure = vec3(0.074, 0.17, 0.0);
varying vec3 axis_view;
varying vec3 stroke;

void vertex() {
    float radius = UV.x;
    float edge = UV2.x;
    float blade = UV2.y * TAU;
    float direction = 1.0 - 2.0 * exposure.z;
    float tip = smoothstep(0.86, 1.0, radius);
    float paint = mix(0.56, 1.0, smoothstep(0.063, 0.15, radius));
    float width = 0.5 * exposure.x * paint * (1.0 - 0.13 * radius - 0.31 * tip);
    float travel = radius * exposure.y;
    float half_arc = 0.5 * travel + width;
    // Sweep each ring through the exposure, not out along a tangent. The
    // outer edge remains circular even at the two-lobed fan's long shutter.
    float angle = blade + direction * (0.026 * tip + 0.085 * exposure.y);
    float arc = angle + UV.y * (1.0 - edge) * half_arc / radius;
    vec2 axis = vec2(cos(arc), sin(arc));
    VERTEX.xz = axis * radius;
    VERTEX.y += UV.y * edge * (exposure.x * (0.138 - 0.044 * tip) - 0.01);
    stroke = vec3(UV.y * half_arc, width, travel);
    axis_view = normalize(mat3(MODELVIEW_MATRIX) * vec3(axis.x, 0.0, axis.y));
}

// Fraction of a shutter interval covered by a blade. Conserves the painted
// area as motion increases, unlike attaching a translucent tail to an opaque core.
float coverage(float point, float width, float half_travel) {
    float overlap = min(2.0 * min(width, half_travel), width + half_travel - point);
    return max(overlap, 0.0) / (2.0 * half_travel);
}

void fragment() {
    float radius = UV.x;
    float across = abs(stroke.x);
    float width = stroke.y;
    float px = clamp(fwidth(stroke.x) * 0.51, 0.002, 0.028);
    float wide = coverage(across, width, max(0.5 * stroke.z, px));
    float core = coverage(across, width, max(0.183 * stroke.z, px));
    float cover = mix(wide, core, 0.31);
    float light = dot(axis_view, VIEW);
    // A thin dark return survives a grazing view but never slices across the
    // top of the blurred wing. Fade it when viewed end-on along the stroke.
    float edge = 1.0 - smoothstep(0.29, 1.0, abs(UV.y));
    edge *= 1.0 - smoothstep(0.54, 0.99, abs(light));
    edge *= smoothstep(0.68, 0.985, abs(dot(NORMAL, VIEW)));
    cover = mix(cover, 0.68 * edge, UV2.x);
    float cap = smoothstep(0.927, 0.944, radius) - smoothstep(0.967, 0.981, radius);
    float collar = smoothstep(0.078, 0.1, radius) - smoothstep(0.121, 0.14, radius);
    float glint = 1.0 - smoothstep(0.0, 0.23, abs(light - 0.37));
    float lip = smoothstep(0.0, 0.95, -stroke.x * (1.0 - 2.0 * exposure.z) / (width + 0.19 * stroke.z));
    vec3 enamel = mix(vec3(0.009, 0.011, 0.01), vec3(0.034, 0.034, 0.029), radius);
    enamel = mix(enamel, vec3(0.60, 0.447, 0.2), cap);
    enamel += vec3(0.19, 0.186, 0.162) * (collar + glint * (lip + 0.26 * UV2.x));
    ALBEDO = enamel;
    ROUGHNESS = 0.69;
    ALPHA = cover * (1.0 - smoothstep(0.986, 1.0, radius));
}
