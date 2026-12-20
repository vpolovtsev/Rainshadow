shader_type spatial;
// [FICTIONAL] Fine grain and woven seat inserts in the sheltered cab.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D dials : filter_linear_mipmap_anisotropic, repeat_disable;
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
		vec2 pointer=vec2(sin(pos),cos(pos));
		float radial=dot(p,pointer);
		float side=abs(dot(p,vec2(pointer.y,-pointer.x)));
		float taper=mix(.026,.011,smoothstep(.01,.621,radial));
		float line=(1.-smoothstep(taper,taper+.62*w,side))*
			smoothstep(-.152,-.126+w,radial)*(1.-smoothstep(.578,.634+w,radial));
		float hub=1.-smoothstep(.064,.086+w,r);
		float lip=smoothstep(.802,.834+w,r)*(1.-smoothstep(.938,.979+w,r));
		float spark=.096+.082*cos(theta+.32);
		vec2 tile=vec2(mod(dial,2.),floor(dial*.5));
		vec2 coord=tile*.5+vec2(1.+p.x,1.-p.y)*.25;
		vec3 art=texture(dials,coord).rgb*(1.-smoothstep(.148,.534,w));
		vec3 ink=art.r*vec3(.741,.753,.666)+art.g*vec3(.861,.113,.021)+art.b*vec3(.907,.536,.125);
		vec3 lit=vec3(.823,.153,.038)*line;
		float arc=smoothstep(.236,.515,p.y-p.x*.235)*(1.-smoothstep(.738,.816,r));
		float bevel=1.-smoothstep(.015,.027+w,abs(r-.86));
		ALBEDO=vec3(.012,.014,.012)+ink+lip*spark+vec3(.08*bevel);
		ALBEDO=mix(ALBEDO+lit,vec3(.055,.051,.041),hub);
		ALBEDO+=vec3(.056,.065,.073)*arc;
		ROUGHNESS=.243-.128*lip;
		METALLIC=.73*lip;
		EMISSION=ink*.303+lit*(1.-hub)*.436;
	}
}
