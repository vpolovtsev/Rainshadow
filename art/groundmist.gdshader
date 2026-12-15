shader_type fog;
// [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

global uniform float field_time;
uniform sampler2D bank : repeat_enable, filter_linear;
uniform float moisture;
uniform vec3 particles : source_color;

void fog() {
	// A shallow drifting inversion layer. The two differently advected
	// projections lift and tear the same banks as the camera crosses them.
	vec3 p = WORLD_POSITION;
	vec2 drift = vec2(.57,-.23)*field_time;
	vec2 air = p.xz-drift;
	float low = textureLod(bank,(air+p.y*vec2(.7,.29))/338.,0.).r;
	float swell = textureLod(bank,mat2(vec2(.8,-.6),vec2(.6,.8))*(air-.36*drift)/137.+.37,0.).r;
	float top = 2.8 + 11.*low + 3.8*swell;
	float bank_height = 1.-smoothstep(-.36*top,1.28*top,p.y);
	DENSITY = moisture * bank_height * (.23+.96*low+.73*swell);
	ALBEDO = particles;
}
