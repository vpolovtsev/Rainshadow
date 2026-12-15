shader_type spatial;
// [FICTIONAL] Detached fibres and leaves on the game clock. The stored
// transform is the final supporting surface, even after another impact.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float field_time;
global uniform float wetness;
instance uniform float break_time;
instance uniform float impact_time;
varying float wood;
varying float early;
varying vec3 tint;

vec3 tumble(vec3 v,vec3 axis,float angle) {
	return mix(axis*dot(axis,v),v,cos(angle))+cross(axis,v)*sin(angle);
}

void vertex() {
	wood=1.-step(.5,COLOR.a);
	float seed=fract(COLOR.a*2.);
	float origin=mix(impact_time,break_time,wood);
	float t=field_time-origin-mix(.196*seed,.086+.128*seed,wood);
	float duration=INSTANCE_CUSTOM.w;
	float u=clamp(t/duration,.0,1.);
	float roll=1.-smoothstep(.57,1.,u);
	float lift=4.*u*(1.-u);
	float mass=mix(.51+.43*seed,1.226*duration*duration,wood);
	vec3 axis=normalize(vec3(.27+seed,.14-seed,.88-seed));
	mat3 m=mat3(MODEL_MATRIX);
	vec3 p=m*VERTEX;
	float phase=seed*16.+t*16.;
	float rot=(u-1.)*(12.+seed*16.)+.51*cos(phase)*lift;
	p=tumble(p,axis,rot);
	vec3 n=tumble(normalize(MODEL_NORMAL_MATRIX*NORMAL),axis,rot);
	NORMAL=normalize(n*m);
	vec3 d=INSTANCE_CUSTOM.xyz;
	vec3 move=d*(1.-u);
	move.y+=lift*mass;
	move+=vec3(cos(phase),.32*sin(phase*1.32),.52*cos(phase*.54))*.117*(1.-wood)*lift;
	float tail=max(.0,t-duration);
	move.y+=.114*abs(sin(tail*20.))*exp(-tail*9.4)*wood*(1.-smoothstep(.2,.4,tail));
	early=roll;
	tint=COLOR.rgb;
	VERTEX=((p+move)*m)/vec3(dot(m[0],m[0]),dot(m[1],m[1]),dot(m[2],m[2]));
	if(t<.0) VERTEX=vec3(.0);
}
void fragment() {
	if(!FRONT_FACING) NORMAL=-NORMAL;
	float stem=1.-smoothstep(.0,.11,abs(UV.x));
	float line=sin(37.*UV.x+.6*sin(10.*UV.y));
	float vein=smoothstep(.79,1.,cos(47.*UV.y-4.7*abs(UV.x)));
	ALBEDO=tint*(.85+.16*early)*(1.-wetness*.22)*(1.+mix(.24*stem+.13*vein,.109*line,wood));
	BACKLIGHT=ALBEDO*.28*(1.-wood);
	ROUGHNESS=.81-.32*wetness;
	SPECULAR=.21;
}
