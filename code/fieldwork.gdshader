shader_type spatial;
// [FICTIONAL] Kit surface, selective fit-out and erection timing.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float wetness;
global uniform float field_time;
uniform sampler2D enamel : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hessian : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float sacking=0.;
instance uniform float sag=0.;
uniform sampler2D thread : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sawn : filter_linear_mipmap_anisotropic, repeat_enable;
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
instance uniform vec4 press = vec4(0.);
varying vec3 local;
varying vec3 axis;
varying flat float kind;

void vertex(){
	kind=UV.x;
	local=VERTEX+cloth_pivot;
	axis=NORMAL;
	// Leave both stitched seams under the palms. Loose fill hangs between
	// the wrists, settling level over the lip without displacing the weave.
	if (sag>0.) {
		float across=clamp(1.-abs(VERTEX.x)*4.89,0.,1.);
		float load=across*across*(3.-2.*across);
		float belly=1.-smoothstep(.039,.155,VERTEX.y);
		VERTEX.y-=sag*load*(.028+.019*belly);
		VERTEX.z+=sag*load*VERTEX.z*.081;
		float slope=6.*across*(1.-across)*sign(VERTEX.x)*sag*4.89;
		NORMAL.x-=slope*((.028+.019*belly)*NORMAL.y-.081*VERTEX.z*NORMAL.z);
		NORMAL=normalize(NORMAL);
	}
	if (kind>5.5 && kind<6.5) {
		float t=clamp(UV2.x,0.,1.);
		float weight=t*t*(3.-2.*t);
		float centre=sin(t*3.14159265);
		VERTEX+=webbing.xyz*centre*centre;
		VERTEX+=vec3(.39,-.19,1.)*webbing.w*centre*sin(weight*6.2831853);
	}
	if(kind>=10.5 && kind<14.5) VERTEX.y+=seating[int(round(kind))-11];
	if(sacking>1.5){
		// [FICTIONAL] Packed individually along a deformed bank. Ease down
		// into the previous course as the next bag arrives.
		float t=work-INSTANCE_CUSTOM.x;
		if(t<=0.) VERTEX=vec3(0.);
		else {
			float lift=1.-smoothstep(0.,.034,t);
			VERTEX.y+=lift*(.13+.16*INSTANCE_CUSTOM.y);
			VERTEX.z*=1.-.074*lift;
		}
	}
	if(UV2.y < 1.99){
		float t=work-UV2.x;
		float away=UV2.y-work;
		if(t<0.||away<0.) VERTEX=vec3(0.);
		else if(handoff>=0. && abs(handoff-UV2.x)<=.0001){
			// The underside stops at the impact. Spread the loose fill
			// across the row and recover more slowly than the fall.
			VERTEX.y+=press.x-press.y*(VERTEX.y-press.z);
			VERTEX.z+=press.y*(VERTEX.z-press.w);
			NORMAL=normalize(NORMAL/vec3(1.,1.-press.y,1.+press.y));
		}
		else{
			float drop=handoff>=-1. ? .038 : .21;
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
	bool steel=layer==0 || layer==15 || (layer>=11 && layer<=14);
	vec3 p=local*(fabric ? 3.62 : (layer==5 || layer==8 ? 4.83 : 2.34));
	vec4 tex;
	if(sacking>.5){
		vec3 fibre_uv=local/.274;
		tex=texture(hessian,fibre_uv.zy)*w.x+texture(hessian,fibre_uv.xz)*w.y+texture(hessian,fibre_uv.xy)*w.z;
	}else if(fabric||layer==4){
		tex=texture(weave,p.zy)*w.x+texture(weave,p.xz)*w.y+texture(weave,p.xy)*w.z;
	}else if(layer==10){
		// The longitudinal figure follows the ash handle into the eye.
		float crosscut=dot(local.xz,vec2(.821,.571))+.0018*sin(26.*local.y);
		vec2 grain_uv=vec2(local.y*1.72,crosscut*3.48)+vec2(.417,.463);
		vec3 wood=texture(timber,vec3(grain_uv,6.)).rgb;
		vec3 height=texture(rings,vec3(grain_uv,6.)).rgb;
		float stain=dot(wood,vec3(.27,.65,.08))*3.36;
		tex=vec4(height.rg,height.b,clamp(stain,.29,1.63));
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
	// Bias-cut cloth and binding share the local repeat. Broad folds still
	// come from the drape and the larger scanned canvas.
	if (fabric && -VERTEX.z<9. && layer!=7 && sacking<.5) {
		vec3 q=local/.084;
		vec4 stitch=texture(thread,q.zy)*w.x+texture(thread,q.xz)*w.y+texture(thread,q.xy)*w.z;
		float detail=1.-smoothstep(4.,9.,-VERTEX.z);
		tex.rg+=detail*.69*(stitch.rg-.5);
		tone*=1.+detail*.67*(stitch.b-.51);
	}
	float variation=tex.b-.487;
	float water=wetness*(.46+max(0.,axis.y)*.53);
	float wear=fabric||layer==4 ? .49 : tex.a;
	float grain=clamp(.976+variation*.51+.48*(wear-.49),.54,1.48);
	if(layer==2) grain=clamp(.43+tex.a,.28,1.54);
	ALBEDO=tone*grain*(1.-water*.22);
	METALLIC=steel?.51:.035;
	ROUGHNESS=clamp((steel?.435:(fabric?.86:.68))-.39*water+variation*.23,.16,.94);
	if(sacking>.5) {
		ALBEDO*=vec3(1.22,1.04,.87)*clamp(1.+1.07*variation,.49,1.63);
		BACKLIGHT=ALBEDO*.094;
		ROUGHNESS=clamp(.352+.796*tex.a-.31*water,.257,.976);
		METALLIC=0.;
	}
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
		float hand=1.-smoothstep(.073,.114,abs(local.y+.011));
		float growth=local.x*1105.+local.z*523.+2.3*sin(28.*local.y+local.z*84.);
		float stripe=sin(growth)+.37*sin(growth*1.91);
		float fade=1.-smoothstep(1.51,4.97,fwidth(growth));
		float aged=.188*hand+.39*smoothstep(.158,.215,local.y);
		ALBEDO=tone*(.342+.74*tex.a+.082*stripe*fade)*(1.-aged-.19*water);
		ALBEDO=mix(ALBEDO,vec3(.082,.044,.018),.31*aged);
		SPECULAR=.217;
		ROUGHNESS=clamp(.63-.23*hand-.18*water+.29*variation,.22,.78);
		METALLIC=0.;
	} else if (layer==15) {
		// Tool steel. Polish on the cheek and lip breaks through the
		// darker oxide in patches, with cross hatching on the flat end.
		vec3 sample_at=local*13.4+local.yzx*7.1;
		vec4 pits=texture(enamel,sample_at.zy)*w.x+texture(enamel,sample_at.xz)*w.y+texture(enamel,sample_at.xy)*w.z;
		vec2 face=local.xy-vec2(0.,.231);
		float lip=1.-smoothstep(-.073,-.057,local.z);
		float crown=smoothstep(.232,.258,local.y);
		float end=smoothstep(.071,.083,local.z);
		float oxide=smoothstep(.374,.761,pits.b+.19*tex.a-.062)*(1.-.81*lip);
		float bright=clamp(.82*lip+.51*crown+.86*end+.41*smoothstep(.49,.83,pits.a),0.,1.);
		float cut=0.;
		if(local.z<-.07496){
			vec2 q=vec2(face.x+face.y,face.x-face.y)*319.;
			float grooves=min(abs(fract(q.x)-.5),abs(fract(q.y)-.5));
			cut=(1.-smoothstep(.018,.15,grooves))*(1.-smoothstep(.21,.72,length(fwidth(q))));
		}
		ALBEDO=mix(tone*grain*1.32,vec3(.109,.063,.027),oxide*.613);
		ALBEDO*=1.+.47*bright+.49*(pits.b-.48)-.29*cut;
		ROUGHNESS=clamp(.58+.23*oxide-.29*bright-.145*water+.33*(pits.b-.5)+.131*cut,.187,.91);
		METALLIC=.69+.16*bright-.42*oxide;
		SPECULAR=.41;
		tex.rg=mix(tex.rg,pits.rg,.71);
	}
	if(layer==16) {
		// UV2.x is the length along each seam in the original pattern.
		// Even a held shoulder keeps the same stitch spacing while turning.
		float station=UV2.x*216.;
		float visible=1.-smoothstep(.184,.63,fwidth(station));
		float dash=smoothstep(-.73,-.21,cos(6.283185*station));
		float bias=mix(.66,dash,visible);
		ALBEDO=tone*(.32+.65*bias)*(.76+.37*tex.b)*(1.-.29*water);
		METALLIC=0.;
		ROUGHNESS=.82-.24*water;
		SPECULAR=.217;
	}
	// The rings turn across faces and around pin knots. Radius is
	// continuous through the board, so corners and end cuts agree.
	vec3 fibre=vec3(0.);
	if((layer==2 || layer==10) && -VERTEX.z<8.) {
		float weight=1.-smoothstep(2.4,8.,-VERTEX.z);
		vec3 loc=layer==10 ? local.yxz*1.32 : local;
		vec2 radial=loc.yz+vec2(.081,-.103);
		float radius=length(radial);
		vec2 outward=radial/max(.001,radius);
		float section=floor((loc.x+.191)/.451);
		float seed=fract(sin(section*71.12+9.63)*941.08);
		float x=loc.x-.451*section-.097*seed-.104*loc.y;
		float z=loc.z+.047-.093*seed-.183*loc.y;
		vec2 uv=vec2(x*.72,z);
		float core=length(uv)/(.007+.011*seed);
		float knot=layer==10 ? 0. : 1.-smoothstep(.61,1.173,core);
		float bend=layer==10 ? 0. : 1.-smoothstep(.38,3.188,core);
		radius+=.0071*bend+.0016*sin(11.*loc.x+7.*loc.z);
		vec2 line=vec2(loc.x+dot(loc.yz,vec2(.357,.277)),radius);
		vec4 cut=texture(sawn,line/vec2(.397,.147));
		float torn=clamp(cut.b-.494,-.43,.4);
		float rim=smoothstep(.025,.344,1.-max(abs(axis.x),max(abs(axis.y),abs(axis.z))));
		float glaze=.075*rim+.87*torn-.33*knot-.133*bend;
		ALBEDO*=1.+weight*(layer==10 ? .61 : 1.)*glaze;
		ROUGHNESS=clamp(ROUGHNESS+weight*(.42*(cut.a-.709)-.069*knot),.219,.92);
		vec2 g=cut.rg-.5;
		fibre=vec3(g.x,outward*g.y)*1.63;
		fibre+=vec3(-uv.x,0.,-uv.y)*knot*bend*5.2;
		if(layer==10) fibre=fibre.yxz;
		fibre*=weight;
	}
	// Folded hems and twine have two visible sides. Treat the inside as
	// cloth when a crease turns back toward the eye.
	if(sacking>.5) {
		if(dot(NORMAL,VIEW)<.0) NORMAL=-NORMAL;
	} else if(!FRONT_FACING) NORMAL=-NORMAL;
	vec2 d=tex.rg-.501;
	vec3 bump=vec3(0.,d.y,d.x)*w.x+vec3(d.x,0.,d.y)*w.y+vec3(d.x,d.y,0.)*w.z;
	bump=bump*(fabric?.58:(layer==8?.427:1.03))+fibre-axis*dot(fibre,axis);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX*MODEL_MATRIX)*bump);
}
