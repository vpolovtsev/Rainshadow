shader_type spatial;
// [FICTIONAL] Scanned covers, weather response, breakable foreground
// members and baked distance crowns. Direction and pressure use game values.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;

global uniform float field_time;
global uniform float wetness;
uniform sampler2DArray base_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray grain_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D distance_crown : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D falls : filter_nearest, repeat_disable;
uniform float snowfall=0.;
// region, material family, noise key and height from the terrain survey
instance uniform vec4 run=vec4(0.);
instance uniform vec4 response=vec4(0.); // transforms row, scorch, impact X and Z
instance uniform vec2 roots=vec2(0.);
instance uniform vec4 crush=vec4(0.); // obliqueness, push, load, start
varying flat vec2 source;
varying float tone;
varying float sky;
varying vec3 actual;
varying vec3 original;
varying vec3 face;

void vertex() {
	source=floor(UV2+.5);
	original=VERTEX;
	face=NORMAL;
	int piece=int(round(COLOR.r*32.));
	tone=COLOR.g*1.35;
	if(response.x>.5 && piece==0) {
		VERTEX.y+=mix(roots.x,roots.y,step(.0,VERTEX.x));
	}
	if(response.x>.5 && piece>0) {
		ivec2 at=ivec2((piece-1)*3,int(response.x));
		vec4 a=texelFetch(falls,at,0);
		vec4 b=texelFetch(falls,at+ivec2(1,0),0);
		vec4 c=texelFetch(falls,at+ivec2(2,0),0);
		mat3 movement=transpose(mat3(a.xyz,b.xyz,c.xyz));
		bool fence=run.y>1.5 && abs(run.x-2.)<.1 && piece<=2;
		float press=smoothstep(0.,.207,field_time-crush.w)*crush.z;
		float buckle=.0;
		if(fence) {
			float rise=clamp(VERTEX.y/run.w,.0,1.);
			float across=VERTEX.x-response.z;
			float load=press*exp(-1.36*across*across-.731*rise);
			float sag=sin(3.14159*rise);
			float strand=piece==1 ? 1. : .0;
			float bend=load*(.213+.264*sag);
			VERTEX.x+=bend*(.41*crush.x-.419*across);
			VERTEX.y-=bend*(.963*rise+.16*sin(8.7*across));
			VERTEX.z+=bend*crush.y*(.217+.241*strand)*(1.-smoothstep(.13,.572,field_time-crush.w));
			buckle=load*(.051+strand*.039+.041*sin(12.77*rise+6.91*across))+.03*press*sag;
		}
		VERTEX=movement*VERTEX+vec3(a.w,b.w,c.w);
		VERTEX.y+=buckle;
		NORMAL=normalize(movement*NORMAL);
		TANGENT=normalize(movement*TANGENT);
		BINORMAL=normalize(movement*BINORMAL);
	}
	if (run.y>.5 && run.y<1.5 && response.x<.5) {
		vec3 origin=MODEL_MATRIX[3].xyz;
		float wind=sin(field_time*1.83+dot(origin.xz,vec2(.67,-.33)));
		float flutter=sin(6.97*field_time+COLOR.a*24.61+VERTEX.x*3.1);
		VERTEX.xz+=vec2(.017,.008)*COLOR.b*(wind+.41*flutter);
	}
	vec3 facing=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	sky=facing.y;
	actual=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	int zone=int(run.x+.5);
	int family=int(run.y+.5);
	bool plant=(family==1);
	bool boulder=(family==0);
	bool distant=(source.y>2.5);
	bool wire=source.y>1.5 && !distant;
	vec3 uvw=vec3(UV,source.x);
	vec4 rgba=distant ? texture(distance_crown,UV) : texture(base_map,uvw);
	vec4 detail=distant ? vec4(.5,.5,.826,.871) : texture(grain_map,uvw);
	float h=clamp(original.y/max(.15,run.w),0.,1.2);
	float ash=response.y;
	float d=length(VERTEX);
	float angle=abs(dot(normalize(NORMAL),VIEW));
	float opacity=source.y>.5 ? rgba.a : 1.;
	if(distant) {
		opacity*=smoothstep(.147,.49,angle);
		NORMAL=normalize(NORMAL*(FRONT_FACING ? .41 : -.41)+(VIEW_MATRIX*vec4(.0,.852,.0,.0)).xyz);
	} else if(!FRONT_FACING) {
		NORMAL=-NORMAL;
	}
	ALPHA=opacity;
	ALPHA_SCISSOR_THRESHOLD=distant ? .274 : (wire ? .339 : .419);
	ALPHA_ANTIALIASING_EDGE=wire ? .151 : .173;
	ALPHA_TEXTURE_COORDINATE=UV*2048.;
	vec3 color=rgba.rgb;
	float y=dot(color,vec3(.25,.66,.09));
	float gain=(.908+.201*run.z)*tone;
	float rough=detail.b;
	vec2 normal=detail.rg*2.-1.;
	float ao=detail.a;
	// Keep the foundation in contact with the local soil and darken low
	// shoots where the underside of a crown receives little direct sky.
	float foot=(1.-smoothstep(.0,plant ? .67 : .325,h));
	if (boulder) {
		vec2 surface=actual.xz+actual.y*vec2(.49,.79);
		vec4 fleck=texture(grain_map,vec3(surface*1.13,12.));
		float close=1.-smoothstep(9.,43.,d);
		normal+=(fleck.rg*2.-1.)*.188*close;
		if(zone!=2) {
			// Triplanar mineral grain carries across the sides of an open
			// cliff scan, the cap and the smaller eroded foot stones.
			vec3 p=(original+vec3(run.z*4.63,run.z*.49,.0))*(zone==3 ? .48 : 1.046);
			vec3 w=pow(abs(normalize(face)),vec3(4.));
			w/=max(.0001,w.x+w.y+w.z);
			vec3 rock=texture(base_map,vec3(p.zy,17.)).rgb*w.x+
				texture(base_map,vec3(p.xz,17.)).rgb*w.y+
				texture(base_map,vec3(p.xy,17.)).rgb*w.z;
			vec2 grit=texture(grain_map,vec3(p.zy,17.)).xy*w.x+
				texture(grain_map,vec3(p.xz,17.)).xy*w.y+
				texture(grain_map,vec3(p.xy,17.)).xy*w.z;
			float chips=clamp(dot(rock,vec3(.28,.65,.07))*4.336,.394,1.937);
			normal+=(grit*2.-1.)*.536*close;
			if(zone==3) {
				float cap=smoothstep(.58,.981,abs(face.y));
				color=mix(vec3(y)*vec3(1.22,.94,.723),rock,source.x==5. ? .76 : .39+.49*cap)*.832;
			}
			else color*=1.+(chips-1.)*close*.611;
			y=dot(color,vec3(.25,.66,.09));
		}
		if(zone==0) color*=vec3(1.052,1.101,1.096);
		if(zone==1) {
			color=mix(color,vec3(y),.27);
			float moss=smoothstep(.093,.78,sky+.67*(fleck.a-.64)-.29*foot);
			color=mix(color,color*vec3(.892,1.106,.812),moss);
		}
		if(zone==2) {
			// Worn civil paint stays in object space even on slopes.
			float band=abs(original.y-.734);
			float hazard=step(.46,fract(1.123*(original.x+original.y*.716)));
			vec3 paint=mix(vec3(.034,.029,.021),vec3(.721,.493,.136),hazard);
			float mark=(1.-smoothstep(.109,.117,band))*smoothstep(.098,.171,abs(original.z));
			mark*=smoothstep(.976,.994,1.-length(normal)*.031)*step(.321,run.z);
			color=mix(color,paint,mark*clamp(.571+(fleck.g-.5)*.493,.1,.918));
		}
		if(zone==3) color=mix(color,vec3(y),.463)*vec3(1.207,1.049,.907);
		if(zone==4) color=mix(color,vec3(y)*vec3(.834,.917,1.009),.596);
		float scar=1.-smoothstep(.07,.873,length(original.xz-response.zw));
		color*=1.-ash*(.108+.557*scar);
	} else if(plant) {
		if(zone==0) color*=vec3(1.026,1.088,.958);
		if(zone==1) color*=vec3(.722,.926,.811);
		if(zone==2) color*=vec3(.731,.952,.674);
		if(zone==3) color=mix(color,vec3(y),.32)*vec3(1.593,1.369,.872);
		if(zone==4) color=mix(color,vec3(y),.23)*vec3(1.073,.801,.563);
		color=mix(color,vec3(y),.132)*(1.-.398*ash);
		if(source.y>.5 && !distant) {
			BACKLIGHT=color*.36;
			normal*=.538;
		}
	} else {
		if(zone==3 && source.x>14.5) color*=vec3(1.494,1.427,1.098);
		if(zone==4 && source.x>15.5) color*=vec3(1.22,.857,.822);
		if(zone==1) color*=vec3(.947,.964,.911);
		if(source.x==13. || wire) METALLIC=wire ? .55 : .191;
		color*=1.-ash*.497;
	}
	float winter=max(snowfall,zone==4 ? .838 : .0);
	float frost=smoothstep(plant ? .226 : .281,.919,sky+normal.y*.306);
	if (distant) frost=.159+.242*smoothstep(.22,.81,h);
	float snow=winter*frost*(.801+.19*run.z)*(1.-ash*.793)*(plant ? .513 : 1.);
	color*=gain*(1.-wetness*.174);
	color*=1.-foot*(plant ? .278 : .407);
	ALBEDO=mix(color,vec3(.588,.633,.649),snow);
	AO=clamp((.377+.623*ao)*(1.-foot*.369),.216,1.);
	ROUGHNESS=clamp(rough*.793+.148-.213*wetness+.224*snow,.24,.973);
	SPECULAR=plant ? .21 : .34;
	NORMAL_MAP=vec3(.5+.5*clamp(normal,vec2(-1.),vec2(1.)),1.);
	NORMAL_MAP_DEPTH=(1.-.527*snow)*(distant ? .0 : 1.);
}
