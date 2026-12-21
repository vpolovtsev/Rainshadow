shader_type spatial;
// [FICTIONAL] Curved pilot shade. There is a second, separate canopy above it.
render_mode depth_draw_never, cull_back, specular_schlick_ggx;
instance uniform float tint = .69;

void fragment(){
	float rim = 1. - clamp(dot(VIEW,NORMAL),0.,1.);
	ALBEDO = COLOR.rgb*.37;
	SPECULAR = .39;
	METALLIC = .11;
	ROUGHNESS = .196;
	CLEARCOAT = .241;
	CLEARCOAT_ROUGHNESS = .21;
	ALPHA = clamp(tint+.359*rim*rim,.16,.98);
}
