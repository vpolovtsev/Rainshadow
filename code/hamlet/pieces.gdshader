shader_type spatial;
// [FICTIONAL] Rigid pieces turn on the field clock, then rest on the grade.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://code/terrain/relief.gdshaderinc"
#include "res://code/hamlet/glass.gdshaderinc"
#include "res://code/hamlet/district.gdshaderinc"
#include "res://code/hamlet/furnish.gdshaderinc"
global uniform float field_time;
global uniform float wetness;
uniform sampler2DArray pigments : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray dust_survey : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray dust_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool physical=false;
uniform bool resting=false;
uniform bool revetment=false;
uniform sampler2D movement : filter_linear, repeat_disable;
instance uniform float released=0.;
instance uniform int part=0;
instance uniform float completion=1.;
instance uniform float opening=-1.;
instance uniform float entry=0.;
instance uniform vec2 pivot=vec2(0.);
instance uniform vec4 banner : source_color = vec4(.3,.39,.45,1.);
instance uniform float burned=.33;
instance uniform float variant=0.;
varying flat float layer;
varying flat int group;
varying vec3 finish;
varying float grime;
varying vec2 worn;
varying float abrasion;

vec3 spin(vec4 q,vec3 p){
	return p+2.*cross(q.xyz,cross(q.xyz,p)+q.w*p);
}

void vertex(){
	// Keep the scanned dust in the original face coordinates as it rolls.
	vec3 axis=abs(NORMAL);
	worn=axis.y>=max(axis.x,axis.z) ? VERTEX.xz : (axis.x>axis.z ? VERTEX.zy : VERTEX.xy);
	worn=worn*.527+fract(CUSTOM0.xz*.375);
	sash=floor(CUSTOM1*255.+.5);
	address=glass_address(MODEL_MATRIX[3].xz);
	layer=mod(UV2.x,16.);
	group=int(UV2.y+.5);
	bool front=UV2.x>=16.||group==12;
	bool omit=(part==1&&!front)||(part==2&&front)||completion+.002<COLOR.a;
	// Exposed core and broken rafters exist only on a previously opened shell.
	if(group==26&&part!=2) omit=true;
	if(group==7&&(completion<.126||completion>=.947)) omit=true;
	finish=COLOR.rgb*COLOR.rgb;
	if(group==4||group==12) finish*=banner.rgb;
	if(group==3&&VERTEX.y<.44){
		float slide=.16+.77*max(smoothstep(.18,.98,opening),entry);
		VERTEX.y+=3.35*slide;
		if(layer==10.) UV.y-=1.675*slide;
	}
	if(group==9||group==10){
		float angle=max(smoothstep(.65,.96,opening)*1.22,entry*1.48);
		mat2 rot=mat2(vec2(cos(angle),-sin(angle)),vec2(sin(angle),cos(angle)));
		VERTEX.xz=pivot+rot*(VERTEX.xz-pivot);
		NORMAL.xz=rot*NORMAL.xz;
	}
	float columns=float(textureSize(movement,0).x);
	float rows=float(textureSize(movement,0).y);
	float elapsed=resting?4.:clamp(field_time-released,0.,(columns-1.)*.02);
	// [FICTIONAL] An impact owns its motion image. Every custom ID
	// addresses the two rows for this exact piece, including the last
	// pair. The legacy fallback still accepts the old demonstration strip.
	float row=CUSTOM0.w;
	row=physical ? CUSTOM2.x : (floor(row/32.)*32.+mod(row+variant,32.));
	vec2 base=vec2((resting?.5:50.*elapsed+.5)/columns,(2.*row+.5)/rows);
	vec4 travel=textureLod(movement,base+vec2(0.,1./rows),0.);
	vec4 q=textureLod(movement,base,0.);
	q=dot(q,q)>.001 ? normalize(q) : vec4(0.,0.,0.,1.);
	vec3 relative=spin(q,VERTEX-CUSTOM0.xyz);
	NORMAL=spin(q,NORMAL);
	if(physical){
		bool upstairs=resting && travel.w>1.01;
		float thickness=max(.45,upstairs ? travel.w-1. : travel.w);
		relative.y*=thickness;
		NORMAL=normalize(vec3(NORMAL.x,NORMAL.y/thickness,NORMAL.z));
		if(resting && !upstairs && travel.w>.001 && !omit){
			vec2 world=(MODEL_MATRIX*vec4(CUSTOM0.xyz+travel.xyz,1.)).xz;
			travel.y+=relief(world)-MODEL_MATRIX[3].y;
		}
	}
	VERTEX=CUSTOM0.xyz+travel.xyz+relative;
	grime=clamp(.076+burned*.24+min(1.6,elapsed)*.195+.16*fract(row*.618),.0,.82);
	float weight=travel.w>1.01 ? travel.w-1. : travel.w;
	abrasion=physical ? smoothstep(.001,.416,elapsed)*(.31+.69*(1.-smoothstep(.49,1.,weight))) : .0;
	if(omit||travel.w<=.001) VERTEX=vec3(0.);
}

