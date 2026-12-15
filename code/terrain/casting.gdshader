shader_type spatial;
// [FICTIONAL] Low glints on the upper bevels, pitted castings, salt,
// wet concrete and dark fractured sides. Keep textures on moving chunks.
render_mode diffuse_burley, specular_schlick_ggx;
global uniform float wetness;
uniform sampler2DArray pigment : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray deposits : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D granules : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray fracture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray broken : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool winter=false;
varying vec2 surface;
varying vec4 grain;
varying float exposed;
varying float rise;
varying flat int stock;

void vertex(){
	grain=INSTANCE_CUSTOM;
	stock=int(UV2.x+.5);
	if(stock>=6 && grain.w>.001) VERTEX=vec3(.0);
	exposed=clamp((MODEL_NORMAL_MATRIX*NORMAL).y,.0,1.);
	surface=UV+grain.yz*4.5;
	if(grain.w>.001) {
		float width=length(MODEL_MATRIX[0].xyz);
		vec3 p=VERTEX*vec3(width,1.,1.);
		vec2 axis=vec2(NORMAL.x/width,NORMAL.z);
		vec2 coord=p.xz;
		if(abs(NORMAL.y)<.72) coord=vec2(dot(p.xz,normalize(vec2(-axis.y,axis.x))),p.y);
		surface=coord+grain.yz*4.5;
	}
	rise=VERTEX.y;
}

void fragment(){
	float damp=max(wetness,grain.w*.09);
	vec4 sand=texture(granules,surface/1.87);
	vec3 layer;
	float rough;
	float metal=.0;
	float light=.0;
	float bump=.0;
	if(stock==6){
		vec3 gravel=texture(deposits,vec3(surface*1.691,7.)).rgb;
		float bits=smoothstep(.451,.931,sand.a);
		layer=(gravel*(.081+.142*bits)+vec3(.008))*(.64+.737*sand.b);
		rough=.566+.204*bits;
		bump=.739;
	} else if(stock==3 || stock==7){
		layer=vec3(.003,.003,.0035);
		rough=.939;
	} else if(stock==0 || stock>=4){
		vec3 grit=texture(pigment,vec3(surface*.71,4.)).rgb;
		vec3 fine=texture(relief,vec3(surface*.71,4.)).rgb;
		float grey=dot(grit,vec3(.26,.59,.15));
		float white=clamp(.177+1.35*grey+.194*sand.b+.091*grain.z,.186,.86);
		float dark=smoothstep(.631,.94,sand.a+.54*grain.z-.22);
		float splinter=stock==4?1.:.0;
		float pores=smoothstep(.414,.874,sand.a+1.71*abs(fine.g-.5));
		vec3 lime=stock==5?vec3(.232,.227,.209):vec3(.23,.221,.202);
		layer=mix(lime,vec3(.267,.232,.193),splinter);
		layer*=white*(.77+grain.x*.343)*(.632+.703*sand.b-.27*pores);
		layer*=1.-.311*dark-.34*grain.w;
		layer*=vec3(1.,.91,.78)+grain.y*vec3(.0,.133,.323);
		layer*=.51+.49*smoothstep(-.119,-.009,rise);
		layer=mix(layer,vec3(.029,.016,.007),.28*dark*damp);
		rough=.842+.052*grain.y-.221*damp;
		bump=.509+.811*splinter;
	} else {
		vec3 scale=texture(pigment,vec3(surface*2.23,5.)).rgb;
		float polish=stock==2?1.:.0;
		float rust=smoothstep(.539,.761,.146+.561*sand.a+.386*grain.y-.413*scale.r-.147*polish+.181*grain.w);
		layer=mix(vec3(.028,.026,.024),vec3(.092,.088,.078),polish*.76+grain.z*.21);
		layer*=.254+scale.r*1.84;
		layer=mix(layer,vec3(.092,.041,.018)*(.371+.846*sand.a),rust*.834);
		layer*=.489+.866*sand.b;
		metal=.653+.267*polish-.468*rust;
		rough=.519+.252*rust-.198*polish-.138*damp;
		bump=.238+.444*rust;
		light=.213;
	}
	if(grain.w>.0 && stock!=3){
		// Aggregate in the broken edge. Use a true face projection
		// and rotate its texture basis with the falling concrete.
		vec2 uv=surface*1.664+grain.yy;
		float coarse=stock==4?1.:.0;
		vec3 address=vec3(uv,3.);
		vec3 pieces=texture(fracture,address).rgb;
		vec3 tint=texture(fracture,vec3(surface*.598,4.)).rgb;
		vec4 relief2=texture(broken,address);
		vec4 clumps=texture(granules,surface*.374+grain.z*.31);
		float channel=smoothstep(.004,.119,-rise);
		float stain=.229*channel+.142*(1.-exposed)+.497*clumps.a+.22*sand.a-.091*grain.x;
		float dirt=smoothstep(.37,.746,stain+.218*(1.-relief2.a))*grain.w;
		vec3 lightstone=vec3(dot(pieces,vec3(.237,.649,.114)));
		vec3 cement=mix(lightstone,pieces,.47)*(.74+.42*grain.z);
		tint=mix(vec3(dot(tint,vec3(.26,.6,.14))),tint,.44);
		vec3 chalk=mix(cement*1.073,tint,.176)*(.57+.58*sand.b+.091*grain.y);
		if(stock==0 || stock==4 || stock==5) {
			layer=mix(layer,cement,.209)*(.759+.062*grain.x);
			layer*=.83+.53*tint;
			layer=mix(layer, chalk,coarse*.973);
		}
		vec3 mud=pieces*vec3(.351,.257,.205)*(.38+.87*clumps.b);
		layer=mix(layer,mud,clamp(.218*grain.w+.79*dirt,.0,.966));
		metal*=1.-dirt;
		rough=mix(rough,.279+.69*relief2.b,.27+.57*coarse);
		bump+=dirt*.228;
		vec3 x=dFdx(VERTEX);
		vec3 y=dFdy(VERTEX);
		vec2 u=dFdx(uv);
		vec2 v=dFdy(uv);
		float side=sign(u.x*v.y-u.y*v.x);
		vec3 tangent=x*v.y-y*u.y;
		vec3 across=y*u.x-x*v.x;
		tangent*=side*inversesqrt(max(dot(tangent,tangent),1.e-18));
		across*=side*inversesqrt(max(dot(across,across),1.e-18));
		vec2 grit=relief2.rg*2.-1.;
		NORMAL=normalize(NORMAL+(tangent*grit.x+across*grit.y)*(.19+.69*coarse+.226*dirt));
	}
	if(winter && stock!=3 && stock!=7){
		float frost=exposed*smoothstep(.32,.689,sand.a+.298*grain.x-.097);
		layer=mix(layer,vec3(.675,.707,.721),frost*.819);
		metal*=1.-frost;
		rough=mix(rough,.89,frost);
	}
	vec3 drift=mat3(VIEW_MATRIX)*vec3(sand.r-.5,.0,sand.g-.5);
	NORMAL=normalize(NORMAL+(drift-dot(drift,NORMAL)*NORMAL)*bump);
	ALBEDO=layer*UV2.y*(1.-.339*damp);
	AO=UV2.y;
	METALLIC=metal;
	ROUGHNESS=clamp(rough,.111,.98);
	SPECULAR=.232+light;
}
