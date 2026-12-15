shader_type spatial;
// [FICTIONAL] Tumbling window chips. The centre follows an authored arc
// until it reaches the sampled terrain, then a short skip and a flat rest.
// Oriented glass and its rim respond to the viewer even while paused.
render_mode cull_disabled, blend_mix, depth_draw_never, shadows_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float field_time;
global uniform float wetness;
instance uniform float released=0.;
varying float show;
varying vec3 barycentric;
varying flat vec3 outside;

vec3 revolve(vec3 p, vec3 axis, float angle){
	float c=cos(angle), s=sin(angle);
	return p*c+cross(axis,p)*s+axis*dot(axis,p)*(1.-c);
}

void vertex(){
	// CUSTOM0 = centre and flight duration. CUSTOM1 = lift and turn.
	float twist=CUSTOM1.w;
	float flight=CUSTOM0.w;
	float dt=field_time-released-UV2.x;
	float t=clamp(dt,0.,flight);
	float settled=max(.0,dt-flight);
	vec3 pivot=CUSTOM0.xyz+CUSTOM1.xyz*t;
	pivot.y-=5.3*t*t;
	float hop=min(settled,.142);
	pivot.y+=7.3*hop*(.142-hop);
	vec3 axis=normalize(vec3(cos(twist),.14+.32*sin(twist*4.27),sin(twist)));
	float angle=twist*(t+hop*.56);
	float flatten=smoothstep(.0,.142,settled);
	vec2 flat_uv=mat2(vec2(cos(twist),sin(twist)),vec2(-sin(twist),cos(twist)))*UV;
	vec3 chip=revolve(VERTEX-CUSTOM0.xyz,axis,angle);
	VERTEX=pivot+mix(chip,vec3(flat_uv.x,.0,flat_uv.y),flatten);
	vec3 moving=revolve(NORMAL,axis,angle);
	vec3 landing=vec3(.0,moving.y<0. ? -1. : 1.,.0);
	NORMAL=normalize(mix(moving,landing,flatten));
	show=step(.0,dt)*(1.-smoothstep(.67+UV2.y,1.15+UV2.y,settled));
	// Barycentric distance measures the perimeter of the original chip.
	// Interior edges introduced during triangulation have no bright border.
	int bits=int(COLOR.a*7.+.5);
	outside=vec3(float(bits&1),float((bits>>1)&1),float((bits>>2)&1));
	barycentric=COLOR.rgb;
}

void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec3 widths=clamp(fwidth(barycentric)*.66,vec3(.008),vec3(.37));
	vec3 edge=(1.-smoothstep(vec3(.0),widths,barycentric))*outside;
	float bevel=max(edge.x,max(edge.y,edge.z));
	float grazing=1.-clamp(abs(dot(NORMAL,VIEW)),.0,1.);
	vec3 reflected=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float sky=smoothstep(-.05,.29,reflected.y);
	ALBEDO=mix(vec3(.036,.056,.052),vec3(.394,.49,.528),sky)*(.62+.38*bevel);
	ROUGHNESS=.127+.124*bevel-.039*wetness;
	SPECULAR=.67;
	ALPHA=show*clamp(.118+.22*sky+.39*bevel+.53*grazing*grazing,.0,.947);
}
