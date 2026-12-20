shader_type spatial;
// [FICTIONAL] Small chips and crushed bedding. The field stores the old and
// new support height and the actual first contact time in three 65x53 strips.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://code/terrain/relief.gdshaderinc"
global uniform float field_time;
global uniform float wetness;
uniform sampler2D landing : filter_nearest, repeat_disable;
uniform sampler2DArray rubble_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rubble_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 extent;
uniform float snow;
uniform float wood;
varying float load_depth;
varying vec3 local_point;
varying flat vec2 piece;
varying vec2 pattern;

vec2 sample_layer(ivec2 cell) {
	float before=texelFetch(landing,cell,0).r;
	float after=texelFetch(landing,cell+ivec2(0,53),0).r;
	float dt=field_time-texelFetch(landing,cell+ivec2(0,106),0).r;
	return vec2(mix(before,after,smoothstep(-.052,.136,dt)),
		max(.0,after-before)*smoothstep(-.046,.053,dt)*(1.-smoothstep(.056,.48,dt)));
}

void vertex() {
	vec2 at=UV*vec2(64.,52.);
	ivec2 a=min(ivec2(floor(at)),ivec2(63,51));
	vec2 f=at-vec2(a);
	vec2 depth=mix(mix(sample_layer(a),sample_layer(a+ivec2(1,0)),f.x),
		mix(sample_layer(a+ivec2(0,1)),sample_layer(a+ivec2(1,1)),f.x),f.y);
	piece=UV2;
	vec2 center=(UV-.5)*2.*extent;
	vec3 offset=VERTEX-vec3((UV.x-.5)*24.,0.,(UV.y-.5)*24.);
	bool chip=piece.x>.5;
	vec2 phase=fract(MODEL_MATRIX[3].xz*vec2(.193,.581));
	pattern=center*vec2(.537,.527)+phase;
	float crag=textureLod(rubble_detail,vec3(pattern*.91,1.),2.).a;
	float blend=smoothstep(.017,.157,depth.x);
	// The sampled tread height touches the tops of the large plates. Keep
	// fines below those faces and let the high crests show through.
	float veins=textureLod(rubble_detail,vec3(pattern*.32,0.),2.).a;
	float fill=depth.x*(.133+.365*crag+.26*veins)+(.122*crag-.058)*blend;
	if(chip) {
		float phase_angle=TAU*(phase.x+piece.y*.736);
		float co=cos(phase_angle),si=sin(phase_angle);
		offset.xz=mat2(vec2(co,si),vec2(-si,co))*offset.xz;
		offset*=blend;
		offset.y+=(.049+.027*piece.y)*blend+min(.34,depth.y)*(.19+.57*piece.y);
	}
	VERTEX.xz=center+offset.xz;
	vec2 earth=(MODEL_MATRIX*vec4(VERTEX.x,0.,VERTEX.z,1.)).xz;
	VERTEX.y=fill+offset.y-.105*(1.-blend)+(relief(earth)-MODEL_MATRIX[3].y);
	load_depth=depth.x;
	local_point=VERTEX;
}

void fragment(){
	vec3 dp=dFdx(VERTEX),dq=dFdy(VERTEX);
	vec3 n=cross(dp,dq);
	n*=inversesqrt(max(dot(n,n),1.e-20));
	if(dot(n,VIEW)<0.) n=-n;
	vec3 plane=(INV_VIEW_MATRIX*vec4(n,0.)).xyz;
	bool chip=piece.x>.5;
	vec2 grain=pattern;
	if(chip){
		vec3 q=abs(plane);
		grain=local_point.xz;
		if(q.y<max(q.x,q.z)) grain=q.x>q.z ? local_point.zy : local_point.xy;
		grain=vec2(piece.y,1.-piece.y)+grain*vec2(.60,.79);
	}
	vec2 face=mat2(vec2(.787,.479),vec2(-.479,.787))*grain;
	vec4 fill=texture(rubble_color,vec3(grain,0.));
	vec4 marks=texture(rubble_detail,vec3(grain,0.));
	vec4 coarse=texture(rubble_color,vec3(face,1.));
	vec4 stone=texture(rubble_detail,vec3(face,1.));
	float exposed=smoothstep(.028,.32,load_depth);
	float mix_ratio=chip?.348:smoothstep(.085,.54,stone.w-.23*marks.w)*mix(.23,.77,exposed);
	vec4 sample_color=mix(fill,coarse,mix_ratio);
	vec4 surface=mix(marks,stone,mix_ratio);
	vec3 base=sample_color.rgb*vec3(.971,.993,1.044);
	if(chip) {
		float variance=mix(.56,1.39,fract(piece.y*81.44));
		if(piece.x>3.5) base*=vec3(.244,.17,.14);
		else if(piece.x>2.5) base*=vec3(.643,.461,.308);
		else if(piece.x>1.5) base*=mix(vec3(.795,.357,.233),vec3(.82,.74,.69),wood);
		base*=variance;
	}
	vec2 a=dFdx(grain),b=dFdy(grain);
	if(load_depth<.032+.114*marks.w) discard;
	vec3 u=b.y*dp-a.y*dq,v=dq*a.x-dp*b.x;
	float side=sign(a.x*b.y-b.x*a.y);
	u*=side*inversesqrt(max(dot(u,u),1.e-19));
	v*=side*inversesqrt(max(dot(v,v),1.e-19));
	NORMAL=normalize(n+1.41*((surface.r-.5)*u+(.5-surface.g)*v));
	float dust=clamp(plane.y*.724+.21,0.,1.);
	float occlusion=mix(.21,.88,sample_color.a)*mix(.47,1.,exposed);
	base*=chip ? .88 : mix(.216,.52,marks.w)*mix(.61,1.,stone.w);
	float frost=snow*dust*smoothstep(.18,.631,surface.a)*.16;
	float damp=wetness*(.45+.5*dust);
	ALBEDO=mix(base,vec3(.51,.548,.58),frost)*(.75+.25*occlusion)*(1.-damp*.33);
	AO=occlusion;
	METALLIC=piece.x>3.5?.56:.01;
	ROUGHNESS=clamp(.22+.76*surface.b-.41*damp,.25,.97);
}
