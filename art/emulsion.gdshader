shader_type canvas_item;
// [FICTIONAL] Game environment and presentation model. Values are artistic approximations.
render_mode unshaded, blend_disabled;
uniform sampler2D lens : hint_screen_texture, filter_nearest;
uniform float iris;
uniform float gain;
void fragment(){
	vec2 p = SCREEN_UV;
	vec3 original = textureLod(lens,p,0.).rgb;
	vec2 pos = (p-.5)*vec2(1.06,.98);
	float r2 = dot(pos,pos);
	float light = dot(original,vec3(.22,.69,.09));
	// Keep chroma in open shade, headroom for reflective whites, and a soft
	// toe rather than crushing dark cloth and vehicle glass into black.
	vec3 c = mix(original,vec3(light), .14*smoothstep(.74,1.,light) - .033);
	c += (light-.347)*.073*(1.-smoothstep(.28,.55,abs(light-.37)));
	c += vec3(.009,.011,.014) * (1.-smoothstep(.035,.282,light));
	c = mix(c, (vec3(.53,.91,.81)*pow(max(.0,light),.76)+c*.14),gain);
	// Amplifier grain belongs to night vision only. The unassisted
	// lens has no noise layer, including during a dark exposure.
	if(gain>0.){
		float fine = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))))-.5;
		c += fine * (.008+.024*gain) * (1.-light);
	}
	c *= 1.0 - iris * r2 * (.155 + .235*r2);
	COLOR=vec4(c,1.);
}
