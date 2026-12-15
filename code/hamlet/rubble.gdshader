shader_type spatial;
// [FICTIONAL] Pre-settled, terrain-following fragments. Changes to the
// shared impact surface keep affecting an old pile, including under rain.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://code/terrain/relief.gdshaderinc"
global uniform float field_time;
global uniform float wetness;
uniform sampler2DArray pigments : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray surface_detail : filter_linear_mipmap, repeat_enable;
uniform bool frost;
instance uniform float deposited=-10.;
instance uniform float buried=10000000.;
instance uniform bool parked=false;
varying flat float layer;
varying vec3 tone;
varying float exposure;

void vertex(){
	layer=mod(UV2.x,16.);
	tone=COLOR.rgb*COLOR.rgb;
	vec2 foot=mix(VERTEX.xz,CUSTOM0.xy,CUSTOM0.w);
	float height=VERTEX.y;
	if(parked){
		// An empty roadside car settles low with a buckled roof and dull glass.
		foot=VERTEX.xz*.73;
		float fold=sin(VERTEX.x*4.2+VERTEX.z)*sin(VERTEX.z*5.7);
		float pressure=smoothstep(.421,1.47,height);
		height-=.129+pressure*(.217+.182*fold);
		VERTEX.x+=pressure*fold*.138;
		tone*=.189+.133*max(0.,fold);
	}else{
		float stamp=smoothstep(0.,.266,field_time-deposited-.121-CUSTOM0.z);
		height-=1.94*(1.-stamp+smoothstep(.22,.71,field_time-buried));
	}
	vec2 world=(MODEL_MATRIX*vec4(foot.x,0.,foot.y,1.)).xz;
	VERTEX.y=height+(relief(world)-MODEL_MATRIX[3].y)/max(.025,length(MODEL_MATRIX[1].xyz));
	exposure=(MODEL_NORMAL_MATRIX*NORMAL).y;
}

void fragment(){
	vec3 p=vec3(UV,layer);
	vec3 base=texture(pigments,p).rgb*tone;
	vec3 surface=texture(surface_detail,p).rgb;
	vec3 dp=dFdx(VERTEX),dq=dFdy(VERTEX);
	vec2 du=dFdx(UV),dv=dFdy(UV);
	vec3 a=dp*dv.y-dq*du.y,b=dq*du.x-dp*dv.x;
	float s=sign(du.x*dv.y-dv.x*du.y);
	a*=s*inversesqrt(max(dot(a,a),1e-19));
	b*=s*inversesqrt(max(dot(b,b),1e-19));
	NORMAL=normalize(NORMAL+(a*(surface.r-.5)+b*(surface.g-.5))*1.35);
	float sky=smoothstep(.04,.90,exposure);
	float damp=wetness*(.42+.53*sky);
	if(parked&&layer==12.) base=vec3(.029,.035,.038);
	if(frost) base=mix(base,vec3(.607,.619,.633),sky*.43);
	ALBEDO=base*(1.-damp*.34);
	METALLIC=(layer==3.||layer==5.) ? .193 : .01;
	ROUGHNESS=clamp(.41+.535*surface.b-damp*.38,.214,.96);
	AO=.64+.36*sky;
}
