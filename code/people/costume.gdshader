shader_type spatial;
// [FICTIONAL] Static exterior colour, finish and webbing for the four
// costumes. Mesh slot, occlusion, texture coordinates and convex wear
// are independent. Every surface stays in the same space as the gloves.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float wetness;
uniform sampler2D dye : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D marks : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D finish : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D enamel : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D weave : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D thread : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic,repeat_enable;
instance uniform vec4 webbing=vec4(.0);
instance uniform vec3 loop_a;
instance uniform vec3 loop_b;
instance uniform vec4 shirt_x=vec4(1.,0.,0.,0.);
instance uniform vec4 shirt_y=vec4(0.,1.,0.,0.);
instance uniform vec4 shirt_z=vec4(0.,0.,1.,.265);
instance uniform vec3 cloth_tint=vec3(1.);
// [FICTIONAL] When the hands release the weight, the same loop
// endpoints and strip remain. Only the seven intermediate pins move.
instance uniform vec4 fold_a = vec4(0.);
instance uniform vec4 fold_b = vec4(0.);
instance uniform vec4 fold_c = vec4(0.);
instance uniform vec4 fold_d = vec4(0.);
instance uniform vec4 fold_e = vec4(0.);
instance uniform vec4 fold_f = vec4(0.);
instance uniform vec4 fold_g = vec4(0.);
varying vec3 local;
varying vec3 axis;
varying flat float family;

void vertex(){
	family=UV.x;
	local=VERTEX;
	axis=NORMAL;
	if(family==6.){
		// A soft sweep in the moving shirt's frame. The ends are part
		// of this mesh. The middle passes over the shoulder and vest.
		vec3 origin=vec3(shirt_x.w,shirt_y.w,shirt_z.w);
		mat3 cloth=mat3(shirt_x.xyz,shirt_y.xyz,shirt_z.xyz);
		vec3 pins[9];
		pins[0]=loop_a;
		pins[8]=loop_b;
		pins[2]=origin+cloth*vec3(.204,.319,-.092);
		pins[1]=mix(pins[0],pins[2],.54)+cloth*vec3(.006,.025,-.019+webbing.w*.61);
		pins[3]=origin+cloth*vec3(.137,.342,-.137);
		pins[4]=vec3(.045,.204,.092)+webbing.xyz;
		pins[5]=origin+cloth*vec3(.046,.186,-.266);
		pins[6]=origin+cloth*vec3(-.019+webbing.w*.5,.114,-.279-abs(webbing.w)*.29);
		pins[7]=mix(pins[6],pins[8],.52)+cloth*vec3(-.009,-.012,-.014+webbing.w*.34);
		if(fold_a.w>0.) {
			pins[1]=mix(pins[1],fold_a.xyz,fold_a.w);
			pins[2]=mix(pins[2],fold_b.xyz,fold_a.w);
			pins[3]=mix(pins[3],fold_c.xyz,fold_a.w);
			pins[4]=mix(pins[4],fold_d.xyz,fold_a.w);
			pins[5]=mix(pins[5],fold_e.xyz,fold_a.w);
			pins[6]=mix(pins[6],fold_f.xyz,fold_a.w);
			pins[7]=mix(pins[7],fold_g.xyz,fold_a.w);
		}
		float t=clamp(UV2.x,0.,1.)*8.;
		int j=min(7,int(t));
		t-=float(j);
		vec3 start=pins[j];
		vec3 end=pins[j+1];
		vec3 m0=(end-pins[max(0,j-1)])*.5;
		vec3 m1=(pins[min(8,j+2)]-start)*.5;
		vec3 k1=3.*(end-start)-2.*m0-m1;
		vec3 k2=2.*(start-end)+m0+m1;
		vec3 at=start+t*(m0+t*(k1+t*k2));
		vec3 along=normalize(m0+t*(2.*k1+3.*t*k2));
		// The outside normal rolls from the sleeve onto the shoulder
		// and around to the jacket. Using a fixed width axis would
		// twist the strip when it crossed the top of the shoulder.
		float high=smoothstep(.067,.259,UV2.x)*(1.-smoothstep(.32,.542,UV2.x));
		float arm=1.-smoothstep(.163,.317,UV2.x);
		vec3 shell=cloth*vec3(.84*arm,.12+high,-1.+high*.87);
		if(abs(dot(along,normalize(shell)))>.992) shell=abs(along.y)>.8?vec3(1.,0.,0.):vec3(0.,1.,0.);
		vec3 across=normalize(cross(along,shell));
		vec3 outwards=cross(across,along);
		VERTEX=at+across*UV2.y+outwards*UV.y;
		// Rotate the rolled selvedge with the bend.
		NORMAL=normalize(across*axis.x+outwards*axis.y);
		local=vec3(UV2.x,UV2.y,UV.y);
		axis=NORMAL;
	}
}

