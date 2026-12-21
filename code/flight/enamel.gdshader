shader_type spatial;
// [FICTIONAL] Presentation rig, movement and surface response use game values.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D film : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D response : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform float wetness;
#include "res://code/flight/kneel.gdshaderinc"
#include "res://code/aftermath.gdshaderinc"

varying vec2 exposure;

void vertex() {
    rest_point = VERTEX;
    rest_axis = NORMAL;
    VERTEX = compact_airframe(buckle(VERTEX));
    // Sun-bleached upper faces and the sheltered belly share a plan-view
    // chart. Keep the separation fixed on the body as it banks.
    exposure = vec2(NORMAL.y, (MODEL_NORMAL_MATRIX * NORMAL).y);
}

void fragment() {
    vec3 orm = texture(response, UV).rgb;
    vec3 paint = texture(film, UV).rgb * COLOR.rgb;
    float rubbed = smoothstep(0.06, 0.48, orm.b);
    float upper = smoothstep(-0.74, 0.61, exposure.x);
    float rain = wetness * clamp(0.57 + 0.41 * exposure.y + 0.56 * (0.58 - orm.g), 0.08, 1.0);
    // Let the grooves darken without filling them in with sky reflection.
    float wet = rain * orm.r;
    vec3 pigment = mix(vec3(0.89, 0.921, 0.94), vec3(1.025, 1.012, 0.991), upper);
    ALBEDO = paint * pigment * (1.0 - rain * (0.21 - 0.084 * rubbed));
    AO = orm.r;
    AO_LIGHT_AFFECT = 0.34;
    METALLIC = orm.b;
    SPECULAR = 0.405 + 0.064 * rubbed;
    ROUGHNESS = mix(clamp(orm.g, 0.24, 0.95), 0.209, wet * 0.77);
    NORMAL_MAP = texture(relief, UV).rgb;
    NORMAL_MAP_DEPTH = 0.96 - 0.19 * wet;
    CLEARCOAT = 0.075 * rubbed + wet * 0.56;
    CLEARCOAT_ROUGHNESS = mix(0.38, 0.19, wet);
    weather_damage(rest_point,orm.g,false,ALBEDO,ROUGHNESS,METALLIC,CLEARCOAT);
}
