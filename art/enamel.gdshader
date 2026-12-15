shader_type spatial;
// [FICTIONAL] Game environment and presentation model. Values are artistic approximations.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float wetness;
uniform vec3 pigment : source_color;
uniform sampler2D finish : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 response;
uniform bool glazing;
varying float skyward;

void vertex() {
	skyward = (MODEL_NORMAL_MATRIX*NORMAL).y;
}

void fragment() {
	// The metal plate scan stores roughness in G. The larger brush pattern
	// modulates deposited dirt, not the underlying pigment or metalness.
	float patina = texture(finish,UV*.43+vec2(.36,.19)).g-.66;
	float speckle = texture(finish,UV*1.93).g-.66;
	float wash = smoothstep(.12,.92,wetness)*clamp(.38+.58*skyward-patina,.02,1.);
	float coat = glazing ? .91 : mix(.065,.72,wash);
	vec3 base = pigment*COLOR.rgb;
	base *= 1.+(.45*patina+.28*speckle)*(glazing ? .26 : 1.);
	ALBEDO = base*(1.-wash*.22);
	ROUGHNESS = clamp(response.x + .46*speckle + .23*patina - .25*wash,.085,.96);
	METALLIC = response.y;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = clamp(.15+.42*speckle+.08*patina,.07,.32);
}
