shader_type canvas_item;
// [FICTIONAL] Relief chart. Only the field's original contours, public
// streets and surface survey go into this layer. No runtime deformation,
// placed structures, observers or ownership can appear on the base print.
render_mode unshaded;
#include "res://code/terrain/relief.gdshaderinc"

uniform sampler2D survey : filter_linear_mipmap, repeat_enable;
uniform sampler2D groves : filter_linear, repeat_disable;
uniform float canopy_width;
uniform sampler2D territory : filter_linear, repeat_disable;
uniform float line_width;
uniform float extent;
uniform float scale_px;

float elevation(vec2 p){
	return textureLod(rs_elevation,rs_map(p),0.).r*rs_grade;
}

// Colors in the canvas transfer space. Compress clutter under the pips.
vec3 palette(float height, vec4 crop, vec4 aerial){
	float mode=.64*crop.r+.36*aerial.a;
	float ridge=smoothstep(-5.,6.,height+.91*mode);
	vec3 low=vec3(.245,.356,.288);
	vec3 high=vec3(.556,.551,.373);
	if(rs_region==1){
		low=vec3(.133,.282,.248);
		high=vec3(.455,.538,.416);
	}else if(rs_region==2){
		low=vec3(.274,.369,.385);
		high=vec3(.572,.583,.552);
	}else if(rs_region==3){
		low=vec3(.446,.359,.281);
		high=vec3(.738,.62,.453);
	}else if(rs_region==4){
		low=vec3(.342,.454,.531);
		high=vec3(.727,.781,.766);
	}
	vec3 land=mix(low,high,ridge);
	if(rs_region==0){
		land=mix(land,vec3(.628,.548,.337),crop.g*.67);
		land*=.90+.14*crop.b;
	}
	return land*(.74+.29*mode+.24*aerial.g);
}

// Smooth the sampled edge across adjacent cells without changing the match
// mask. The central weight preserves a one-cell connector. The second
// channel belongs exclusively to the income report's disconnected claims.
vec3 front(vec3 stock, vec2 uv){
	vec2 pitch=1./vec2(textureSize(territory,0));
	vec2 edges=texture(territory,uv).rg*.48;
	for(int i=0;i<4;i++){
		vec2 d=vec2(float((i%2)*2-1),float((i/2)*2-1))*.81;
		vec2 side=i<2 ? vec2(d.x,0.) : vec2(0.,d.x);
		edges+=texture(territory,uv+pitch*side).rg*.106;
		edges+=texture(territory,uv+pitch*d).rg*.024;
	}
	float d=edges.x-.46;
	float slope=max(.002,length(vec2(dFdx(d),dFdy(d))));
	float edge=abs(d)/slope;
	float rim=1.-smoothstep(.78*line_width,1.38*line_width+.5,edge);
	float glow=1.-smoothstep(.0,4.5*line_width+.5,edge);
	float hold=smoothstep(-.18,.12,d);
	stock=mix(stock,vec3(.184,.689,.547),.347*hold);
	stock=mix(stock,vec3(.113,.557,.425),.431*glow);
	stock=mix(stock,vec3(.54,.984,.765),rim*.965);
	float hatch=smoothstep(.16,.31,abs(fract((uv.x-uv.y)*29.)-.5));
	return mix(stock,vec3(.99,.632,.273),(.58+.39*hatch)*smoothstep(.22,.53,edges.y));
}

void fragment(){
	vec2 p=(UV*2.-1.)*extent;
	vec2 uv=rs_map(p);
	vec4 plots=textureLod(rs_cover,uv,0.);
	vec4 air=textureLod(survey,uv,clamp(log2(scale_px)+.54,.5,3.8));
	vec2 step_xy=vec2(max(2.84,scale_px*1.36),.0);
	vec2 plus=vec2(elevation(p+step_xy.xy),elevation(p+step_xy.yx));
	vec2 minus=vec2(elevation(p-step_xy.xy),elevation(p-step_xy.yx));
	float h=elevation(p)*.4+dot(plus+minus,vec2(.15));
	vec2 slope=(plus-minus)*.5/step_xy.x;
	float sun=dot(normalize(vec3(-slope*3.8,1.)),vec3(-.536,-.652,.536));
	vec3 land=palette(h,plots,air)*(.757+.391*sun);
	// Fade the minor contours when the ground pitch exceeds their spacing.
	float isoline=abs(fract(h*.386+.5)-.5)*2.59;
	float ink=max(.016,scale_px*length(slope));
	float contour=(1.-smoothstep(.027,.034+ink*.87,isoline))*(1.-smoothstep(.48,1.18,ink));
	land=mix(land,vec3(.09,.136,.147),contour*.325);
	// Canopy emulsion printed only from planting-time cover.
	float crown=texture(groves,p/max(canopy_width,1.)+.5).r;
	float low=texture(groves,(p-vec2(2.7,3.1))/max(canopy_width,1.)+.5).r;
	vec3 wood=rs_region==4 ? vec3(.274,.39,.396) : vec3(.087,.23,.182);
	land=mix(land,wood,.693*crown)*(.97-.29*low+.21*crown);
	vec4 paths=rs_routes(p,rs_bounds(p));
	float aa=max(.64,scale_px*.701);
	vec2 d=paths.xy-vec2(max(3.5,scale_px*.82),max(2.4,scale_px*.573));
	float outer=1.-smoothstep(-aa,aa,min(d.x,d.y)-.79*aa);
	land=mix(land,land*.45,outer);
	land=mix(land,vec3(.676,.59,.427),1.-smoothstep(-aa,aa,d.y));
	land=mix(land,vec3(.906,.852,.688),1.-smoothstep(-aa,aa,d.x));
	vec2 frame=abs(UV*2.-1.);
	land*=1.-.187*smoothstep(.813,1.05,max(frame.x,frame.y));
	COLOR=vec4(front(land,UV),1.);
}
