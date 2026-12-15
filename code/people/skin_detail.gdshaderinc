// [FICTIONAL] Fixed to the moving skin chart, including a brow raise.
// The two charts for each member occupy one cell, brows above stubble.
uniform sampler2D follicles : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tissue_field : filter_linear_mipmap_anisotropic, repeat_enable;

void skin_detail(vec2 p,vec2 uv,float reach,float shine,inout vec3 ink,inout vec3 relief) {
	float x=abs(p.x);
	vec2 point=uv*256.-vec2(128.,77.);
	float blend=(1.-smoothstep(1.74,5.13,reach))*(1.-smoothstep(64.,74.,x))*(1.-shine);
	if (blend>.0) {
		vec2 scale=vec2(.968,1.013);
		vec2 station=point*scale+.492*vec2(sin(.131*p.y+portrait),cos(.069*p.x));
		vec4 fine=texture(tissue_field,(station+portrait*vec2(19.73,8.291))/62.);
		float eye=length((abs(p)-vec2(35.6,.0))*vec2(.62,1.));
		float cheek=smoothstep(3.,12.,eye);
		float lip=1.-smoothstep(.71,1.19,length((p-vec2(.0,76.))*vec2(.039,.119)));
		float level=blend*(.47+.53*cheek)*(1.-.71*lip);
		ink*=1.+level*1.75*(fine.b-.5);
		relief.xy+=level*1.27*(fine.xy-.5);
		relief.z+=level*.62*(fine.a-.5);
		bool upper=p.y<.0;
		vec2 area=upper?(point+vec2(64.,32.))*7.:(point+vec2(70.,-37.))*6.4;
		float h=upper?224.:544.;
		vec2 corner=vec2(896.,h);
		vec2 edge=min(area,corner-area);
		float band=smoothstep(2.,27.,min(edge.x,edge.y));
		if(band>.0) {
			vec2 dims=vec2(4480.,3072.);
			vec2 id=vec2(mod(portrait,5.),floor(portrait*.2));
			vec2 at=(id*vec2(896.,768.)+area+vec2(.0,upper?.0:224.))/dims;
			float fiber=texture(follicles,at).r;
			vec2 step_uv=(upper?vec2(.32,1.23):vec2(1.34,.162))/dims;
			float rise=texture(follicles,at+step_uv).r-texture(follicles,at-step_uv).r;
			float mask=band*blend;
			if(upper) {
				// In a close portrait resolve the authored strokes over
				// the softer pigment beneath the hairs.
				vec3 bed=textureLod(portraits,face_uv(uv),1.12).rgb;
				ink=mix(ink,bed*1.087,.665*mask);
			}
			ink*=1.+mask*(.174*rise-(upper?.757:.684)*fiber);
			relief.xy+=mask*rise*(upper?vec2(.019,.095):vec2(.081,.013));
			relief.z=mix(relief.z,.726,mask*fiber);
		}
		relief.xy=clamp(relief.xy,vec2(.051),vec2(.949));
	}
}
