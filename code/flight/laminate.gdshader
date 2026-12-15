shader_type spatial;
// [FICTIONAL] Presentation rig, movement and surface response use game values.
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;

uniform sampler2D film : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D response : filter_linear_mipmap, repeat_disable;
uniform float dichroic = 0.0;
global uniform float wetness;
#include "res://code/aftermath.gdshaderinc"

void vertex() {
    rest_point = VERTEX;
    rest_axis = NORMAL;
    VERTEX = buckle(VERTEX);
}

void fragment() {
    // A dark second sheet backs the cabin, but only where the opaque seats
    // and coaming have not already occluded it. The outside reflects the sky.
    float incidence = abs(dot(NORMAL, VIEW));
    float rim = 1.0 - incidence;
    float flare = rim * rim * rim;
    vec3 tint = texture(film, UV).rgb;
    vec3 orm = texture(response, UV).rgb;
    float drop = smoothstep(0.043, 0.43, 1.0 - orm.r) * wetness;
    float path = 9.74 * incidence + 1.27 * UV.x - 0.54 * UV.y;
    vec3 oxide = 1.0 + dichroic * cos(vec3(path) + vec3(0.0, 2.8, 4.2));
    // Keep the laminated inlay visible without whitening a whole flat window
    // at the angle of the sun. Reflections rise rapidly at the crown instead.
    ALBEDO = tint * oxide * (FRONT_FACING ? 0.48 + 0.45 * flare : 0.13);
    METALLIC = 0.068 + 0.097 * dichroic;
    SPECULAR = FRONT_FACING ? 0.51 + 0.23 * rim : 0.11;
    ROUGHNESS = clamp(orm.g + 0.045 - 0.041 * wetness + 0.16 * drop, 0.082, 0.39);
    ALPHA = FRONT_FACING ? 0.397 + 0.12 * rim + 0.417 * flare + 0.058 * drop : 0.776;
    float clear_film = 0.;
    weather_damage(rest_point,orm.g,true,ALBEDO,ROUGHNESS,METALLIC,clear_film);
    ALPHA *= 1.-.88*smoothstep(.71,.999,loss);
}
