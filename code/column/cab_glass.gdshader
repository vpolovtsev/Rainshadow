shader_type spatial;
// [FICTIONAL] Only the live, nearby windows use transmission. Keep
// the same sockets, sweep, material and wear as the closed shell.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;
#define CAB_VIEW
#include "res://code/column/chassis.gdshaderinc"
