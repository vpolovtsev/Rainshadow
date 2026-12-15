shader_type spatial;
// [FICTIONAL] Procedural world, surface response and animation use authored game values.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#define CUT_WALL
#include "res://code/hamlet/wall.gdshaderinc"
