shader_type spatial;
// [FICTIONAL] Worn cast metal, rubber and padding on visual attachments.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float enclosed=0.;
uniform float pivot=0.;
global uniform float wetness;
#include "res://code/flight/kneel.gdshaderinc"
#include "res://code/aftermath.gdshaderinc"
varying float upward;

void vertex(){
	rest_point=VERTEX;
	rest_axis=NORMAL;
	upward=(MODEL_NORMAL_MATRIX*NORMAL).y;
	if(pivot<.5){
		VERTEX=compact_airframe(buckle(VERTEX));
	}
}

void fragment(){
	vec3 fine=texture(wear_fields,UV*1.987).rgb;
	vec3 broad=texture(wear_fields,UV*.247+.324).rgb;
	float bare=smoothstep(.057,.337,COLOR.g);
	float stain=.17*(.5-fine.r)+.33*(.5-broad.g);
	float rain=(1.-enclosed)*wetness*clamp(.52+.413*upward+.411*stain,.08,1.);
	float patina=smoothstep(.432,.776,broad.b*.724+.376*fine.g);
	vec3 dust=vec3(.067,.048,.024)*patina*(1.-enclosed)*(.35+.167*upward);
	ALBEDO=COLOR.rgb*(.904+stain-.13*rain-.082*enclosed)+dust;
	ROUGHNESS=clamp(.634-.26*bare+.114*stain+.061*enclosed-.243*rain,.211,.862);
	METALLIC=.076+.503*bare;
	SPECULAR=.314+.062*bare;
	CLEARCOAT=rain*.447;
	CLEARCOAT_ROUGHNESS=.276;
	if(pivot<.5){
		weather_damage(rest_point,fine.g,false,ALBEDO,ROUGHNESS,METALLIC,CLEARCOAT);
	}
}
