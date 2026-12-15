shader_type spatial;
// [FICTIONAL] Pre-settled, terrain-following fragments. Changes to the
// shared impact surface keep affecting an old pile, including under rain.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://code/terrain/relief.gdshaderinc"
global uniform float field_time;
global uniform float wetness;
uniform sampler2DArray pigments : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray surface_detail : filter_linear_mipmap, repeat_enable;
// Same five CC0 surveys as the broken wall faces in mortar.gdshader.
uniform sampler2DArray mortar : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray grit : filter_linear_mipmap, repeat_enable;
uniform bool frost;
instance uniform float deposited=-10.;
instance uniform float buried=10000000.;
varying flat float layer;
varying flat int kind;
varying vec3 tone;
varying float exposure;

void vertex(){
	layer=mod(UV2.x,16.);
	kind=int(UV2.y+.5);
	tone=COLOR.rgb*COLOR.rgb;
	vec2 foot=mix(VERTEX.xz,CUSTOM0.xy,CUSTOM0.w);
	float height=VERTEX.y;
	float stamp=smoothstep(0.,.266,field_time-deposited-.121-CUSTOM0.z);
	height-=1.94*(1.-stamp+smoothstep(.22,.71,field_time-buried));
	vec2 world=(MODEL_MATRIX*vec4(foot.x,0.,foot.y,1.)).xz;
	VERTEX.y=height+(relief(world)-MODEL_MATRIX[3].y)/max(.025,length(MODEL_MATRIX[1].xyz));
	exposure=(MODEL_NORMAL_MATRIX*NORMAL).y;
}

void fragment(){
	// Compute gradients before varying control flow. Keep the normal
	// frame on the same projected face as the high-frequency texture.
	vec3 dp=dFdx(VERTEX),dq=dFdy(VERTEX);
	vec2 du=dFdx(UV),dv=dFdy(UV);
	vec3 base,surface;
	if(kind==24 || kind==25 || kind>=30 || layer==7.) {
		// 24 broken concrete, 25 clay, 30 plaster, 31 fines, 32 chipped
		// edges and 33 weathered faces of large concrete panels.
		float index=kind==30 ? 1. : (kind==33 ? 4. : (kind==31 ? 3. : 2.));
		float frequency=kind==31 ? 1.095 : (kind==32 ? 3.753 : (index==2. ? 2.795 : 1.));
		vec3 q=vec3(UV*frequency,index);
		vec3 stone=textureGrad(mortar,q,du*frequency,dv*frequency).rgb;
		surface=textureGrad(grit,q,du*frequency,dv*frequency).rgb;
		float light=dot(stone,vec3(.27,.64,.09));
		float scale=index==2. ? 6.72 : (index==1. ? 3.8 : (index==3. ? 4.42 : 2.08));
		float detail=clamp(light*scale,.273,1.69);
		vec3 color=vec3(.354,.341,.329);
		if(kind==25) color=vec3(.658,.529,.407);
		else if(kind==30) color=vec3(.508,.481,.443);
		else if(kind==31) color=vec3(.368,.332,.273);
		else if(kind==32) color=vec3(.382,.343,.299);
		else if(kind==33) color=vec3(.426,.417,.382);
		else if(layer==7.) color=vec3(.333,.274,.208);
		base=tone*color*(.122+1.063*detail);
		surface.rg=.5+(surface.rg-.5)*(kind==31 ? 1.195 : 1.47);
		// Fine aggregate survives on the comparatively large faces.
		if(kind==30 || kind==33 || kind==31) {
			vec3 rock=vec3(UV*2.72,2.);
			vec3 gravel=textureGrad(mortar,rock,du*2.72,dv*2.72).rgb;
			base*=.627+.601*clamp(dot(gravel,vec3(1.84,3.24,.91)),.145,1.66);
			surface.rg+=(textureGrad(grit,rock,du*2.72,dv*2.72).rg-.5)*.81;
		}
	} else {
		vec3 p=vec3(UV,layer);
		vec3 coat=textureGrad(pigments,p,du,dv).rgb;
		surface=textureGrad(surface_detail,p,du,dv).rgb;
		base=coat*tone;
		float wear=smoothstep(.049,.546,dot(coat,vec3(.242,.668,.09)));
		if(kind==26 || kind==27) {
			vec3 dye=kind==26 ? vec3(.435,.385,.313) : vec3(.711,.621,.511);
			base=base*.58+tone*dye*(.347+.784*wear);
		} else if(kind==28) {
			base=mix(base,tone*(.186+.438*wear),.39);
		} else if(kind==29) {
			base=mix(base,tone*vec3(.44,.47,.521)*(.467+.86*wear),.286);
		}
	}
	vec3 a=dp*dv.y-dq*du.y,b=dq*du.x-dp*dv.x;
	float s=sign(du.x*dv.y-dv.x*du.y);
	a*=s*inversesqrt(max(dot(a,a),1e-19));
	b*=s*inversesqrt(max(dot(b,b),1e-19));
	NORMAL=normalize(NORMAL+(a*(surface.r-.5)+b*(surface.g-.5))*1.35);
	float sky=smoothstep(.04,.90,exposure);
	float damp=wetness*(.42+.53*sky);
	if(frost) base=mix(base,vec3(.607,.619,.633),sky*.43);
	ALBEDO=base*(1.-damp*.34);
	METALLIC=(layer==3.||layer==5.) ? .193 : .01;
	ROUGHNESS=clamp(.41+.535*surface.b-damp*.38,.214,.96);
	AO=.64+.36*sky;
}
