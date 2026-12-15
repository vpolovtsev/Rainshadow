shader_type spatial;
// [FICTIONAL] Stone and cut foliage follow the street mesh, including its
// rigid movement. Sampling uses the same canopy atlas as the field.
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx,alpha_to_coverage;
global uniform float wetness;
global uniform float field_time;
uniform sampler2D canopy : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D micro : filter_linear_mipmap_anisotropic;
uniform sampler2D groves : source_color,filter_linear_mipmap_anisotropic;
uniform bool frost;
varying float upper;
varying float tint;

void vertex(){
	float luck=INSTANCE_CUSTOM.x;
	tint=.84+luck*.29;
	if(UV2.x<8.){
		float flex=smoothstep(.35,.95,UV2.y);
		float gust=.79*sin(field_time*1.46+luck*17.)+.21*sin(5.1*field_time+VERTEX.x*12.);
		VERTEX.xz+=vec2(.016,.011)*gust*flex;
	}
	upper=clamp((MODEL_NORMAL_MATRIX*NORMAL).y,0.,1.);
}

void fragment(){
	bool proxy=UV2.x<0.;
	bool rock=UV2.x>8.;
	vec4 scan;
	float gloss=.76;
	if(proxy){
		scan=texture(groves,UV,-.42);
		float rim=abs(dot(normalize(cross(dFdx(VERTEX),dFdy(VERTEX))),VIEW));
		scan.a*=smoothstep(.07,.34,rim);
	}else{
		float slot=round(UV2.x);
		vec2 tile=vec2(mod(slot,4.),floor(slot/4.));
		vec2 at=(tile+fract(UV))*.25;
		vec2 dx=dFdx(UV)*.25;
		vec2 dy=dFdy(UV)*.25;
		scan=textureGrad(canopy,at,dx,dy);
		vec3 detail=textureGrad(micro,at,dx,dy).rgb;
		NORMAL_MAP=vec3(detail.rg,1.);
		NORMAL_MAP_DEPTH=rock?.9:.49;
		gloss=detail.b;
	}
	if(!FRONT_FACING) NORMAL=-NORMAL;
	ALPHA=scan.a;
	ALPHA_SCISSOR_THRESHOLD=proxy?.34:.44;
	ALPHA_ANTIALIASING_EDGE=.17;
	ALPHA_TEXTURE_COORDINATE=UV*(proxy?4096.:1024.);
	vec3 tone=scan.rgb*tint*(.52+.48*COLOR.r);
	tone*=rock?vec3(1.05,1.,.96):vec3(.81,.91,.75);
	if(frost) tone=mix(tone,vec3(.52,.58,.61),.67*smoothstep(.46,.93,upper));
	ALBEDO=tone*(1.-.22*wetness);
	ROUGHNESS=clamp(gloss*.8+.14-.29*wetness,.28,.97);
	AO=.62+.38*COLOR.r;
	SPECULAR=rock?.29:.18;
	BACKLIGHT=rock?vec3(0.):.12*tone;
}

