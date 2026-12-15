// [FICTIONAL] Place the low runners, seed heads and shallow bed shadows
// on the same soil islands. Both shaders use the growth noise texture.
float rs_meadow(vec2 foot, float flush, float wet) {
	float bed=textureLod(cloudlets,foot*.173+vec2(.17,-.45),0.).r;
	float patch=.49*bed+.39*flush+.12*wet;
	if (rs_region==3) return smoothstep(.46,.63,patch);
	if (rs_region==4) return smoothstep(.36,.61,patch);
	if (rs_region==1) return smoothstep(.32,.68,patch);
	return smoothstep(.31,.65,patch);
}