// Use derivatives in view space to retain the source paint field on
// mirrored UV islands. Blunt bevels without an island keep geometric light.
vec3 painted_normal(vec3 normal,vec3 dp,vec3 dq,vec2 a,vec2 b,vec2 value){
	vec3 x=cross(dq,normal);
	vec3 y=cross(normal,dp);
	vec3 t=x*a.x+y*b.x;
	vec3 s=x*a.y+y*b.y;
	float inv=inversesqrt(max(max(dot(t,t),dot(s,s)),1.e-22));
	float h=sqrt(max(.025,1.-dot(value,value)));
	return normalize(normal*h+(t*value.x+s*value.y)*inv);
}

void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec3 weight=axis*axis;
	weight*=weight;
	weight/=max(.001,dot(weight,vec3(1.)));
	int layer=int(family+.5);
	vec3 p=local*5.14;
	vec4 field=texture(enamel,p.zy)*weight.x+texture(enamel,p.xz)*weight.y+texture(enamel,p.xy)*weight.z;
	vec3 view_axis=normalize(axis);
	float water=wetness*(.359+.641*max(.0,view_axis.y));
	float exposure=layer==6?1.:clamp(UV.y,.0,1.);
	float rim=smoothstep(.08,.913,COLOR.a);
	float edge=rim*smoothstep(.256,.758,field.a);
	float fine=1.-smoothstep(3.6,13.,-VERTEX.z);
	float fleck=field.b-.49;
	vec2 bump=field.rg-.5;
	float worn=clamp(edge*(.63+.69*fleck)*smoothstep(.31,.94,exposure),.0,1.);
	vec3 ink=COLOR.rgb*COLOR.rgb;
	vec3 tone=ink*cloth_tint;
	float gloss=.58+.276*fleck-.22*water;
	float metal=.07;
	float spec=.339;
	if(layer==9){
		vec4 paint=texture(dye,UV2);
		vec4 coat=texture(finish,UV2);
		vec3 value=paint.rgb;
		float amber=smoothstep(.023,.116,value.r-value.b);
		vec2 line=vec2(local.x,.69*local.y+local.z+.005*sin(local.x*21.));
		vec4 stain=texture(grain,line/vec2(.317,.13));
		vec3 oil=mix(value,vec3(dot(value,vec3(.308,.574,.118))),.32);
		oil*=vec3(.414,.499,.565)*(.893+.846*(stain.b-.387));
		tone=mix(value*.684+.017,oil,amber)*(.71+.29*paint.a);
		tone=mix(tone,vec3(.143,.132,.117),.28*worn);
		gloss=coat.z*.688+.182-.22*water;
		metal=coat.w*.74;
		spec=.415;
		vec2 direction=vec2(1.,-1.)*(coat.xy*2.-1.);
		NORMAL=painted_normal(NORMAL,dFdx(VERTEX),dFdy(VERTEX),dFdx(UV2),dFdy(UV2),direction*.83);
		bump=mix(.173*bump,stain.rg-.5,.42*amber);
	}else if(layer==6){
		// Double-rolled selvedge with a woven tape body. Stitch
		// spacing is measured along the unbent pattern.
		vec4 fabric=texture(thread,UV2*vec2(14.37,13.62));
		float t=UV2.x*189.;
		float seam=smoothstep(.0114,.012,abs(UV2.y))*(1.-smoothstep(.0129,.0133,abs(UV2.y)));
		float dash=smoothstep(-.612,.42,cos(t*6.283185));
		float trim=step(.51,COLOR.a);
		tone*=1.+(fabric.b-.51)*.69;
		tone+=vec3(.162,.144,.112)*fine*dash*seam*(1.-smoothstep(.14,.54,fwidth(t)));
		bump=fabric.rg-.5;
		metal=trim*.61;
		gloss=.862-.217*water-.45*trim;
		spec=.173+.218*trim;
		RIM=.129*(1.-trim);
		RIM_TINT=.81;
	}else if(layer==3){
		vec2 line=vec2(local.x,.72*local.y+local.z+.006*sin(local.x*23.4));
		vec4 wood=texture(grain,line/vec2(.344,.116));
		tone=clamp(tone+vec3(.025,.011,.003),vec3(.0),vec3(1.));
		tone*=1.+.92*(wood.b-.493)+.52*fleck;
		tone+=vec3(.126,.075,.021)*worn;
		gloss=.568-.21*water+.38*(wood.a-.71)-.12*worn;
		bump=mix(bump,wood.rg-.5,.79);
		spec=.287;
	}else{
		// Local paint variation stays anchored when the pose changes.
		vec3 small=local*vec3(23.,26.,23.);
		vec4 pebble=texture(weave,small.zy)*weight.x+texture(weave,small.xz)*weight.y+texture(weave,small.xy)*weight.z;
		float dull=float(layer>0);
		tone+=vec3(.009,.009,.01)*(.534+.566*field.a);
		float polish=clamp(worn*1.123+.084*smoothstep(.38,.72,field.a+fleck*.36),0.,1.);
		vec3 under=mix(vec3(.254,.235,.198),vec3(.084,.067,.048),dull);
		tone=mix(tone,under,polish*.73);
		metal=mix(.699,.058,dull)+.22*polish;
		gloss+=.146*dull-.176*polish-.084;
		spec=mix(.442,.257,dull);
		bump=mix(bump,pebble.rg-.5,fine*(.16+.47*dull));
		tone*=1.+fine*(pebble.b-.5)*(.39+dull*.28);
	}
	if(layer!=6 && layer!=9){
		// Project a single shared paint sheet on both broad faces.
		// The original bevel normals survive at grazing angles.
		vec4 press=texture(marks,UV2);
		float face=smoothstep(.236,.776,abs(view_axis.z));
		vec2 shift=(press.rg*2.-1.)*face;
		NORMAL=painted_normal(NORMAL,dFdx(VERTEX),dFdy(VERTEX),dFdx(UV2),dFdy(UV2),shift);
		float burnish=(press.b-.502)*face;
		tone*=1.+1.94*min(0.,burnish);
		float rubbed=smoothstep(.016,.281,burnish)*(.51+.55*field.a);
		tone+=max(0.,burnish)*vec3(.151,.141,.119)+vec3(.109,.099,.095)*rubbed;
		gloss-=burnish*.67;
		metal+=.205*rubbed;
		float paint=face*press.a;
		tone=mix(tone,vec3(.461,.427,.317),paint);
		metal*=1.-paint;
	}
	float deposit=(1.-smoothstep(.38,.853,exposure))*(.332+.641*field.a);
	ALBEDO=tone*(.938+fleck*.48+.126*field.a)*(.58+.42*exposure)*(1.-.194*water);
	ALBEDO+=vec3(.026,.021,.012)*deposit;
	ROUGHNESS=clamp(gloss+.196*deposit,.183,.96);
	SPECULAR=spec;
	METALLIC=clamp(metal-.256*deposit,.0,1.);
	AO=.373+.627*exposure;
	AO_LIGHT_AFFECT=.35;
	vec3 g=vec3(0.,bump.y,bump.x)*weight.x+vec3(bump.x,.0,bump.y)*weight.y+vec3(bump.x,bump.y,.0)*weight.z;
	g-=view_axis*dot(g,view_axis);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX*MODEL_MATRIX)*g*(.49+.368*fine));
}
