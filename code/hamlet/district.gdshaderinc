// [FICTIONAL] Regional wall and roof treatments. The exposure-plate
// numbers come from architecture.py. Keep one choice for a building from
// first construction through a breach and the last moving fragment.
uniform sampler2DArray district_faces : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int district_id = -1;

#include "res://code/hamlet/district_palette.gdshaderinc"
