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

// [FICTIONAL] A second projection wraps around the neck. The portrait
// projection becomes nearly edge-on there. The angle is continuous across
// the nape, with the chart seam hidden on the front of the face.
uniform float taper;
uniform sampler2D hairline : filter_linear_mipmap_anisotropic, repeat_disable;

float nape_detail(vec3 resting, vec3 view_p,vec3 tangent,vec3 binormal,
		inout vec3 ink,inout vec3 relief) {
	vec3 p=vec3(-resting.x,resting.y,-resting.z)/.000915+vec3(3.5,.0,-50.);
	float fade=(1.-smoothstep(43.,77.,p.z))*smoothstep(1650.,1710.,p.y);
	if(fade<.0001) return .0;
	float turn=atan(p.x,-p.z+.000001);
	vec2 st=vec2(turn*87.,1935.-p.y);
	vec2 top=vec2(2048.,3584.);
	vec2 uv=vec2(1024.,taper*896.)+clamp(st*4.,vec2(-1016.,6.),vec2(1016.,890.));
	float strand=texture(hairline,uv/top).r;
	float groom=textureLod(hairline,uv/top,3.44).r;
	float ear=smoothstep(79.,93.,abs(p.x))*(1.-smoothstep(12.,31.,abs(p.z+4.)));
	ear*=smoothstep(1792.,1811.,p.y)*(1.-smoothstep(1879.,1896.,p.y));
	float motion=smoothstep(1713.,1740.,p.y)*(1.-ear);
	float density=.479*strand+.639*groom;
	// Fine growth continues under the overlapping bundles near the rim.
	float cover=motion*mix(density,1.-.106*(1.-strand),smoothstep(.52,1.,groom));
	vec4 pore=texture(tissue_field,st/64.38+portrait*.076);
	vec4 tint=texture(twill,st/131.);
	vec3 skin=textureLod(portraits,face_uv(vec2(.697,.437)),4.).rgb;
	vec3 lower=textureLod(portraits,face_uv(vec2(.735,.581)),4.).rgb;
	skin=mix(lower,skin,smoothstep(1712.,1818.,p.y));
	float jaw=smoothstep(1700.,1776.,p.y)*(1.-smoothstep(1783.,1831.,p.y));
	float blemish=texture(tissue_field,st/296.).b-.5;
	skin*=.94+1.067*(pore.b-.5)+.61*(tint.b-.48)+.821*blemish+.085*jaw;
	float brown=.5+.5*sin(portrait*.973);
	vec3 hair=mix(vec3(.011,.008,.007),vec3(.059,.039,.022),brown);
	hair*=.679+.572*pore.b+.75*(1.-strand);
	vec3 color=mix(skin,hair,cover);
	color*=1.-.316*motion*groom*(1.-strand);
	ink=mix(ink,color,fade);
	vec2 e=vec2(1.42,.391);
	float ridge=texture(hairline,(uv+e)/top).r-texture(hairline,(uv-e)/top).r;
	vec2 xy=(pore.xy-.5)*1.067+.38*(tint.xy-.5);
	xy+=motion*ridge*vec2(.47,.129);
	vec3 side=vec3(-cos(turn),.0,-sin(turn));
	vec3 grad=side*xy.x-vec3(.0,xy.y,.0);
	vec2 slope=laid_slope(grad,dFdx(resting),dFdy(resting),dFdx(view_p),dFdy(view_p),tangent,binormal);
	relief.xy=mix(relief.xy,clamp(.5+slope*.821,vec2(.063),vec2(.937)),fade);
	relief.z=mix(relief.z,.597+.173*cover+.253*(pore.a-.5),fade);
	return fade;
}
