shader_type spatial;
// [FICTIONAL] Procedural world, surface response and animation use authored game values.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;

#define TOPPLED
instance uniform vec4 split_at = vec4(.0,.0,.0,.12);
instance uniform vec4 foliage_tone = vec4(.42,.5,.5,.0);
instance uniform vec4 old_root = vec4(.0,.0,.0,1.);
instance uniform vec4 collapse = vec4(.0);
instance uniform vec4 bed_axis = vec4(.0,.0,.0,1.);
instance uniform vec4 bed_curve = vec4(.0);
instance uniform vec4 bed_slope = vec4(.0);
#include "res://code/growth/foliage.gdshaderinc"
