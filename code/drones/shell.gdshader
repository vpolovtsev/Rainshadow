shader_type spatial;
// [FICTIONAL] Presentation rig, movement and surface response use game values.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D finish : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D response : filter_linear_mipmap_anisotropic;
global uniform float wetness;
#include "res://code/aftermath.gdshaderinc"

void vertex() {
    rest_point = VERTEX;
    rest_axis = NORMAL;
    VERTEX = buckle(VERTEX);
}

void fragment() {
	// Stop the footprint within the gutters, including on foreshortened rails.
	vec2 dx = clamp(dFdx(UV), vec2(-0.012), vec2(0.012));
	vec2 dy = clamp(dFdy(UV), vec2(-0.012), vec2(0.012));
	vec3 orm = textureGrad(response, UV, dx, dy).rgb;
	vec2 print_uv = UV;
	bool glass = UV.x < 0.25 && UV.y > 0.75;
	bool fabric = UV.x > 0.75 && UV.y > 0.75;
	float painted = 1.0 - step(0.5, UV.y);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float upper = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
	float water = wetness * clamp(0.53 + upper * 0.42 + (0.52 - orm.g) * 0.74, 0.09, 1.0);
	float film = (fabric || glass) ? 0.0 : water * orm.r;
	if (glass) {
		// Keep the iris behind the moving front surface. Limit the offset at
		// the metal seat; never parallax the metal itself or cross atlas tiles.
		vec2 offset = vec2(dot(VIEW, TANGENT), dot(VIEW, BINORMAL));
		float edge = length(UV - vec2(0.125, 0.875));
		print_uv -= offset * (0.031 * (1.0 - smoothstep(0.058, 0.109, edge)));
	}
	vec3 paint = textureGrad(finish, print_uv, dx, dy).rgb * COLOR.rgb;
	if (fabric) {
		float lint = pow(1.0 - facing, 3.0);
		paint = paint * (1.0 - 0.37 * water) + vec3(0.028, 0.023, 0.018) * lint;
	} else if (glass) {
		paint *= vec3(0.79, 0.91, 0.95) + vec3(0.35, 0.16, 0.29) * (1.0 - facing);
	}
	ALBEDO = paint * (1.0 - 0.18 * film);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.37;
	METALLIC = orm.b;
	SPECULAR = glass ? 0.55 : (fabric ? 0.26 : 0.385);
	ROUGHNESS = fabric ? max(0.62, orm.g - 0.139 * water) : mix(orm.g, 0.193, film * 0.72);
	NORMAL_MAP = textureGrad(grain, UV, dx, dy).rgb;
	NORMAL_MAP_DEPTH = 0.87 - 0.29 * film;
	CLEARCOAT = glass ? 0.68 : 0.078 * painted + 0.46 * film;
	CLEARCOAT_ROUGHNESS = glass ? 0.085 : 0.31 - 0.14 * film;
    weather_damage(rest_point,orm.g,glass,ALBEDO,ROUGHNESS,METALLIC,CLEARCOAT);
}
