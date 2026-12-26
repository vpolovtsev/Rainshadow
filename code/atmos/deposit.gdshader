shader_type spatial;
// [FICTIONAL] Audio and visual effects use authored game timing and response curves.
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, fog_disabled;

global uniform float field_time;
global uniform float wetness;
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
varying vec4 film;
varying flat vec3 centre;
varying flat vec3 across;
varying flat vec3 up;
varying flat vec3 along;

void vertex() {
    // Forward+ folds MultiMesh transforms into MODEL_MATRIX in the vertex
    // stage only. Carry the projector's own inverse axes through to fragments.
    centre = MODEL_MATRIX[3].xyz;
    vec3 x = MODEL_MATRIX[0].xyz;
    vec3 y = MODEL_MATRIX[1].xyz;
    vec3 z = MODEL_MATRIX[2].xyz;
    across = x / dot(x, x);
    up = y / dot(y, y);
    along = z / dot(z, z);
    float elapsed = max(0.0, field_time - INSTANCE_CUSTOM.x);
    float age = elapsed * INSTANCE_CUSTOM.y;
    float tile = INSTANCE_CUSTOM.z;
    float reach = tile == 3.0 ? 335.0 : (tile == 2.0 ? 54.0 : 164.0);
    float fade = (1.0 - smoothstep(0.53, 1.0, age));
    fade *= 1.0 - smoothstep(reach * 0.68, reach, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz));
    // A momentary hot fleck on the fresh cut. Wet ground quenches it
    // quickly. Sustained fires have their own separate moving source.
    float heat = tile == 3.0 ? 1.94 * (1.0 - 0.833 * wetness) * exp(-elapsed * (5.82 + 12.17 * wetness)) : 0.0;
    film = vec4(mod(tile, 2.0), floor(tile * 0.5), INSTANCE_CUSTOM.w * fade, heat);
    if (abs(film.z) < 0.005) { VERTEX = vec3(0.0); }
}

void fragment() {
    float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
    vec4 eye = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
    vec3 point = (INV_VIEW_MATRIX * vec4(eye.xyz / eye.w, 1.0)).xyz - centre;
    vec3 local = vec3(dot(point, across), dot(point, up), dot(point, along));
    if (max(max(abs(local.x), abs(local.y)), abs(local.z)) >= 0.5) { discard; }
    vec2 xy = vec2(local.x * sign(film.z), local.z) * 0.99 + 0.5;
    vec3 tex = texture(sheet, 0.5 * (film.xy + xy)).rgb;
    float cover = abs(film.z) * (1.0 - smoothstep(0.27, 0.5, abs(local.y)));
    ALBEDO = vec3(0.012, 0.010, 0.008) * (0.58 + tex.g * 0.69);
    ALBEDO += vec3(2.2, 0.48, 0.05) * film.w * tex.b;
    ALPHA = cover * tex.r;
}
