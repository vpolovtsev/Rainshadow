// [FICTIONAL] Material codes are assigned by headwear_parts.py. The cover
// has a radial chart. Woven tape uses its length along V, in units of 10 cm.
// On the hard parts, use bind coordinates so wear follows the actual surface.
void headwear(float kind,vec2 chart,vec3 p,inout vec3 cloth,inout vec3 relief,
		inout float matte,inout float nap,inout float metal) {
	if (kind<16.5) {
		nap=.81;
		matte=max(.67,matte);
		return;
	}
	vec3 olive=textureLod(print_map,vec2(1787./2048.,.716),2.).rgb;
	vec3 tape=textureLod(print_map,vec2(1827./2048.,.716),2.).rgb;
	vec3 charcoal=textureLod(print_map,vec2(1867./2048.,.716),2.).rgb;
	vec2 uv=vec2(p.z-.317*p.x,p.y+.417*p.x)*7.148;
	vec4 patina=texture(canvas,uv);
	float wear=patina.b-.5;
	relief=vec3(.5,.5,1.);
	nap=.0;
	metal=.0;
	if (kind==18. || kind==19. || kind==29. || kind==28.) {
		float u=chart.x;
		float v=chart.y;
		float span=kind==29. ? .053 : (kind==18. ? .121 : .157);
		vec4 web=texture(canvas,vec2(u*span,v*.833));
		vec3 color=kind==18. ? mix(olive,tape,.687) : mix(olive,charcoal,.34);
		if (kind==29.) color=mix(olive,tape,.271);
		if (kind==28.) color=textureLod(print_map,vec2(1907./2048.,.716),2.).rgb;
		float pitch=v*(kind==19. ? 24.87 : 34.07);
		float width=fwidth(u);
		float close=(1.-smoothstep(.178,.721,fwidth(pitch)))*(1.-smoothstep(.025,.191,width));
		float fleck=.5+.5*sin(92.47*u+3.78*pitch);
		float x=min(u,1.-u);
		float border=1.-smoothstep(.014,.113+width,x);
		float at=abs(x-.132);
		if(kind==29.) at=abs(x-.319);
		float channel=1.-smoothstep(.041,.097+width,at);
		float thread=(1.-smoothstep(.016,.044+width,at))*(1.-smoothstep(.257,.413,abs(fract(pitch)-.5)));
		float warp=cos(u*(kind==29. ? 43.97 : 106.81))*.069;
		float stitch=thread*(.31+.39*fleck)-.213*channel;
		float rough=1.+1.574*(web.b-.5)+.182*border+close*(stitch+warp);
		cloth=color*dye*clamp(rough,.322,1.938);
		relief.xy=web.xy;
		relief.x+=close*(.103*warp+.15*(1.-smoothstep(.02,.036,at))*sign(u-.5));
		relief.xy=clamp(relief.xy,vec2(.029),vec2(.971));
		matte=web.a+.031-.171*thread*close;
		nap=.81;
	} else if(kind==17. || kind==20.) {
		cloth=(kind==17. ? vec3(.038,.032,.026) : mix(olive,charcoal,.48))*dye;
		cloth*=.871+wear*1.42;
		relief.xy=patina.xy;
		matte=.806-.62*wear;
		nap=.656;
	} else if (kind==21.) {
		// Pressed leatherette folds, with fine creases along the return.
		float seat=texture(canvas,uv*1.932).b;
		float gather=sin(301.*chart.x+21.6*chart.y+2.29*seat);
		float fold=pow(.5+.5*gather,4.)*(1.-smoothstep(.031,.163,fwidth(chart.x)));
		cloth=vec3(.021,.019,.016)*(.92+.37*wear+.371*seat-.273*fold);
		relief.xy+=vec2(.132,-.019)*fold+.24*(patina.xy-.5);
		matte=.533+.102*fold+wear*.539;
	} else if (kind==26.) {
		// Perforated foam at the end of the boom. Soft edges in grazing light.
		vec3 axis=abs(cross(dFdx(p),dFdy(p)));
		axis/=max(.00000000001,dot(axis,vec3(1.)));
		vec4 pore=texture(tissue_field,p.zy*14.21)*axis.x;
		pore+=texture(tissue_field,p.xz*14.21)*axis.y;
		pore+=texture(tissue_field,p.xy*14.21)*axis.z;
		float open=smoothstep(.0,.102,.541-pore.b);
		cloth=vec3(.049,.043,.037)*clamp(1.064-.69*open+.46*wear,.075,1.421);
		relief.xy=clamp(.5+1.41*(pore.xy-.5),vec2(.021),vec2(.979));
		matte=.836+.092*open;
		nap=.636;
	} else {
		vec4 dust=texture(twill,uv*.41);
		float grit=.342*(dust.b-.5)+.231*wear;
		relief.xy+=(patina.xy-.5)*.181;
		matte=.566+.43*grit;
		cloth=vec3(.027,.025,.021);
		if(kind==22.) {
			cloth=mix(olive,charcoal,.292)*dye*.891;
			matte=.437+.7*grit;
		} else if(kind==24. || kind==25.) {
			vec3 rim=kind==25. ? vec3(.41,.36,.259) : vec3(.083,.076,.058);
			cloth=rim;
			metal=kind==25. ? .744 : .471;
			matte=.361+.624*grit;
		} else if(kind==27.) {
			cloth=vec3(.029,.026,.021);
			matte=.423+.261*grit;
		}
		cloth=mix(cloth,vec3(.186,.144,.104),.16*smoothstep(.081,.192,grit));
		cloth*=1.+1.15*grit;
		// Subtle pebbled plastic and rubbed spots on the outer panels.
		// A shallow screen derivative on the ear gets a strong stretch on
		// the pads. Blend three projections using the resting surface.
		if((kind==22. || kind==23.) && length(fwidth(p))<.0034) {
			vec3 proj=abs(cross(dFdx(p),dFdy(p)));
			proj/=max(.00000000001,dot(proj,vec3(1.)));
			vec4 pits=texture(tissue_field,p.zy*7.36)*proj.x+
				texture(tissue_field,p.xz*7.36)*proj.y+texture(tissue_field,p.xy*7.36)*proj.z;
			float micro=1.-smoothstep(.0011,.0034,length(fwidth(p)));
			float spot=smoothstep(.044,.169,grit);
			cloth*=1.+micro*(.74*(pits.b-.5)+spot*.227);
			matte+=micro*(.51*(pits.a-.49)-.09*spot);
			relief.xy+=micro*(pits.xy-.5)*.58;
		}
	}
}
