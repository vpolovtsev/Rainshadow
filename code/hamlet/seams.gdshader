shader_type spatial;
// [FICTIONAL] Sawed board ends, exposed plaster and a chipped masonry
// core. Each joint has its real local tangent and two face owners.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, skip_vertex_transform;
#include "res://code/terrain/relief.gdshaderinc"
uniform bool detached=false;
uniform bool rest=false;
uniform float released;
uniform sampler2D centres : filter_nearest,repeat_disable;
uniform sampler2D movement : filter_linear,repeat_disable;
uniform mat4 pose;
uniform mat4 inverse_pose;
global uniform float wetness;
global uniform float field_time;
uniform sampler2DArray pigments : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray mortar : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray grit : filter_linear_mipmap, repeat_enable;
varying flat float kind;
varying flat float seed;
varying vec2 stone;
varying float contact;

float noise1(float p){return fract(sin(p)*4275.573);}

void vertex(){
	float width=length(MODEL_MATRIX[0].xyz);
	float thick=length(MODEL_MATRIX[1].xyz);
	float sign_z=INSTANCE_CUSTOM.x;
	seed=INSTANCE_CUSTOM.w;
	kind=INSTANCE_CUSTOM.z;
	if(detached) sign_z=seed>.5 ? -1. : 1.;
	float piece=UV.y;
	float roll=noise1(174.23*seed);
	float wave=37.*seed+6.1*VERTEX.x;
	if(piece<.5){
		float taper=1.-smoothstep(.51,1.,abs(2.*VERTEX.x-1.));
		float chip=.53*noise1(wave*2.14)+.47*noise1(wave*.9);
		VERTEX.x+=taper*(noise1(wave)-.5)*.162;
		if(VERTEX.z>.0){
			VERTEX.z+=-.27+taper*((chip-.3)*1.01+.27*noise1(wave+VERTEX.y));
			VERTEX.y+=.22*(noise1(wave*3.)-.56);
		}
	}else{
		float span=piece>1.5 ? 1. : .71;
		float tip=mix(.53,1.87,noise1(seed*101.69));
		bool show=width>.184 && (roll<.39 || kind==1. || kind==3.);
		if(piece>1.5) show=show && (kind==1. || roll<.23);
		VERTEX.x+=(noise1(seed*16.77)-.5)*.39;
		VERTEX.y+=(seed-.65)*.31;
		if(VERTEX.z>.3){
			VERTEX.y-=tip*tip*(.04+roll*.19);
			VERTEX.z*=tip*(.75+.25*noise1(VERTEX.x*21.+seed*47.));
			VERTEX.x+=span*(seed-.5)*.18;
		}
		if(piece>1.5 || kind==3.) kind=(roll<.09 || (detached && kind!=1.)) ? 4. : 1.;
		if(!show) VERTEX=vec3(0.);
	}
	stone=vec2(VERTEX.x*width+.28*VERTEX.z*thick,(VERTEX.y+VERTEX.z*.74)*thick)+vec2(seed*12.,roll*7.);
	contact=smoothstep(-.7,.42,VERTEX.z);
	VERTEX.z*=sign_z;
	if(!detached){
		if(field_time<INSTANCE_CUSTOM.y+.063) VERTEX=vec3(0.);
		VERTEX=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	}else{
		int id=int((seed>.5 ? INSTANCE_CUSTOM.x : INSTANCE_CUSTOM.y)+.5);
		vec3 center=texelFetch(centres,ivec2(id,0),0).xyz;
		vec2 size=vec2(textureSize(movement,0));
		float phase=rest ? 0. : clamp(50.*(field_time-released),.0,size.x-1.);
		vec2 key=vec2(phase+.5,2.*float(id)+.5)/size;
		vec4 travel=textureLod(movement,key+vec2(0.,1./size.y),0.);
		vec4 q=textureLod(movement,key,0.);
		if(travel.w<.001 || (!rest && phase<2.)){
			VERTEX=vec3(0.,0.,-1.);
		}else{
			q=dot(q,q)>.001 ? normalize(q) : vec4(0.,0.,0.,1.);
			vec3 local=(inverse_pose*MODEL_MATRIX*vec4(VERTEX,1.)).xyz-center;
			local+=2.*cross(q.xyz,cross(q.xyz,local)+q.w*local);
			bool upstairs=rest && travel.w>1.01;
			local.y*=max(.45,upstairs ? travel.w-1. : travel.w);
			if(rest && !upstairs){
				vec2 foot=(pose*vec4(center+travel.xyz,1.)).xz;
				travel.y+=relief(foot)-pose[3].y;
			}
			VERTEX=(VIEW_MATRIX*pose*vec4(center+travel.xyz+local,1.)).xyz;
		}
	}
}

void fragment(){
	vec3 n=cross(dFdx(VERTEX),dFdy(VERTEX));
	vec3 hard=n*inversesqrt(max(dot(n,n),1e-19));
	NORMAL=dot(VIEW,hard)<0. ? -hard : hard;
	float page=kind==2.?1.:2.;
	vec3 spot=vec3(stone*1.69,page);
	vec3 core=texture(mortar,spot).rgb;
	vec3 fleck=texture(grit,spot).rgb;
	vec3 base=vec3(.43,.393,.348)*clamp(dot(core,vec3(1.91,2.41,.8)),.27,1.46);
	vec3 wood=texture(pigments,vec3(stone.yx*.8,6.)).rgb;
	if(kind==2.) base=base*vec3(1.34,.81,.627);
	if(kind==1.) base=(vec3(.206,.132,.08)+wood*.69)*(.68+.43*seed);
	if(kind==4.) base=(.087+.33*fleck.r)*vec3(.62,.38,.29);
	ALBEDO=base*(.41+.292*contact)*(.746+.25*seed)*(1.-.32*wetness);
	ROUGHNESS=clamp(.61+.33*fleck.b-.236*wetness,.29,.968);
	METALLIC=kind==4.?.26:.0;
	AO=.43+.47*contact;
}
