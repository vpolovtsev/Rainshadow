shader_type spatial;
// [FICTIONAL] Kit surface, selective fit-out and erection timing.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float wetness;
global uniform float field_time;
uniform sampler2D enamel : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
// Weathered boards use the same licensed scanned surface as the buildings.
uniform sampler2DArray timber : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rings : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float work = 1.;
instance uniform vec4 seating=vec4(.021);
instance uniform vec3 pigment=vec3(1.);
instance uniform vec3 cloth_pivot = vec3(0.);
// [FICTIONAL] Woven strip between the chest and the carried mesh. Its
// unbent coordinates keep the fibre texture from swimming as it moves.
instance uniform vec4 webbing = vec4(0.);
// -2 is a normal worksite, -1 an unstaffed row, >=0 a scheduled delivery.
instance uniform float handoff = -2.;
varying vec3 local;
varying vec3 axis;
varying flat float kind;

void vertex(){
	kind=UV.x;
	local=VERTEX+cloth_pivot;
	axis=NORMAL;
	if (kind>5.5 && kind<6.5) {
		float t=clamp(UV2.x,0.,1.);
		float weight=t*t*(3.-2.*t);
		float centre=sin(t*3.14159265);
		VERTEX+=webbing.xyz*centre*centre;
		VERTEX+=vec3(.39,-.19,1.)*webbing.w*centre*sin(weight*6.2831853);
	}
	if(kind>=10.5 && kind<14.5) VERTEX.y+=seating[int(round(kind))-11];
	if(UV2.y < 1.99){
		float t=work-UV2.x;
		float away=UV2.y-work;
		if(t<0.||away<0.) VERTEX=vec3(0.);
		else{
			float drop=handoff>=-1.&&abs(handoff-UV2.x)>.0001 ? .038 : .21;
			VERTEX.y += drop*pow(1.-smoothstep(0.,.03,t),2.)+.096*(1.-smoothstep(0.,.02,away));
		}
		if(kind>3.5 && kind<4.5){
			float wind=.75*sin(6.*local.x-2.6*field_time)+.25*sin(17.*local.x+4.*field_time+13.*local.y);
			float free_edge=smoothstep(1.96,2.31,local.y)*(1.-smoothstep(2.65,2.94,local.y));
			VERTEX.z+=.037*wind*free_edge;
		}
	}
}

