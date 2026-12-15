// [FICTIONAL] Single scatter table. Relative azimuth is unsigned. Sixty
// four nonuniform rows concentrate detail close to the visible horizon.
uniform sampler2D air : filter_linear, repeat_disable;
global uniform vec4 valley_sun;
global uniform vec4 valley_lens;
global uniform float field_time;

vec4 atmospheric_path(vec3 ray,vec3 sun) {
	float opposed=dot(ray.xz,sun.xz)*inversesqrt(max(1.e-10,dot(ray.xz,ray.xz)*dot(sun.xz,sun.xz)));
	float x=acos(clamp(opposed,-1.,1.))*(95./PI);
	float v=sqrt(clamp(ray.y,.0,1.))*63.;
	float s=clamp((.5+sign(sun.y)*sqrt(abs(sun.y)))*(95./1.5),.0,95.);
	vec2 uv=vec2(x+.5,v+.5+64.*floor(s))/vec2(96.,6144.);
	return mix(textureLod(air,uv,.0),textureLod(air,uv+vec2(.0,1./96.),.0),fract(s));
}

vec3 twilight(vec3 sky,vec3 ray,vec3 sun,float clear,float radiant) {
	float day=smoothstep(-.175,.192,sun.y);
	float close=clamp(dot(ray,sun),.0,1.);
	float rim=1.-smoothstep(.0,.39,ray.y);
	float up=smoothstep(.014,.265,ray.y);
	float boundary=smoothstep(-.204,-.067,sun.y)*(1.-smoothstep(-.025,.135,sun.y));
	vec3 colour=sky*mix(vec3(1.22,.812,.586),vec3(.819,.987,1.12),smoothstep(-.04,.29,sun.y));
	// A narrow warm shelf above a cooler band opposite the setting sun.
	float flank=1.-smoothstep(-.93,.08,dot(ray,sun));
	float band=exp(-85.*pow(abs(ray.y-.089+.28*sun.y),2.));
	vec3 violet=mix(vec3(.042,.067,.134),vec3(.227,.119,.137),flank*band);
	vec3 deep=mix(vec3(.036,.047,.078),vec3(.006,.012,.029),up);
	vec3 glow=mix(deep,vec3(.021,.051,.115),day);
	float burn=smoothstep(-.091,.004,sun.y)*(1.-smoothstep(.092,.374,sun.y));
	colour*=mix(vec3(1.),mix(vec3(1.21,.724,.381),vec3(.309,.496,1.206),smoothstep(.073,.336,ray.y)),burn);
	colour+=glow+boundary*violet*(.141+rim*.673);
	colour+=vec3(.9,.239,.052)*pow(close,23.)*boundary*(.169+1.47*max(.0,.15-ray.y));
	vec3 milk=vec3(.074,.103,.131)*rim*day;
	colour+=milk*(1.-.59*up);
	colour*=mix(vec3(1.),vec3(1.124,.974,.791),radiant*rim*day);
	return mix(colour,vec3(dot(colour,vec3(.29,.613,.097))),.32*(1.-clear));
}
