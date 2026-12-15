// [FICTIONAL] Authored glazing coverage. Independent bays retain their
// pattern as masonry opens, separates and drops. glass.gd uses this same
// choice of pane, damage progression and fragment sheet.
uniform sampler2DArray fractures : filter_linear_mipmap_anisotropic, repeat_disable;
varying flat vec4 sash;
varying flat int address;

int glass_address(vec2 plot) {
	ivec2 tile=ivec2(floor(plot+vec2(.127,.53)));
	return (tile.x*17+tile.y*37)&255;
}

vec4 sash_chart(vec4 tag) {
	int frame=int(tag.w)/16;
	vec4 rect=vec4(.024,.018,.976,.982);
	if(frame==1) rect=vec4(.004,.040,.996,.980);
	if(frame==2) rect=vec4(.048,.024,.960,.960);
	if(frame==3) rect=vec4(.000,.032,.960,.980);
	if(frame==4) rect=vec4(.040,.036,.956,.980);
	return rect;
}

// Return pane-local coordinates and its fraction of the window chart.
// Fractures and falling drops use the same numbers on either side of
// the transition between the flat window and a furnished room.
vec4 pane_space(vec2 q, vec4 tag, int house, out int seed) {
	int frame=int(tag.w)/16;
	vec4 rect=sash_chart(tag);
	vec2 cell=clamp((q-rect.xy)/(rect.zw-rect.xy),vec2(.0),vec2(.99999));
	float split=tag.y/255.;
	float bottom=mod(tag.w,16.);
	float cols=tag.z;
	float h=1.;
	float row=0.;
	if(split>0.) {
		row=step(split,cell.y);
		h=mix(split,1.-split,row);
		cell.y=(cell.y-row*split)/h;
		cols=mix(tag.z,bottom,row);
	} else {
		h=1./bottom;
		row=floor(cell.y*bottom);
		cell.y=cell.y*bottom-row;
	}
	float col=floor(cell.x*cols);
	float w=1./cols;
	float x=col*w;
	if(cols==4. && frame==0) {
		// Two narrow lights are inset either side of the centre bar.
		col=step(.262,cell.x)+step(.5,cell.x)+step(.738,cell.x);
		w=col==0.||col==3. ? .262 : .238;
		x=col==0. ? 0. : .262+.238*(col-1.);
	}
	cell.x=(cell.x-x)/w;
	seed=(int(tag.x)*43+int(row)*71+int(col)*103+house)&255;
	return vec4(cell,(rect.zw-rect.xy)*vec2(w,h));
}

// R = missing area, G = dark crack, B = lit edge, A = local tilt.
vec4 broken_glass(vec2 q, vec2 du, vec2 dv, float damage, vec4 tag, int house) {
	if (tag.x<.5 || damage<=.044) return vec4(0.);
	int seed;
	vec4 chart=pane_space(q,tag,house,seed);
	vec2 cell=chart.xy;
	float onset=.044+.41*float((seed*73+13)&255)/255.;
	if(damage<=onset) return vec4(0.);
	float span=.45+.25*float((seed*139+3)&255)/255.;
	float severity=smoothstep(onset,onset+span,damage);
	float tile=float((seed+(seed>>4)*11)&15);
	vec2 scale=vec2(4.,2.)/chart.zw;
	vec4 stamp=textureGrad(fractures,vec3(cell,tile),du*scale,dv*scale);
	float fine=1.-smoothstep(.021,.135,max(length(du*scale),length(dv*scale)));
	float missing=smoothstep(stamp.r-.024,stamp.r+.024,severity)*(1.-smoothstep(.931,.989,stamp.r));
	// At distance the mean release threshold of a whole pane is not
	// representative. Fade into approximate integrated coverage instead.
	missing=mix(.692*smoothstep(.24,1.,severity),missing,fine);
	float crack=smoothstep(.0,.19,severity)*(1.-.72*missing)*fine;
	return vec4(missing,stamp.gb*crack,(stamp.a-.5)*crack);
}