void fragment(){
	vec2 phase=fract(MODEL_MATRIX[3].xz*vec2(.3177,.7381));
	float choice=fract(phase.x+phase.y*1.893);
	int district=district_slot(group,layer,choice);
	vec3 stock=texture(pigments,vec3(UV,layer)).rgb;
	vec3 base=stock*finish;
	if (district>=0) {
		float repeat_rate=district==1 ? 1.54 : (district==6 ? 1.19 : .95);
		vec2 st=(UV+vec2(phase.x,0.))*repeat_rate;
		vec3 tile=texture(district_faces,vec3(st,float(district))).rgb;
		base=tile*mix(vec3(1.),finish,.43)*(group>=64 ? vec3(.75,.84,.91) : district_tint(district,choice));
	}
	bool pane=group==1||group==6||group==10||group==15||group==16;
	vec2 du=dFdx(UV), dv=dFdy(UV);
	if(group>=27 && group<=31){
		base=bay_finish(group,layer,UV,abs(du)+abs(dv),finish,stock);
	}
	if(pane) {
		base=vec3(.073,.107,.138);
		if(sash.x>.5 && layer==12.) {
			vec4 loss=broken_glass(fract(UV*vec2(4.,2.)),du,dv,burned,sash,address);
			if(loss.x>.52) discard;
			base*=1.-.89*loss.y;
			EMISSION=vec3(.69,.86,1.)*loss.z*.37;
		}
	}
	if(!FRONT_FACING){
		NORMAL=-NORMAL;
		base*=vec3(.58,.53,.46);
	}
	base*=mix(vec3(.976),vec3(.229,.202,.174),grime);
	vec4 grit=texture(dust_survey,vec3(worn,0.));
	vec4 surface=texture(dust_relief,vec3(worn,0.));
	vec2 u=dFdx(worn),v=dFdy(worn);
	vec3 p=dFdx(VERTEX),q=dFdy(VERTEX);
	vec3 x=p*v.y-q*u.y,y=q*u.x-p*v.x;
	float side=sign(u.x*v.y-u.y*v.x);
	x*=side*inversesqrt(max(1.e-19,dot(x,x)));
	y*=side*inversesqrt(max(1.e-19,dot(y,y)));
	float facing=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).y;
	float fall=clamp(facing*.81+.26,.0,1.);
	float scuff=abrasion*(pane?.16:.74)*(.26+.74*fall)*smoothstep(.043,.67,surface.w+.14);
	// [FICTIONAL] Earth stains the broken boards. Keep the sawn grain
	// visible even when a plank lands face down in the dirt.
	if(revetment) scuff*=.39;
	base=mix(base,grit.rgb*(revetment?vec3(.348,.168,.074):vec3(.644,.657,.673)),scuff);
	NORMAL=normalize(NORMAL+(x*(surface.r-.5)+y*(.5-surface.g))*scuff*2.);
	AO=mix(1.,.49+.51*grit.a,scuff);
	ALBEDO=base*(1.-.19*wetness);
	ROUGHNESS=clamp((pane?.218:.74)+.174*grime-.29*wetness,.16,.98);
	METALLIC=(layer==3.||layer==5.||layer==10.) ? .19 : .018;
}
