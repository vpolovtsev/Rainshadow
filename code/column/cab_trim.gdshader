shader_type spatial;
// [FICTIONAL] Fine grain and woven seat inserts in the sheltered cab.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
instance uniform vec2 motion=vec2(.0);
varying vec3 cabin;
void vertex(){
	cabin=VERTEX;
}
void fragment(){
	vec2 near_uv=cabin.xy+cabin.z*vec2(.37,.84);
	vec4 pores=texture(grain,near_uv*2.189);
	float gloss=COLOR.a;
	float strand=texture(grain,near_uv*8.194).b;
	float fibre=1.-smoothstep(.0,.118,abs(gloss-.36));
	ALBEDO=COLOR.rgb*(.52+.527*pores.b+.466*fibre*(strand-.5));
	ROUGHNESS=.85-.48*gloss+.094*(pores.g-.5);
	METALLIC=.39*smoothstep(.56,.92,gloss);
	vec3 nap=vec3(pores.rg-.5,.0);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX*MODEL_MATRIX)*nap*(.154+fibre*.186));
	// The four instrument faces reserve the top alpha code. RGB carries
	// the local coordinates and a dial number. Anti-alias in pixel space.
	EMISSION=vec3(.0);
	if(gloss>.96){
		vec2 p=2.*COLOR.rg-1.;
		float r=length(p);
		float w=clamp(fwidth(p.x)+fwidth(p.y),.008,.72);
		float dial=round(COLOR.b*3.);
		float theta=atan(p.x+1.e-6,p.y);
		float reading=motion.x;
		if(dial>.5) reading=.27+.36*motion.x+.09*motion.y;
		if(dial>1.5) reading=.437+motion.y*.035;
		if(dial>2.5) reading=.76-.04*motion.x;
		float pos=4.64*(reading-.5);
		float d=abs(sin(theta-pos))*r;
		float line=(1.-smoothstep(.019,.022+.57*w,d))*step(.0,cos(theta-pos))*(1.-smoothstep(.508,.55+w,r));
		float sectors=theta*4.322;
		float ticks=mix(1.-smoothstep(.075,.102+w,abs(fract(sectors+.5)-.5)),
			1.-smoothstep(.047,.084+.46*w,abs(fract(sectors*.25+.5)-.5)),1.-smoothstep(.58,.59+w,r));
		ticks*=smoothstep(.473,.49+w,r)*(1.-smoothstep(.698,.712+w,r))*(1.-smoothstep(2.35,2.42,abs(theta)));
		ticks*=1.-smoothstep(.098,.26,w);
		float lip=smoothstep(.745,.788+w,r)*(1.-smoothstep(.901,.927+w,r));
		float spark=.086+.071*cos(theta+.32);
		float hub=1.-smoothstep(.076,.107+w,r);
		vec3 ink=mix(vec3(.611,.659,.549),vec3(.704,.169,.056),smoothstep(1.62,1.71,theta));
		ALBEDO=vec3(.012,.014,.012)+lip*spark+ink*ticks+line*vec3(.59,.128,.037)+vec3(hub*.151);
		ALBEDO+=vec3(.047,.056,.067)*smoothstep(-.12,.49,p.y)*(1.-smoothstep(.61,.769,r));
		ROUGHNESS=.31-.14*lip;
		METALLIC=.69*lip;
		EMISSION=ink*.174*ticks+vec3(.306,.061,.013)*line;
	}
}
