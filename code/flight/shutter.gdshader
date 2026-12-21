shader_type spatial;
// [FICTIONAL] Finite exposure on an articulated, closed blade section.
render_mode cull_back, depth_prepass_alpha, diffuse_burley, specular_schlick_ggx;
#include "res://code/flight/cone.gdshaderinc"
uniform sampler2D wear_fields : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float variant=0.;
uniform vec3 enamel=vec3(.046,.048,.044);
global uniform float wetness;
instance uniform float exposure : instance_index(1) = 0.;
varying vec3 footprint;
varying vec3 axis_view;

void vertex(){
	footprint=section(VERTEX,NORMAL,UV,UV2,exposure,1.);
	axis_view=normalize(mat3(MODELVIEW_MATRIX)*vec3(0.,1.,0.));
}

float coverage(float d,float width,float travel){
	float overlap=min(2.*min(width,travel),width+travel-d);
	return clamp(overlap/max(.00001,2.*travel),0.,1.);
}

void fragment(){
	float r=UV.x;
	float lip=UV.y;
	float d=abs(footprint.x);
	float half_width=footprint.y;
	float open=footprint.z;
	float pixel=clamp(fwidth(footprint.x)*.426,.0001,.317*half_width);
	float wide=coverage(d,half_width,max(open,pixel));
	float centre=coverage(d,half_width,max(.47*open,pixel));
	float blur=smoothstep(.014,.368,open/half_width);
	float frequency=smoothstep(.031,.412,abs(dot(axis_view,VIEW)));
	// At grazing incidence the opaque vertical return remains visible
	// below the ribbon. Never erase the hard silhouette at zero speed.
	float wing=mix(wide,centre,.153);
	float thin=clamp(half_width/(half_width+open),.128,1.);
	ALPHA=mix(1.,mix(thin,wing,frequency),blur);
	vec2 surface=vec2(r*radius*.452,UV.y*half_width*.452);
	vec3 grit=texture(wear_fields,surface).rgb;
	float band=smoothstep(.092,.108,r)-smoothstep(.132,.138,r);
	float root=1.-smoothstep(.118,.219,r);
	float nick=smoothstep(.69,.981,-lip+.103*(grit.b-.5));
	float erosion=nick*(.48+.459*grit.g);
	float flank=abs(dot(axis_view,NORMAL));
	vec3 worn=vec3(.246,.227,.191);
	vec3 shade=enamel*(.734+.261*grit.g+.329*grit.b);
	shade=mix(shade,worn,erosion*(1.-blur*.861));
	shade=mix(shade,vec3(.091,.093,.081),root*.76);
	shade+=band*vec3(.028,.023,.017);
	float cap=smoothstep(.964,.968,r)-smoothstep(.987,.991,r);
	float stripe=smoothstep(.921,.925,r)-smoothstep(.939,.943,r);
	vec3 tip=vec3(.687,.433,.081);
	if(variant<.5){
		tip=mix(vec3(.116,.111,.096),vec3(.292,.277,.228),tail);
	} else if(variant<1.5){
		cap=max(cap,stripe*tail);
	} else if(variant<2.5 && tail>.5){
		cap=max(cap,stripe);
		tip=vec3(.61,.185,.101);
	} else if(variant>2.5 && tail>.5){
		cap=max(cap,stripe);
	}
	shade=mix(shade,tip,cap*(.96-.147*grit.b));
	float seam=1.-smoothstep(.0,.009,abs(r-.923));
	shade*=1.-.331*seam;
	float rain=wetness*(.62+.27*grit.g);
	ALBEDO=shade*(.721-.188*rain)*(.807+.193*flank);
	SPECULAR=.183+.041*erosion;
	ROUGHNESS=.771-.126*erosion+.072*(grit.r-.5)-.212*rain;
	METALLIC=.034+.177*erosion;
}
