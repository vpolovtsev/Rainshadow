// [FICTIONAL] Each layer intersects the viewing ray at a different
// height. Reconstruct form and relight the photographic fields with the
// current key. The foreground shelf can mask the sun and the upper wisps.
uniform sampler2D shelves : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wisps : filter_linear_mipmap, repeat_enable;
uniform sampler2D weather_layer : filter_linear, repeat_enable;
uniform vec4 pattern;
uniform float cloud;

vec2 dome(vec3 ray,vec2 offset,float height,vec2 scale,float turn) {
	vec2 plane=ray.xz+offset*max(ray.y,.0)/height;
	float u=atan(plane.y,plane.x+.0000001)/TAU+turn;
	float v=atan(max(.0,ray.y),length(plane)+.0000001)*(2./PI);
	return vec2(u,clamp(1.-scale.x-v*scale.y,.004,.996));
}

vec2 coat(vec3 ray,vec2 offset,float pitch,float turn,vec2 scale,bool low,float lod) {
	vec4 ink=textureLod(shelves,dome(ray,offset,pitch,scale,turn),lod);
	return low ? ink.rg : ink.ba;
}

vec3 lamp_cloud(vec2 panel,float fleck,float alignment,float power,float y,float height,float warm,float dusk,float rain,float edge_key) {
	float ridge=panel.y-.48;
	float catchlight=pow(max(.0,alignment),7.);
	float hot=smoothstep(-.089+.043*height,.191,y);
	vec3 zenith=mix(vec3(.027,.036,.063),vec3(.137,.211,.354),hot);
	vec3 face=mix(vec3(1.56,.327,.064),vec3(1.,.972,.931),smoothstep(-.036,.323,y));
	face=mix(face,vec3(.85,.867,.906),rain*.76);
	vec3 rim=mix(vec3(1.4,.326,.103),vec3(1.16,.988,.82),smoothstep(-.06,.193,y));
	float inner=max(.0,1.-1.78*abs(2.*panel.x-.85));
	float shade=clamp(.412+ridge*1.237+fleck+.176*edge_key,.013,1.41);
	float light=(power+.058*warm)*(.247+1.55*shade)*(.77+.26*catchlight);
	light*=1.-warm*(.48+.47*height)*(1.-max(edge_key,.0)*.68);
	float edge=(.034+1.13*catchlight)*inner*(.19*power+.23*warm)*max(.0,edge_key);
	vec3 result=zenith*clamp(.886+1.15*ridge+fleck,.24,1.63);
	result+=light*face+edge*rim;
	result+=vec3(.063,.038,.063)*pow(.17+.83*catchlight,1.61)*dusk;
	return max(vec3(.004),result);
}

vec3 cloud_layers(vec3 ray,vec3 eye,vec3 sun,vec3 sky,float beam,float footprint,out float clear) {
	float time=field_time;
	float power=smoothstep(-.117,.228,sun.y);
	float align=dot(sun,ray);
	float warm=smoothstep(-.087,.006,sun.y)*(1.-smoothstep(.124,.417,sun.y));
	float dusk=smoothstep(-.191,-.059,sun.y)*(1.-smoothstep(-.04,.091,sun.y));
	float near=pow(max(.0,align),5.);
	float edge=smoothstep(.0,.093,ray.y);
	float lod=max(.0,log2(footprint*713.));
	vec2 origin=eye.xz;
	float phase=pattern.x;
	vec2 wind=vec2(387.*sin(.0124*time),179.*sin(.00998*time));
	vec2 cover=vec2(.055,.914);
	float low_h=max(387.,1530.-eye.y);
	float high_h=max(746.,3260.-eye.y);
	vec2 upper_motion=origin*.947+vec2(538.*sin(.007*time+.3),-381.*cos(.0087*time-.2));
	float yaw=phase+.447+time*.000326;
	float bearing=phase*.719+.031-time*.000347;
	// A thin, high layer breaks the clear blue above either bank.
	vec2 high_uv=dome(ray,origin+wind*.47,5570.,vec2(.021,.93),.313+phase*.37-time*.000168);
	float veil=textureLod(wisps,high_uv,lod).r;
	float variation=textureLod(wisps,high_uv*vec2(1.,.834)+vec2(.328,.101),lod+.19).r;
	float ring=(veil+.39*variation)*pattern.w*edge;
	vec3 thin=lamp_cloud(vec2(.57,.69),.027,align,beam,sun.y,.0,warm,dusk,cloud,.38);
	vec3 color=mix(sky,thin,clamp(ring*.813,.0,.817));
	// A high bank of small clouds, then a closer, deeper layer.
	vec2 upper=coat(ray,upper_motion,high_h,bearing,vec2(.028,.961),false,lod);
	vec2 lower=coat(ray,origin-wind,low_h,yaw,cover,true,lod);
	// Light grazes the windward ridges. A sample a little farther
	// toward the sun lets a second lobe shade the first one.
	vec3 toward=normalize(ray+sun*.067);
	float top=coat(toward,upper_motion,high_h,bearing,vec2(.028,.961),false,lod+1.7).x;
	float body=coat(toward,origin-wind,low_h,yaw,cover,true,lod+1.7).x;
	float rim_top=clamp((upper.x-top)*2.1,-1.,1.);
	float rim_base=clamp((lower.x-body)*2.1,-1.,1.);
	float ruffle=(variation-.13)*.084;
	upper.x=clamp(upper.x*1.17+ruffle*.68,0.,1.)*edge;
	lower.x=smoothstep(.013,.952,lower.x+ruffle);
	vec3 cirrus=lamp_cloud(upper,.02*veil,align,beam+.099*warm,sun.y,.0,warm,dusk,cloud,rim_top);
	vec3 base=lamp_cloud(lower,ruffle,align,beam,sun.y,1.,warm,dusk*.55,cloud,rim_base);
	float weight=pattern.z*.67+.214*warm;
	float high_alpha=upper.x*weight;
	float low_alpha=lower.x*edge*pattern.y;
	base*=1.-.119*high_alpha;
	color=mix(color,cirrus,high_alpha);
	color=mix(color,base,low_alpha);
	clear=(1.-low_alpha)*(1.-high_alpha*.841)*(1.-ring*.61);
	if(cloud>.14) {
		vec2 wet_uv=dome(ray,origin+wind*1.62,low_h*.64,vec2(.052,.911),.211+phase+time*.00013);
		vec3 blanket=texture(weather_layer,vec2(wet_uv.x,.5*wet_uv.y)).rgb;
		float gray=dot(blanket,vec3(.266,.615,.119));
		float blanket_fill=smoothstep(.21,1.62,gray);
		float tear=gray-.41*blanket_fill+.183*(veil+upper.y-.59);
		vec3 rain=mix(vec3(.026,.034,.047),vec3(.477,.544,.64),power);
		rain*=clamp(.781+.69*(tear-.41)+.521*(lower.y-.49)-.23*lower.x,.286,2.476);
		rain+=vec3(.519,.291,.167)*near*warm*blanket_fill;
		float dense=clamp(cloud*(1.21-.26*smoothstep(.489,1.681,tear)),.0,1.);
		color=mix(color,rain,dense);
		clear*=1.-dense;
	}
	return mix(sky,color,.46+.54*edge);
}
