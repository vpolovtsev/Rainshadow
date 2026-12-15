// [FICTIONAL] A shallow sheet over a sampled depression. The displaced bed
// clips the margin. The thin edge reveals the actual silt, rut and rock colors.
// The simple material only needs sky lighting. The close one samples opaque
// depth and color without a second camera.
render_mode blend_mix, cull_disabled, diffuse_burley, specular_schlick_ggx;
#ifdef LOCAL_REFLECTIONS
uniform sampler2D water_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D water_scene : hint_screen_texture, filter_linear, repeat_disable;
#include "res://code/terrain/reflection.gdshaderinc"
#endif
uniform float pool_clock=0.;
instance uniform float filling=0.;
instance uniform vec4 ring0=vec4(0.);
instance uniform vec4 ring1=vec4(0.);
instance uniform vec4 ring2=vec4(0.);
instance uniform vec4 ring3=vec4(0.);
instance uniform vec4 ring4=vec4(0.);
instance uniform vec4 ring5=vec4(0.);
varying vec3 surface_point;
varying float column;

void vertex() {
	float drop=UV.y*(1.-filling);
	VERTEX.y-=drop;
	column=UV.x-drop;
	surface_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

// Two sets of impact centres with different spacing interrupt the reflection.
// The expanding packet has a narrow leading edge and a broader trailing wave.
vec2 shower(vec2 p,float t) {
	vec3 k=fract(floor(p).xyx*vec3(.1071,.1193,.13391));
	k+=dot(k,k.yzx+31.73);
	k=fract((k.xxy+k.yxx)*k.zyx);
	vec2 q=fract(p)-.5+.35*(k.xy-.5);
	float r=length(q);
	float age=fract(k.z+t*(.91+.46*k.y));
	float x=r-.49*age;
	float fall=(1.-smoothstep(.014,.142,abs(x)))*(1.-smoothstep(.095,.79,age));
	return .095*q/max(r,.035)*sin(83.*x)*fall;
}

vec2 wake(vec2 p,vec4 ring) {
	float age=pool_clock-ring.z;
	if(ring.w<=0.||age<0.||age>=1.6) return vec2(0.);
	vec2 d=p-ring.xy;
	float r=length(d);
	float chop=sin(dot(d,vec2(45.,-17.))+age*6.5)*sin(dot(d,vec2(27.,51.))-4.9*age);
	float x=r-.074-age*(.76+ring.w*.41)+.013*chop;
	float power=ring.w*(1.-smoothstep(.06,1.6,age))*(1.-smoothstep(.045,.235+age*.081,abs(x)));
	float wave=sin(49.*x)+.38*sin(91.*x+1.72*chop);
	return d/max(.043,r)*wave*power*.412*(1.+.28*chop);
}

void fragment() {
	vec2 p=surface_point.xz;
	float dist=length(CAMERA_POSITION_WORLD-surface_point);
	float size=max(length(dFdx(p)),length(dFdy(p)));
	float band=clamp(column,0.,.44);
	float film=smoothstep(.0,.044,band);
	float t=pool_clock;
	vec2 slope=.012*vec2(sin(dot(p,vec2(7.38,3.4))+t*2.15),cos(dot(p,vec2(3.1,-13.8))+t*1.3));
	if(dist<46. && size<.034) {
		float visible=(1.-smoothstep(27.,46.,dist))*(1.-smoothstep(.004,.034,size));
		slope+=.008*visible*vec2(sin(dot(p,vec2(31.8,-17.64))+4.27*t),sin(dot(p,vec2(19.8,34.42))+5.11*t));
		vec2 rain=shower(p*2.36,t)+shower(mat2(vec2(.8,-.6),vec2(.6,.8))*p*3.67+28.13,t*1.22)*.85;
		vec2 rings=wake(p,ring0)+wake(p,ring1)+wake(p,ring2)+wake(p,ring3)+wake(p,ring4)+wake(p,ring5);
		slope+=clamp(rain+rings,vec2(-.42),vec2(.42))*visible;
	}
	vec3 normal=normalize(vec3(slope.x,1.,slope.y));
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.)).xyz);
#ifdef LOCAL_REFLECTIONS
	vec4 local_light=water_return(VERTEX,reflect(-VIEW,NORMAL),VIEW_MATRIX[1].xyz,PROJECTION_MATRIX,INV_PROJECTION_MATRIX);
	local_light.a*=film;
	RADIANCE=local_light;
#endif
	float glance=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	float sediment=1.-exp(-7.4*band);
	float flecks=.5+.26*sin(3.88*p.x+5.73*p.y)+.24*sin(11.36*p.y-7.1*p.x);
	ALBEDO=mix(vec3(.092,.064,.034),vec3(.057,.048,.034),sediment)*(.88+.23*flecks);
	SPECULAR=.366;
	ROUGHNESS=mix(.205,.107,film)+.018*flecks;
	ALPHA=clamp((.24+.58*sediment+.31*glance)*(.36+.64*film),.07,.96);
}
