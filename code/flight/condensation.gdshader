shader_type spatial;
// [FICTIONAL] Local mist over the suction side of each wing. Sample
// a swept region of air, truncated at the actual fuselage and ground.
render_mode depth_draw_never, depth_test_disabled, cull_front, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D turbulence : filter_linear, repeat_enable;
global uniform float wetness;
// Clock, visibly condensed fraction, silhouette, body sideslip.
instance uniform vec4 lift_state;
varying vec3 local;
varying flat vec3 eye;
varying flat vec3 upright;
const vec3 CENTRE=vec3(.0,.57,2.9);
const vec3 BOUNDS=vec3(8.13,1.82,5.5);


void vertex(){
	local=VERTEX+CENTRE;
	eye=inverse(MODELVIEW_MATRIX)[3].xyz+CENTRE;
	upright=MODELVIEW_MATRIX[1].xyz;
}


float density(vec3 p,vec4 foil,vec4 profile,float slot,float fall,float curl){
	float x=abs(p.x+.21*lift_state.w*max(.0,p.z));
	float f=(x-foil.x)/(foil.y-foil.x);
	float leading=mix(foil.z,foil.w,f);
	float chord=mix(profile.x,profile.y,f)-leading;
	float level=profile.z+profile.w*f+curl*max(.0,x-4.013);
	// Curl out over the rear half of the root and shed the narrower
	// thread into the wake. The outer edge follows the swept leading edge.
	float width=.32+.15*max(.0,p.z);
	float core=exp(-pow(abs(x-slot-.087*p.z)/width,2.));
	float u=(p.z-leading)/max(.67,chord);
	float span=smoothstep(-.089,.231,f)*(1.-smoothstep(.71,1.04,f));
	float chordwise=smoothstep(-.067,.306,u)*(1.-smoothstep(.636,1.37,u));
	float sheet=span*chordwise;
	float ribbon=core*smoothstep(-1.74,.291,p.z)*(1.-smoothstep(3.27,6.68,p.z))*fall;
	float strength=.89*sheet+ribbon;
	if(strength<.012 || p.y<level-.11) return .0;
	// Irregular, advected structure rather than a scrolling surface.
	vec3 a=vec3(p.xy*.382,p.z*.164-lift_state.x*1.984);
	vec4 eddy=textureLod(turbulence,a,.0)*2.-1.;
	vec4 billow=textureLod(turbulence,a*2.373+.151*eddy.xyz,.0)*2.-1.;
	float top=.176+(.542+.38*eddy.y+.179*billow.y)*min(strength,1.37);
	float v=(p.y-level-.024+.071*eddy.x)/top;
	float depth=smoothstep(-.073,.277,v)*(1.-smoothstep(.52,1.438,v));
	return depth*strength*max(.0,.95+.55*eddy.w+.296*billow.x);
}


void fragment(){
	vec3 ray=normalize(local-eye);
	vec3 direction=mix(ray,vec3(.00001),lessThan(abs(ray),vec3(.00001)));
	vec3 a=(CENTRE-BOUNDS-eye)/direction;
	vec3 b=(CENTRE+BOUNDS-eye)/direction;
	vec3 near_side=min(a,b);
	vec3 far_side=max(a,b);
	float z=textureLod(scene_depth,SCREEN_UV,.0).r;
	vec4 world=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
	float opaque=length(world.xyz)/max(.000001,world.w);
	float lo=max(.0,max(near_side.x,max(near_side.y,near_side.z)));
	float hi=min(opaque,min(far_side.x,min(far_side.y,far_side.z)));
	if(hi<=lo) discard;
	// Span limits and two stations on each of the leading and trailing
	// edges, height and slope. All distances are on the imported models.
	int k=int(lift_state.z);
	vec4 foil=vec4(1.03,4.81,-.927,2.47);
	vec4 profile=vec4(3.564,3.54,.18,-.148);
	float slot=1.24;
	float fall=.941;
	float curl=.0;
	if(k==1){
		foil=vec4(1.17,4.877,-.58,4.21);
		profile=vec4(5.024,4.9,-.417,-.241);
		slot=1.799;
		fall=.529;
	} else if(k==2){
		foil=vec4(1.371,7.404,-1.157,4.807);
		profile=vec4(4.721,6.353,.216,-.193);
		slot=1.787;
		fall=.767;
	} else if(k==3){
		foil=vec4(1.291,6.204,-2.129,3.337);
		profile=vec4(3.615,4.75,-.268,-.083);
		curl=.177;
		slot=1.683;
		fall=.487;
	}
	float step_m=(hi-lo)/12.;
	float integrated=.0;
	for(int j=0;j<12;j++){
		float t=lo+(float(j)+.5)*step_m;
		integrated+=density(eye+ray*t,foil,profile,slot,fall,curl);
	}
	float tau=integrated*step_m*lift_state.y*(1.68+.757*wetness);
	float fade=1.-smoothstep(111.,197.,lo);
	if(tau*fade<.002) discard;
	NORMAL=normalize(.567*VIEW+.32*upright+.432*VIEW_MATRIX[1].xyz);
	ALBEDO=vec3(.828,.889,.941);
	ALPHA=(1.-exp(-tau))*.928*fade;
}
