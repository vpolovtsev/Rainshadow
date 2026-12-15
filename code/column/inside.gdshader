shader_type spatial;
// [FICTIONAL] Scorched cabin edges and patches of remaining glass.
// The same bend as the exterior keeps the window return against its frame.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://code/aftermath.gdshaderinc"
#include "res://code/column/crease.gdshaderinc"

void vertex() {
    rest_point = VERTEX;
    rest_axis = NORMAL;
    VERTEX = fold_body(VERTEX) + panel_sag(rest_point) + press_sheet(rest_point);
}

void fragment() {
    if (!FRONT_FACING) NORMAL = -NORMAL;
    vec3 w = pow(abs(rest_axis),vec3(4.));
    w /= max(w.x+w.y+w.z,.0001);
    vec3 flakes = wear_sample(rest_point*.84+vec3(.53,.17,.73),w);
    float chip = smoothstep(.841,.94,COLOR.a);
    float soot = smoothstep(.215,.677,flakes.g+.31*(flakes.b-.5));
    vec3 coat = mix(COLOR.rgb,vec3(.017,.013,.011),soot*.71);
    ALBEDO = mix(coat*(.64+.97*flakes.b),COLOR.rgb,chip);
    METALLIC = .58*COLOR.a*(1.-chip);
    ROUGHNESS = mix(.86-.24*COLOR.a+.12*soot,.124+.22*flakes.r,chip);
    SPECULAR = .36+.31*chip;
    CLEARCOAT = chip*.88;
    CLEARCOAT_ROUGHNESS = .087;
}
