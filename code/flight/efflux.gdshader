shader_type spatial;
// [FICTIONAL] Local volume behind one engine. Intersect the camera ray
// against the opaque scene before displacing a sample. A wing, tree,
// aircraft or nearer building must remain sharp in front of the stream.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D opaque : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D turbulence : filter_linear, repeat_enable;
// Clock, displayed power, lip size, independent engine phase.
instance uniform vec4 flow_state;
varying vec3 local;
varying flat vec3 eye;

void vertex(){
	local=VERTEX+vec3(0.,0.,4.55);
	eye=inverse(MODELVIEW_MATRIX)[3].xyz+vec3(0.,0.,4.55);
}


float distance_at(vec2 uv,mat4 projection){
	float z=textureLod(scene_depth,uv,.0).r;
	vec4 point=projection*vec4(uv*2.-1.,z,1.);
	return length(point.xyz)/max(.000001,point.w);
}


void fragment(){
	vec3 ray=normalize(local-eye);
	float range=distance_at(SCREEN_UV,INV_PROJECTION_MATRIX);
	float z=(abs(ray.z)<.00002?.00002:ray.z);
	vec2 ends=(vec2(-.031,9.08)-eye.z)/z;
	float near_end=max(.0,min(ends.x,ends.y));
	float far_end=min(range,max(ends.x,ends.y));
	if(far_end<=near_end) discard;
	// Closest approach to the centreline, with a soft axial preference
	// near the mouth at grazing incidence. This stays finite looking into
	// a nozzle without using an expensive screen-sized ray march.
	vec3 weight=vec3(1.,1.,.0273);
	float t=clamp(-dot(eye-vec3(.0,.0,1.65),ray*weight)/dot(ray,ray*weight),near_end,far_end);
	vec3 p=eye+ray*t;
	float power=flow_state.y;
	float burner=smoothstep(.799,.992,power);
	float span=flow_state.z;
	float fade=1.-smoothstep(3.67,8.97,p.z);
	float radius=span*.761+.108*p.z;
	float coverage=fade*(1.-smoothstep(.31,1.04,length(p.xy)/radius));
	coverage*=smoothstep(-.034,.371,p.z)*smoothstep(.0,.42,range-t);
	coverage*=1.-smoothstep(125.,241.,t);
	if(coverage<.002) discard;
	float clock=flow_state.x;
	vec3 v=vec3(p.xy*1.168,p.z*.349-clock*3.947)+flow_state.w;
	vec4 eddy=texture(turbulence,v)*2.-1.;
	vec4 detail=texture(turbulence,v*2.183+.043*eddy.xyz+clock*.218)*2.-1.;
	vec3 curl=.842*eddy.xyz+.374*detail.xyz;
	vec2 wave=(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*curl).xy;
	vec2 offset=wave*vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.)*coverage;
	vec2 uv=SCREEN_UV+offset*mix(.00187,.00533,power);
	if(distance_at(uv,INV_PROJECTION_MATRIX)<t-.061) uv=SCREEN_UV;
	vec3 background=textureLod(opaque,uv,.0).rgb;
	// Short peach core with an intermittent, cooler shear layer. Break
	// up the tapered streak in body space. The film freezes with the game.
	float len=mix(1.51,4.87,burner)*span*1.68;
	float axial=p.z/len;
	float period=cos(p.z*(6.12-.283*p.z)+eddy.a*.64+clock*3.41);
	float r=length(p.xy+.061*curl.xy*(.38+axial))/(span*(.72-.116*period));
	float feather=smoothstep(.012,.29,axial)*(1.-smoothstep(.44,1.12,axial));
	float envelope=feather*(1.-smoothstep(.117,1.21,r));
	float ripples=(.427+.248*period+.091*eddy.a+.087*detail.a);
	vec3 colour=mix(vec3(1.,.254,.061),vec3(.347,.196,.71),smoothstep(.37,.898,r));
	float angle=1.-smoothstep(.86,.996,abs(ray.z));
	float leak=burner*envelope*max(.073,ripples)*(.137+.928*angle);
	ALBEDO=background+colour*leak*1.743;
	ALPHA=coverage*clamp(.282+.657*power,.0,.964);
}
