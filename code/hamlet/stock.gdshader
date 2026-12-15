shader_type spatial;
// [FICTIONAL] Surface response of the garden and service-yard meshes.
// UV2 selects the same scan index as wall.gdshaderinc and a local recipe.
// The soft shapes keep their attachment points when the field clock holds.
global uniform float field_time;
global uniform float wetness;
uniform sampler2DArray pigments : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2DArray fibre : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bark : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2DArray ageing : filter_linear_mipmap,repeat_enable;
uniform bool frost;
instance uniform float patina=1.;
instance uniform float powder=0.;
varying flat int tag;
varying vec3 tint;
varying vec3 resting;
varying float upward;

void vertex(){
	tag=int(UV2.y+.5);
	tint=COLOR.rgb*COLOR.rgb;
	resting=VERTEX;
	float t=field_time;
	float phase=dot(MODEL_MATRIX[3].xz,vec2(.294,.318));
	float gust=sin(t*1.12+phase)+.36*sin(t*2.79-phase*.79);
	if(powder<=0. && tag==7) {
		float a=5.17*UV.x-2.1*t+1.41*UV.y+phase;
		float b=14.2*UV.x-4.77*t+.67*phase-2.74*UV.y;
		float fixed_end=sin(3.141593*UV.x);
		float gain=.036+.014*gust;
		float height=gain*fixed_end*(sin(a)+.362*sin(b));
		VERTEX.y+=height;
		VERTEX.z+=.011*gust*fixed_end*sin(a);
		vec2 tilt=vec2(1.25*cos(a)+1.24*cos(b),1.68*cos(a)-1.18*cos(b));
		NORMAL.xz+=sign(NORMAL.y)*gain*fixed_end*tilt*vec2(1.,-1.);
		NORMAL=normalize(NORMAL);
	} else if(powder<=0. && tag==3) {
		float curl=sin(3.66*t+phase+7.89*VERTEX.x-3.9*VERTEX.z);
		VERTEX.xz+=vec2(.017*(.66*gust+.46*curl),.006*curl)*UV.y*UV.y;
		VERTEX.y+=.006*UV.y*curl;
	}
	upward=(MODEL_NORMAL_MATRIX*NORMAL).y;
}

