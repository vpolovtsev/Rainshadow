// [FICTIONAL] Small parcels behind the buildings. The CPU survey packs
// the local rear direction and half extents at the end of street generation.
// Paint lives below the snow, tyre prints and the excavated surface.
uniform bool has_gardens=false;
uniform sampler2D gardens:filter_nearest,repeat_disable;

Layer garden_skin(int scan_id,vec2 at,vec2 dx,vec2 dz){
	vec4 color=textureGrad(photos,vec3(at,float(scan_id)),dx,dz);
	vec4 map=textureGrad(detail,vec3(at,float(scan_id)),dx,dz);
	return Layer(color.rgb*(.4+.6*color.a),map.xy*2.-1.,map.z,map.w);
}

Layer work_plot(Layer ground_mat,vec2 p,vec4 crust,float aa,float close,vec2 dx,vec2 dz,
		inout float hardstanding){
	ivec2 cell=clamp(ivec2(floor(p/16.))+64,ivec2(0),ivec2(127));
	ivec2 bounds=ivec2(texelFetch(gardens,rs_texel(cell.x+128*cell.y),0).rg);
	for(int i=bounds.x;i<bounds.y;i+=2){
		vec4 plot=texelFetch(gardens,rs_texel(i),0);
		vec2 r=p-plot.xy;
		if(max(abs(r.x),abs(r.y))>max(plot.z,plot.w)+4.31) continue;
		vec4 survey_row=texelFetch(gardens,rs_texel(i+1),0);
		mat2 frame=mat2(vec2(survey_row.y,-survey_row.x),survey_row.xy);
		vec2 q=r*frame;
		vec2 dist=abs(q)-plot.zw;
		int use=int(survey_row.z);
		float dye=fract(survey_row.z);
		if(use==2) dist.y=max(q.y-plot.w,-q.y-plot.w-2.22);
		bool hard=use==2 || use==3 || use==6;
		float spread=hard?.047:1.091;
		float edge=hard?max(dist.x,dist.y):length(max(dist+1.28,vec2(0.)))-1.28;
		float reach=spread+min(aa,.468);
		if(edge>=reach+.17) continue;
		float grit=crust.r-.5;
		float cover=1.-smoothstep(-reach,reach,edge+(grit*1.94+(crust.a-.5)*1.068)*spread);
		int stock=(use==6 || use==2)?7:(use==3?8:(use==4?6:5));
		Layer mat=garden_skin(stock,p/2.83,dx/2.83,dz/2.83);
		float tint=.83+.21*dye+.176*grit;
		float joint=line(abs(edge+.104),.059,aa);
		if(use==2 || use==6){
			float crease=crust.b*crust.g*(.849+.62*mat.grain);
			mat.color*=vec3(.575,.625,.705)*(.89+.36*crust.a-.29*joint-.54*crease);
			float white=0.;
			vec3 paint=vec3(.633,.61,.534);
			if(use==2){
				float span=survey_row.w*1.42;
				float strip=mod(q.x+span,2.84);
				float bar=line(abs(abs(strip-1.42)-1.42),.058,aa);
				float sides=line(abs(q.x),span+.072,aa);
				float stop=line(abs(q.y-3.09),.061,aa);
				bar*=line(abs(q.y-.349),2.743,aa);
				if(dye>.66) bar*=line(abs(mod(q.y,.81)-.405),.267,aa);
				white=max(bar,stop)*sides;
				// Local wear remains visible in vacant spaces.
				float wheels=line(abs(abs(strip-1.42)-.793+grit*.23),.153,.167+aa);
				float drip=smoothstep(.48,.77,crust.g+.41*mat.grain-.22*length(vec2(strip-1.42,q.y-.031)));
				mat.color*=1.-sides*(.216*wheels+.487*drip);
			} else {
				float near_side=line(abs(q.y+plot.w-.579),.359,aa);
				float angled=line(abs(mod(q.x+q.y,.54)-.27),.098,aa);
				white=near_side*angled*line(abs(q.x),plot.z-.31,aa);
				paint=vec3(.619,.394,.094);
			}
			float fade=clamp(.47+.594*mat.grain+.347*grit-.613*crease,0.,1.);
			white*=min(1.,.079/aa)*fade;
			mat.color=mix(mat.color,paint,white);
			mat.rough=mix(mat.rough,.692,white);
		} else if(use==3) {
			vec2 uv=q/vec2(.391,.382);
			vec2 stone=floor(uv);
			float dice=fract(52.982*fract(dot(stone,vec2(.06711,.00583))));
			vec2 seal=abs(fract(uv)-.5);
			float gap=line(.5-max(seal.x,seal.y),.021,aa/.38)*min(1.,.039/aa);
			mat.color=(.192+mat.color)*mix(vec3(1.36,.617,.308),vec3(1.14,.927,.626),dye);
			mat.color*=.77+.394*dice+.124*grit;
			mat.color=mix(mat.color,vec3(.144,.124,.104),gap);
			mat.normal*=.61;
			mat.rough=.716;
		} else if(use==4){
			mat.color*=vec3(.661,.723,.786);
			// Two swept strips in front of the store, below the new snow.
			cover*=.83+.17*line(abs(abs(q.x)-.83),.151,.23+aa);
		} else {
			Layer litter=garden_skin(use==1?19:9,p/1.765,dx/1.765,dz/1.765);
			float shavings=smoothstep(.277,.824,litter.grain*.467+.61*crust.a-.249*grit);
			if(use==0){
				float rows=abs(mod(q.y+.91,1.94)-.97);
				shavings*=.477*line(abs(rows-.154),.25,.46+aa);
				mat.color*=vec3(.709,.624,.521);
			} else if(use==1) litter.color*=vec3(1.32,1.07,.72);
			mat=blend(mat,litter,shavings*(.55+.44*close));
			cover*=mix(.572,.971,smoothstep(.23,.716,.63*crust.a+.371*litter.grain));
			mat.color*=use==5?vec3(.644,.571,.493):vec3(.939,.904,.846);
		}
		mat.color*=tint;
		hardstanding=max(hardstanding,cover*(hard?.98:.71));
		ground_mat=blend(ground_mat,mat,cover);
	}
	return ground_mat;
}
