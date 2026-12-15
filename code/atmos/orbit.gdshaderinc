// [FICTIONAL] The position, phase, scale and distribution of stars are
// artistic. Lunar albedo comes from NASA's Scientific Visualization Studio.
uniform sampler2D stars : filter_linear_mipmap, repeat_enable;
uniform sampler2D luna : filter_linear_mipmap, repeat_enable;

vec3 night_dome(vec3 ray,vec3 sun,float hour,float footprint) {
	vec3 towards=normalize(vec3(sun.x+.23*sun.z,.117-.139*sun.y,sun.z-.23*sun.x));
	float dist=length(ray-towards);
	float moonlight=.051*exp(-dist*8.2)+.46*exp(-dist*71.);
	vec3 haze=vec3(.572,.706,.96)*moonlight;
	float transmission=smoothstep(.021,.331,ray.y);
	// Stable point sources move with sidereal angle, including while the
	// view orbits below. There is no film texture in normal viewing.
	float a=(hour-2.)*TAU/24.;
	vec3 poles=vec3(ray.x,ray.y*.604024+ray.z*.796966,ray.z*.604024-ray.y*.796966);
	vec2 coord=vec2(.5+(atan(poles.z,poles.x)+a)/TAU,.5-asin(clamp(poles.y,-1.,1.))/PI);
	float lod=clamp(log2(max(.25,footprint*739.)),.0,3.17);
	float star=textureLod(stars,coord,lod).r;
	haze+=vec3(.834,.911,1.)*star*(.419+.11*lod)*transmission*(1.-exp(-dist*14.));
	float radius=.00947;
	if(dist<radius+footprint*2.) {
		vec3 side=normalize(cross(towards,vec3(.0,1.,.0)));
		vec3 above=cross(side,towards);
		vec2 m=vec2(dot(ray,side),dot(ray,above))/radius;
		vec3 n=normalize(vec3(m,sqrt(max(1.e-6,1.-dot(m,m)))));
		vec2 uv=.5+vec2(atan(n.x,n.z)/TAU,-asin(clamp(n.y,-1.,1.))/PI);
		float mark=textureLod(luna,uv,clamp(log2(footprint*339./radius),.0,6.)).r;
		float facing=smoothstep(-.07,.205,dot(n,vec3(.427,.156,.89)));
		float edge=smoothstep(-footprint,footprint,radius-dist);
		vec3 rock=mix(vec3(.31,.389,.509),vec3(.92,.97,1.),facing);
		rock*=mix(.17,3.11*pow(mark,2.81),facing);
		haze=mix(haze,rock,edge);
	}
	return haze;
}