void fragment(){
	int layer=int(kind+.5);
	vec3 w=axis*axis;
	w*=w;
	w/=max(.0001,dot(w,vec3(1.)));
	bool fabric=layer==1 || layer==6 || layer==7 || layer==9;
	bool steel=layer==0 || (layer>=11 && layer<=14);
	vec3 p=local*(fabric ? 3.62 : (layer==5 || layer==8 ? 4.83 : 2.34));
	vec4 tex;
	if(fabric||layer==4){
		tex=texture(weave,p.zy)*w.x+texture(weave,p.xz)*w.y+texture(weave,p.xy)*w.z;
	}else if(layer==2){
		// Keep grain bound to the board as it passes from rack to hands.
		vec2 board=abs(axis.x)>.66 ? vec2(local.z,local.y) : vec2(local.x,local.y+local.z);
		vec3 uvw=vec3(board*vec2(.547,.516)+vec2(.19,.048),6.);
		vec3 wood=texture(timber,uvw).rgb;
		vec3 relief=texture(rings,uvw).rgb;
		float stain=clamp(dot(wood,vec3(.269,.654,.077))*3.4,.16,1.72);
		tex=vec4(relief.rg,relief.b,stain-.43);
	}else{
		tex=texture(enamel,p.zy)*w.x+texture(enamel,p.xz)*w.y+texture(enamel,p.xy)*w.z;
	}
	vec3 tone=COLOR.rgb*COLOR.rgb;
	if(layer==4){
		vec2 net=local.xy*vec2(32.,24.)+vec2(.011,.047)*sin(7.*local.y+11.*local.x);
		vec2 holes=abs(fract(net)-.5);
		float fade=smoothstep(.19,.94,length(fwidth(net)));
		if(max(holes.x,holes.y)<.373*(1.-fade)) discard;
		tone*=.91-.38*fade;
	}
	float variation=tex.b-.487;
	float water=wetness*(.46+max(0.,axis.y)*.53);
	float wear=fabric||layer==4 ? .49 : tex.a;
	float grain=clamp(.976+variation*.51+.48*(wear-.49),.54,1.48);
	if(layer==2) grain=clamp(.43+tex.a,.28,1.54);
	ALBEDO=tone*grain*(1.-water*.22);
	METALLIC=steel?.51:.035;
	ROUGHNESS=clamp((steel?.435:(fabric?.86:.68))-.39*water+variation*.23,.16,.94);
	if(layer==2) ROUGHNESS=clamp(tex.b*(1.-water*.33),.31,.91);
	if(layer==5){
		// A worn enamel edge has a narrower highlight than the centre.
		// The occlusion bake spares seams and shows bare spots on ridges.
		float edge=clamp(1.-max(abs(axis.x),max(abs(axis.y),abs(axis.z))),0.,.5);
		float ridge=smoothstep(.027,.248,edge)*smoothstep(.24,.88,UV.y);
		float polish=ridge*smoothstep(.28,.82,tex.a);
		vec3 film=vec3(.211,.19,.157);
		ALBEDO=mix(ALBEDO,film,.24*polish);
		float dust=smoothstep(.218,.72,tex.b+.31*tex.a-.09);
		ALBEDO+=vec3(.052,.044,.029)*(.26+.45*dust)*(.63+.37*UV.y);
		ALBEDO+=vec3(.044,.033,.025)*smoothstep(.47,.89,tex.a)*(.21+.61*UV.y);
		METALLIC=.11+.39*polish;
		ROUGHNESS=clamp(.64+variation*.4-water*.22-polish*.17,.23,.79);
		SPECULAR=.275;
	}
	if (layer==6) {
		float border=abs(axis.y);
		ALBEDO=(ALBEDO*.72+vec3(.069,.049,.028))*(.74+.27*tex.a+.11*border);
		SPECULAR=.14;
		METALLIC=0.;
		ROUGHNESS=clamp(.91-.19*water+variation*.12,.58,.94);
	}
	// [FICTIONAL] The hat and bib keep their colour under area lighting.
	// Only the coated strip responds strongly to the rim of a bright sky.
	if (layer==7) {
		ALBEDO*=vec3(1.11,1.13,1.1);
		ROUGHNESS=clamp(.42+variation*.31-.17*water,.16,.69);
		SPECULAR=.56;
		METALLIC=.177;
		RIM=.117;
		RIM_TINT=.61;
	} else if (layer==8) {
		float dust=smoothstep(.37,.78,tex.a+.41*variation)*(.24+.76*smoothstep(.14,.25,local.y));
		float scrape=smoothstep(.692,.87,tex.b)*smoothstep(.47,.77,UV.y);
		ALBEDO=mix(tone*pigment*grain*(1.-.12*water),vec3(.29,.226,.154),.28*dust);
		ALBEDO+=vec3(.18,.14,.1)*scrape;
		SPECULAR=.395;
		METALLIC=0.;
		ROUGHNESS=clamp(.4+variation*.41+.117*dust-.165*water,.235,.73);
	} else if (layer==9) {
		float hem=1.-smoothstep(-.204,.05,local.y+.072*variation);
		float grime=hem*smoothstep(.23,.67,tex.b-.13*tex.r+.08);
		ALBEDO=mix(ALBEDO*pigment,vec3(.13,.074,.028),.37*grime);
		SPECULAR=.205;
		RIM=.074;
		RIM_TINT=.86;
	} else if (layer==10) {
		SPECULAR=.185;
		ROUGHNESS=.776-.33*water;
		METALLIC=0.;
	}
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec2 d=tex.rg-.501;
	vec3 bump=vec3(0.,d.y,d.x)*w.x+vec3(d.x,0.,d.y)*w.y+vec3(d.x,d.y,0.)*w.z;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX*MODEL_MATRIX)*bump*(fabric?.58:(layer==8?.427:1.03)));
}
