shader_type spatial;
// [FICTIONAL] Reheat, reflected light on the liner and hot alloy colours.
// The engine profile is a visual fit to the model in its bind coordinates.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec4 tube;
uniform float lip_radius;
instance uniform float dry_heat : instance_index(7) = 0.0;
#include "res://code/flight/kneel.gdshaderinc"
#include "res://code/aftermath.gdshaderinc"
varying vec2 polar;

void vertex(){
	rest_point=VERTEX;
	rest_axis=NORMAL;
	VERTEX=compact_airframe(buckle(VERTEX));
	polar=vec2(abs(rest_point.x)-tube.x,rest_point.y-tube.y)/lip_radius;
}

void fragment(){
	vec3 fine=texture(wear_fields,UV*2.78).rgb;
	vec3 broad=texture(wear_fields,UV*.411).rgb;
	float radius=length(polar);
	float axial=(rest_point.z-tube.z)/(tube.w-tube.z);
	float exterior=smoothstep(.698,.895,radius);
	float shade=mix(.061,.431,smoothstep(.352,1.,axial));
	float lip=mix(shade,1.,exterior);
	float burn=smoothstep(.25,.879,axial+.066*(broad.r-.5));
	float line=sin(107.*axial+1.177*sign(polar.x)+.324*fine.g);
	float polished=.513*broad.g+.397*fine.r+.055*line;
	vec3 patina=mix(vec3(.951,.796,.637),vec3(.61,.719,.838),burn);
	ALBEDO=COLOR.rgb*mix(vec3(.89),patina,.652)*(.43+.483*polished)*lip;
	AO=.331+.669*lip;
	AO_LIGHT_AFFECT=.443;
	ROUGHNESS=clamp(.548-.245*polished+.091*burn+.09*(1.-exterior),.193,.65);
	METALLIC=.651+.127*polished;
	SPECULAR=.327;
	CLEARCOAT=.021;
	CLEARCOAT_ROUGHNESS=.33;
	weather_damage(rest_point,fine.g,false,ALBEDO,ROUGHNESS,METALLIC,CLEARCOAT);
	float throat=(1.-smoothstep(.699,.767,radius))*smoothstep(.069,.154,axial);
	float fuel=smoothstep(.763,.998,dry_heat);
	float backing=1.-smoothstep(.259,.989,axial);
	float reflection=(1.-exterior)*smoothstep(.383,.865,axial);
	float core=(.094*dry_heat*dry_heat+2.67*fuel)*backing;
	float ripple=sin(19.*radius+.89*fine.g+.24*line);
	float spoke=cos(16.*atan(polar.y,abs(polar.x)+.0001));
	core*=.692+.351*ripple+.125*spoke+.131*broad.r;
	EMISSION=(vec3(1.,.329,.082)*core+vec3(.264,.135,.077)*fuel*reflection)
		*(throat+.23*reflection)*(.867+.207*fine.r+.086*line);
}
