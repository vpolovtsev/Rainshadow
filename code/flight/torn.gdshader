shader_type spatial;
// [FICTIONAL] Visible interiors of the torn wings and aft compartment.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://code/flight/kneel.gdshaderinc"
#include "res://code/aftermath.gdshaderinc"
uniform vec3 joint_mask=vec3(1.,0.,0.);
instance uniform vec3 exposed : instance_index(7) = vec3(0.);

void vertex(){
	rest_point=VERTEX;
	rest_axis=NORMAL;
	VERTEX=compact_airframe(buckle(VERTEX));
}

void fragment(){
	if(dot(joint_mask,exposed)<.5) discard;
	vec3 grain=texture(wear_fields,UV*.897).rgb;
	float gleam=smoothstep(.027,.196,COLOR.r);
	float rub=clamp(.77+grain.r*.51+grain.b*.25,.49,1.62);
	ALBEDO=COLOR.rgb*rub*mix(vec3(.49,.452,.429),vec3(.95,.981,1.07),gleam);
	METALLIC=.257+.516*gleam;
	SPECULAR=.29+.23*gleam;
	ROUGHNESS=clamp(.854-.402*gleam+(grain.g-.47)*.25,.27,.968);
}
