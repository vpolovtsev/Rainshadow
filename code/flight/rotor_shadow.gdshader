shader_type spatial;
// [FICTIONAL] Actual blade silhouette in the shadow pass.
render_mode cull_disabled,shadows_disabled;
#include "res://code/flight/cone.gdshaderinc"
instance uniform float breadth : instance_index(1) = 1.;

void vertex(){
	section(VERTEX,NORMAL,UV,UV2,0.,breadth);
}
