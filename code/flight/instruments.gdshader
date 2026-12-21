shader_type spatial;
// [FICTIONAL] Illuminated instrument artwork. It follows the displayed
// attitude and the same paused clock as the crew. No flight model inputs.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D consoles : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform vec3 aviation_pose : instance_index(6) = vec3(0.);
global uniform float field_time;
#include "res://code/flight/kneel.gdshaderinc"
#include "res://code/aftermath.gdshaderinc"

void vertex(){
	rest_point=VERTEX;
	rest_axis=NORMAL;
	VERTEX=compact_airframe(buckle(VERTEX));
}

float ink(float d,float edge,float feather){
	return 1.-smoothstep(max(0.,edge-feather*.5),edge+feather*.5,d);
}

void fragment(){
	vec3 art=texture(consoles,UV).rgb;
	vec2 grid=UV*vec2(8.,5.);
	float pixel=max(.002,length(fwidth(grid)));
	float power=(1.-smoothstep(.73,.973,loss))*smoothstep(.02,.361,aviation_pose.z);
	float ambient=.062;
	float gloss=.327;
	vec3 light=art*vec3(.76,.85,.72);
	if(grid.y>3.){
		vec2 q=fract((grid-vec2(0.,3.))*.5)-.5;
		if(grid.x<2.){
			vec2 v=vec2(sin(aviation_pose.y),cos(aviation_pose.y));
			float row=dot(q,v)-.542*aviation_pose.x;
			vec3 sky=vec3(.021,.128,.223);
			vec3 earth=vec3(.132,.069,.021);
			float mask=(1.-smoothstep(.304,.316,length(q)));
			light+=mask*mix(sky,earth,smoothstep(-pixel,pixel,row));
			light+=mask*ink(abs(row),.002,pixel)*vec3(.51,.65,.47);
			float wing=length(vec2(max(abs(q.x)-.088,0.),q.y));
			light+=ink(wing,.004,pixel)*step(.029,abs(q.x))*vec3(.91,.512,.046);
		}
		float scan=.049*cos(217.*q.y+field_time*4.)*(1.-smoothstep(.002,.026,pixel));
		light*=vec3(.921,1.119,.972)*(.921+scan);
		ambient=.008;
		gloss=.227;
	} else if(grid.y>2.){
		// Photo strips have their own switches above the card.
		light=vec3(0.);
		ambient=.74;
		gloss=.564;
	} else {
		// One row uses original hand-painted dials with a lit needle.
		vec2 v=fract(grid)-.5;
		if(grid.y>1.){
			float n=floor(grid.x);
			float angle=1.17*sin(n*4.113+.313)+.957*(aviation_pose.z-1.);
			angle+=.06*sin(field_time*2.53+n)+.963*aviation_pose.x+.62*aviation_pose.y;
			vec2 dir=vec2(sin(angle),-cos(angle));
			float d=length(v-dir*clamp(dot(v,dir),.031,.345));
			light+=vec3(.813,.48,.217)*ink(d,.009,pixel);
		}
		float falloff=1.-smoothstep(.29,.433,length(v));
		light*=vec3(.369,.417,.276)*(.57+.46*falloff);
		ambient=.341;
	}
	ROUGHNESS=gloss;
	SPECULAR=.294;
	METALLIC=.061;
	ALBEDO=art*ambient;
	EMISSION=light*power;
	float coat=.0;
	weather_damage(rest_point,gloss,false,ALBEDO,ROUGHNESS,METALLIC,coat);
}
