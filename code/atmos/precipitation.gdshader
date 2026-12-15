shader_type spatial;
// [FICTIONAL] Audio and visual effects use authored game timing and response curves.
render_mode skip_vertex_transform, depth_draw_never, cull_disabled, diffuse_lambert_wrap, specular_disabled;

global uniform float field_time;
uniform bool snow;
uniform float density_gain;
varying float opacity;

vec3 random3(float key) {
    vec3 p = fract(vec3(key) * vec3(0.1031, 0.11369, 0.13787));
    p += dot(p, p.yxz + 19.19);
    return fract((p.xxy + p.yxx) * p.zyx);
}

void vertex() {
    float id = float(INSTANCE_ID) + 1.0;
    vec3 seed = random3(id);
    vec3 scatter = random3(id + 29.13);
    float t = field_time;
    float flutter = scatter.z * 6.283185 + t * (1.0 + 0.9 * scatter.x);
    vec3 fall = snow ? vec3(0.79, -1.1, -0.21) : vec3(1.4, -10.2, -0.54);
    fall *= 0.73 + scatter.x * 0.54;
    vec3 w = seed * 48.0 + t * fall;
    w.x += 0.58 * sin(t * 0.67 + seed.z * 3.0);
    if (snow) {
        w += vec3(0.33 * sin(flutter), 0.13 * sin(flutter * 0.7), 0.19 * cos(flutter));
    }
    // Translate a periodic field by whole cells only. Panning through drops does
    // not pull them along with the lens, including while the clock is stopped.
    vec3 p = mod(w - CAMERA_POSITION_WORLD + 24.0, 48.0) - 24.0;
    vec3 eye = mat3(VIEW_MATRIX) * p;
    float d = length(p);
    vec3 motion = mat3(VIEW_MATRIX) * fall;
    vec2 axis = motion.xy + eye.xy * (motion.z / max(0.6, -eye.z));
    float projected_speed = length(axis);
    vec2 along = axis / max(projected_speed, 0.001);
    float grain = 0.56 + scatter.y * 0.77;
    float diameter = snow ? 0.024 * grain : max(0.008, d * 0.0008);
    float extent = snow ? diameter : max(diameter, 0.017 * projected_speed) * grain;
    eye.xy += VERTEX.y * along * extent + VERTEX.x * vec2(along.y, -along.x) * diameter;
    opacity = smoothstep(0.85, 3.9, d) * (1.0 - smoothstep(16.0, 23.5, d));
    opacity *= density_gain * (snow ? (0.36 + 0.14 * sin(flutter)) : 0.16 * grain);
    opacity *= 1.0 - 0.76 * smoothstep(42.0, 245.0, CAMERA_POSITION_WORLD.y);
    NORMAL = normalize(vec3(0.0, 0.0, 1.0) + mat3(VIEW_MATRIX) * vec3(0.0, 1.2, 0.0));
    VERTEX = opacity > 0.001 ? eye : vec3(0.0, 0.0, 1.0);
}

void fragment() {
    vec2 d = abs(UV * 2.0 - 1.0);
    float edge = snow ? dot(d, d) : d.x * d.x + d.y * d.y * d.y * d.y;
    ALBEDO = snow ? vec3(0.89, 0.92, 0.96) : vec3(0.61, 0.68, 0.77);
    ALPHA = opacity * (1.0 - smoothstep(0.05, 0.99, edge));
}