void fragment(){
	vec3 dp=dFdx(VERTEX),dq=dFdy(VERTEX);
	if(tag==7 && powder>0.){
		vec3 fold=cross(dp,dq);
		if(dot(fold,fold)>1e-21) NORMAL=normalize(fold)*sign(dot(fold,VIEW));
	}
	vec2 du=dFdx(UV),dv=dFdy(UV);
	float handed=sign(du.x*dv.y-dv.x*du.y);
	vec3 t=dp*dv.y-dq*du.y, v=dq*du.x-dp*dv.x;
	t*=handed*inversesqrt(max(dot(t,t),1e-20));
	v*=handed*inversesqrt(max(dot(v,v),1e-20));
	vec2 plane=mix(resting.xy+vec2(resting.z*.84,0.),resting.xz,abs(upward));
	vec4 stain=texture(ageing,vec3(plane*.35+patina,0.));
	vec3 albedo=tint;
	float spec=.32;
	float metallic=0.;
	float rough=.77;
	float occlusion=1.;
	vec2 bump=vec2(0.);
	if(tag==1){
		vec4 rind=textureGrad(bark,UV,du,dv);
		bump=(rind.xy-.5)*1.958;
		albedo*=(.17+1.51*rind.b)*(.48+.83*rind.a);
		rough=.861;
		occlusion=.55+.45*rind.a;
	} else if(tag>=2 && tag<=7){
		float slot=tag==2?0.:(tag==3?5.:(tag==7?3.:(tag==6?4.:float(tag-3))));
		vec2 scale=tag==7?vec2(3.8,1.):vec2(1.);
		vec4 stock=textureGrad(fibre,vec3(UV*scale,slot),du*scale,dv*scale);
		bump=(stock.xy-.5)*(tag==3?1.11:1.72);
		rough=stock.a;
		occlusion=.59+.41*smoothstep(.04,.49,stock.b);
		albedo*=.172+1.58*stock.b;
		if(tag==2){
			float r=length(UV-.5);
			float band=smoothstep(.316,.395,r+.012*stain.r);
			float cracks=smoothstep(.03,.256,.497-stock.b);
			albedo=tint*mix(vec3(.82,.658,.492),vec3(1.03,1.14,1.277),band);
			albedo*=clamp(.34+1.169*stock.b-.762*cracks,.076,1.518);
		} else if(tag==7){
			float dist=min(UV.y,1.-UV.y);
			float weave=1.-smoothstep(.005,.011,abs(dist-.064));
			float band=1.-smoothstep(.025,.032,abs(dist-.112));
			albedo=mix(albedo,albedo*vec3(.77,.279,.179),max(weave,band));
		} else if(tag==3){
			spec=.224;
			albedo*=vec3(.839,.917,.692)*(.871+.418*UV.y);
			BACKLIGHT=albedo*vec3(.28,.38,.177);
		} else if(tag==6){
			spec=.39;
			albedo*=vec3(.778,.812,.825)*(.847+.282*stain.g);
		} else if(tag==4 || tag==5){
			albedo*=vec3(.77,.748,.693)*clamp(stock.b*1.728-.078,.124,1.39);
			if(tag==5) albedo*=vec3(.738,.624,.571);
			spec=.151;
		}
	} else {
		vec3 address=vec3(UV,UV2.x);
		vec3 skin=textureGrad(pigments,address,du,dv).rgb;
		vec3 map=textureGrad(relief,address,du,dv).rgb;
		bump=(map.xy-.5)*1.47;
		rough=map.b;
		if(tag==9 || tag==10){
			// Enamel chipped down to the underlying sheet at exposed returns.
			float aging=smoothstep(.683,.958,stain.r+.35*(stain.b-.46)+.24*(1.-patina));
			albedo*=.68+.392*stain.g+.49*skin.r;
			if(tag==9){
				metallic=UV2.x==5.?.338:.058;
				rough=.465+.163*stain.b;
				albedo=mix(albedo,skin*vec3(.81,.66,.48),aging*.77);
			} else rough=.667;
			bump*=.372;
		} else if(tag==8){
			float stripe=sin(UV.y*174.+stain.g*3.);
			bump*=.51;
			float salt=smoothstep(.412,.872,.39*stain.b+.281*stain.g+.615*skin.g);
			albedo*=.51+.623*skin+.048*stripe+.284*stain.g;
			albedo=mix(albedo,vec3(.413,.294,.218),salt*.392);
			rough=.61+.13*stain.r;
		} else if(tag==11){
			albedo*=vec3(.19,.153,.127)+skin*1.478;
			rough=.787;
		} else albedo*=skin;
	}
	float powdering=smoothstep(.02,.621,stain.r)*powder;
	albedo=mix(albedo,vec3(.088,.072,.053),powdering);
	if(frost && upward>.245){
		float snow=smoothstep(.24,.94,upward)*smoothstep(.127,.797,.46*stain.a+.53*stain.g+.143);
		albedo=mix(albedo,vec3(.647,.699,.749),snow);
		rough=mix(rough,.771,snow);
		metallic*=1.-snow;
	}
	float rain=wetness*(.321+.43*max(upward,0.)+.18*stain.b);
	NORMAL=normalize(NORMAL+t*bump.x+v*bump.y);
	ALBEDO=albedo*patina*(1.-.226*rain)*(.857+.24*stain.r);
	ROUGHNESS=clamp(rough*(1.-rain*.52),.174,.954);
	METALLIC=metallic;
	SPECULAR=spec;
	AO=occlusion;
}
