shader_type canvas_item;
// [FICTIONAL] Game environment and presentation model. Values are artistic approximations.
render_mode unshaded, blend_disabled;
uniform sampler2D lens : hint_screen_texture, filter_linear;
uniform float iris;
uniform float gain;
uniform bool restore_detail=false;

// [FICTIONAL] Recover contrast lost to the temporal resolve before the
// display curve or any interface text. A local envelope prevents outlines
// around the strongest silhouettes. Leave flat areas and lens grain alone.
float value_at(vec2 p) {
	return dot(textureLod(lens,p,0.).rgb,vec3(.22,.69,.09));
}

vec3 contrast(vec2 p,vec2 px,vec3 color) {
	float c=dot(color,vec3(.22,.69,.09));
	float w=value_at(p-vec2(px.x,0.));
	float e=value_at(p+vec2(px.x,0.));
	float n=value_at(p-vec2(0.,px.y));
	float s=value_at(p+vec2(0.,px.y));
	float low=min(min(w,e),min(n,s));
	float high=max(max(w,e),max(n,s));
	float span=max(high,c)-min(low,c);
	// Reinforce contrast across adjacent pixels. A single bright pixel
	// receives little extra energy, limiting flicker at a distance.
	vec2 d=px*1.5;
	float surround=.25*(value_at(p-d)+value_at(p+d)+value_at(p+vec2(d.x,-d.y))+value_at(p+vec2(-d.x,d.y)));
	float middle=.25*(w+e+n+s);
	float edge=.19*(c-middle)+.81*(mix(middle,c,.38)-surround);
	float weight=.663*smoothstep(.008,.061,span)*(1.-.55*smoothstep(.28,.72,span));
	float limit=min(.043,.178*span);
	// The range of the neighbourhood limits excursions in either direction.
	float amount=clamp(edge*weight,max(-limit,min(.0,low-c)-.038*span),
		min(limit,max(.0,high-c)+.038*span));
	return max(vec3(.0),color+amount*mix(vec3(1.),color/max(.044,c),.32));
}

void fragment(){
	vec2 p = SCREEN_UV;
	vec3 original = textureLod(lens,p,0.).rgb;
	if(restore_detail) original=contrast(p,SCREEN_PIXEL_SIZE,original);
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
