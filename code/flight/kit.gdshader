shader_type spatial;
// [FICTIONAL] Shallow abrasions in the shell and seams in the harness.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D canvas : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float webbing = 0.;

void fragment(){
	vec3 fibre=texture(canvas,UV*vec2(11.7,10.9)).rgb;
	float worn=smoothstep(.11,.412,COLOR.g);
	ALBEDO=COLOR.rgb*(.895+.133*fibre.b+.094*webbing*(fibre.g-.5));
	SPECULAR=.398-.14*webbing;
	ROUGHNESS=clamp(.585+.117*(fibre.b-.5)+.141*webbing-.212*worn,.295,.892);
	METALLIC=worn*.451;
	CLEARCOAT=(1.-webbing)*.098;
	CLEARCOAT_ROUGHNESS=.349;
	NORMAL_MAP=vec3(fibre.rg,1.);
	NORMAL_MAP_DEPTH=.093+.583*webbing;
}
