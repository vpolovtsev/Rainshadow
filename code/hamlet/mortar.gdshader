shader_type spatial;
// [FICTIONAL] Recessed wall layers and their matching detached face.
// One draw per loss, plus one short-lived draw for all its loose pieces.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float field_time;
global uniform float wetness;
uniform sampler2DArray pigments : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray mortar : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray grit : filter_linear_mipmap, repeat_enable;
uniform sampler2D landings : filter_nearest, repeat_disable;
instance uniform int flight_row=-1;
instance uniform float released=0.;
instance uniform float scale_y=1.;
instance uniform float grimed=0.;
instance uniform vec4 face_uv=vec4(.0,.0,1.,-1.);
instance uniform vec3 face_tone=vec3(1.);
varying vec3 tint;
varying float undercut;
varying flat float plate;
varying flat float style;

vec3 orbit_piece(vec4 turn,vec3 point){
	return point+2.*cross(turn.xyz,cross(turn.xyz,point)+turn.w*point);
}

void free_chip(inout vec3 pos,inout vec3 axis,vec4 saved,vec4 travel,vec4 rest,float elapsed,float size_m){
	float seed=saved.z;
	float launch=.064*seed+.043*length(saved.xy);
	float age=elapsed-launch;
	float t=clamp(age,0.,travel.w);
	float after=max(.0,age-travel.w);
	float skip=.142+.117*seed;
	float h=min(skip,after);
	float slide=(2.-h/skip)*h/skip*rest.x;
	vec3 pivot=vec3(saved.xy,.0);
	vec3 center=pivot+travel.xyz*t;
	center.y-=5.3*t*t/size_m;
	center.xz+=slide*travel.xz;
	center.y+=5.3*h*(skip-h)/size_m+(h/skip)*rest.y;
	float settle=smoothstep(.12*skip,skip,h);
	float theta=seed*19.174;
	vec3 spin_axis=normalize(vec3(cos(theta),.13+.482*sin(17.*theta),sin(theta)));
	float twist=(4.21+6.22*seed)*(t+.49*h)*(seed<.48?-1.:1.);
	vec4 rolling=vec4(spin_axis*sin(twist),cos(twist));
	float s=sin(theta),c=cos(theta);
	// Align the painted surface at rest with the ground. Use the short
	// arc between orientations to preserve each polygon's rigid shape.
	vec4 resting=vec4(-c,s,s,c)*.707106781;
	if(dot(resting,rolling)<.0) resting=-resting;
	vec4 turn=normalize(mix(rolling,resting,settle));
	// Short rotation from the local up vector to the sampled ground.
	vec3 up=normalize(vec3(-rest.z,1.,-rest.w));
	vec4 tilt=normalize(vec4(up.z,.0,-up.x,1.+up.y));
	tilt=normalize(mix(vec4(.0,.0,.0,1.),tilt,settle));
	pos=center+orbit_piece(tilt,orbit_piece(turn,pos-pivot));
	axis=orbit_piece(tilt,orbit_piece(turn,axis));
	pos.y-=.631*smoothstep(3.73,4.31,after)/size_m;
}

void vertex(){
	plate=UV2.x;
	style=UV2.y;
	undercut=VERTEX.z;
	tint=COLOR.rgb;
	if(flight_row>=0){
		if(style==3.){
			UV=face_uv.xy+VERTEX.xy*face_uv.zw;
			float aging=plate==6.?.853:1.;
			tint=face_tone*vec3(.478,.569,.548)*aging;
		}
		ivec2 cell=ivec2(int(floor(CUSTOM0.w)),flight_row);
		vec4 travel=texelFetch(landings,cell,0);
		vec4 rest=texelFetch(landings,cell+ivec2(0,textureSize(landings,0).y/2),0);
		free_chip(VERTEX,NORMAL,CUSTOM0,travel,rest,field_time-released,max(.056,scale_y));
	}
}

void fragment(){
	vec3 plane=normalize(NORMAL);
	if(!FRONT_FACING) plane=-plane;
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
	vec2 du=dFdx(UV),dv=dFdy(UV);
	float sign_uv=sign(du.x*dv.y-du.y*dv.x);
	vec3 tangent=dx*dv.y-dy*du.y;
	vec3 bitangent=dy*du.x-dx*dv.x;
	tangent*=sign_uv*inversesqrt(max(dot(tangent,tangent),1.e-18));
	bitangent*=sign_uv*inversesqrt(max(dot(bitangent,bitangent),1.e-18));
	float shadow=1.-.331*smoothstep(.029,.177,-undercut);
	vec3 normal_tone=vec3(.0);
	vec3 texel=vec3(.0);
	float rough=.76;
	bool steel=plate==3. || plate==5.;
	if(plate>=16.){
		vec3 q=vec3(UV,plate-16.);
		vec4 scan=texture(grit,q);
		texel=texture(mortar,q).rgb;
		normal_tone=vec3(scan.rg*2.-1.,scan.a*2.-1.);
		rough=scan.b;
		if(plate==19.){
			vec3 address=vec3(UV*2.,2.);
			vec3 rock=texture(mortar,address).rgb;
			float grain=clamp(dot(rock,vec3(.213,.621,.166))*4.385,.12,1.92);
			texel*=.798+.568*grain;
			normal_tone.xy=normal_tone.xy*.781+.49*(texture(grit,address).rg*2.-1.);
		}
		if(plate==20.){
			texel*=.728;
			normal_tone.xy*=1.278;
		}
	} else {
		vec3 q=vec3(UV,plate);
		if(style==3. && plate==.0) q.x+=floor(q.y)*.433;
		vec3 scan=textureGrad(relief,q,du,dv).rgb;
		texel=textureGrad(pigments,q,du,dv).rgb;
		normal_tone=vec3(scan.rg*2.-1.,.854);
		rough=scan.b;
		if(style>=.95 && style<2.9){
			float grain=clamp(dot(texel,vec3(.317,.571,.112))*2.68+.418,.291,1.431);
			vec3 core=steel?vec3(.213,.227,.223):(plate==6.?vec3(.524,.386,.231):vec3(.469,.412,.342));
			if(plate==.0 && style>1.22) core=vec3(.43,.213,.126);
			if(plate==3. && style<1.2) texel=mix(texel,core*grain,.238);
			else if(plate==6.) texel=core*grain*(.493+.91*texel);
			else texel=core*grain;
		}
	}
	vec3 bump=normal_tone.x*tangent+normal_tone.y*bitangent;
	NORMAL=normalize(plane*max(.371,normal_tone.z)+bump*.81);
	float rain=wetness*(.39+.41*shadow);
	float wear=clamp(grimed,.0,1.);
	ALBEDO=texel*tint*(steel?1.04:1.137)*shadow*(1.-.613*wear)*(1.-.36*rain);
	ROUGHNESS=clamp(rough*(1.-.522*rain),.209,.965);
	METALLIC=steel?.492:.0;
	SPECULAR=steel?.511:.348;
	AO=shadow;
}
