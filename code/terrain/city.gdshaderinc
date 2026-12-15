// [FICTIONAL] Recessed concrete joints, iron-stained gutters and worn
// crossings in the city. Written before sediment, snow and the crater cut.
// The same world position remains under a mark through every LOD change.
vec2 crossing_cell(vec2 p, vec4 place, vec2 axis) {
	vec2 d=p-place.xy;
	vec2 widths=mod(place.zw,4.);
	return vec2(dot(abs(d)-widths,axis),dot(d,axis.yx));
}

Layer paving_detail(Layer road,vec2 p,vec4 route,float edge,float grit,float aa,
		vec4 crust,float wear,float closeup,vec2 dx,vec2 dy) {
	vec4 place=rs_junction(p);
	vec2 d=p-place.xy;
	vec2 width=mod(place.zw,4.);
	float small=1.-smoothstep(3.01,3.49,max(width.x,width.y));
	vec2 around=abs(d)-width;
	vec2 axis=around.x>around.y?vec2(1.,0.):vec2(0.,1.);
	vec2 q=crossing_cell(p,place,axis);
	float branch=place.z>.0?dot(rs_arms(place,d),axis):.0;
	float half_width=dot(width,axis.yx);
	float gap=q.x-2.02;
	float inside=abs(q.y)-half_width;
	vec4 stone=vec4(.5);
	if (closeup>.0) stone=mix(stone,textureGrad(spoil_slope,p/1.74,dx/1.74,dy/1.74),closeup);
	float coat=.61*crust.r+.28*stone.a+.24*stone.b+.22*road.grain;
	float shard=(stone.a-.52)*.042 + (crust.a-.48)*.053;
	if(edge<.08) {
		// Slightly different wear down each strip of traffic. Patches of
		// fresh seal have a narrow, darker bead where the saw cut meets it.
		float wheel=abs(abs(edge+(route.x-3.5<route.y-2.7?3.5:2.7))-1.557);
		float path=line(abs(wheel-.828),.19,.237+aa);
		road.color*=.976+.101*stone.b-.053*path;
		road.normal+=(stone.rg-.5)*.357;
		road.rough-=.031*path;
		if(branch>.0 && q.x>.21 && q.x<8.3 && inside<.04) {
			float distance=abs(gap)+shard;
			float stripe=abs(mod(q.y+.394,.788)-.394);
			float finish=line(distance,.996,aa)*line(stripe+shard,.208,aa)*min(1.,.221/aa);
			float stops=line(abs(q.x-4.146)+shard,.143,aa)*min(1.,.184/aa);
			float arriving=sign(dot(d,axis))*(axis.x-axis.y);
			float approach=step(.042,q.y*arriving);
			float border=line(abs(distance-1.197),.045,aa)*line(abs(mod(q.y+.166,.332)-.166),.046,aa);
			float bars=(1.-small)*finish+.61*border*min(1.,.087/aa);
			float film=max(bars,stops*approach);
			film*=line(abs(q.y),half_width-.34,aa);
			float grip=smoothstep(.304,.665,coat+.021-.142*path-.305*crust.b-.094*wear);
			float white=grip*(.717-.128*small-.093*path);
			road.color=mix(road.color,vec3(.651,.607,.527)*(.497+.67*stone.b+.163*grit),white*film);
			road.normal*=1.-.3*film*grip;
			road.rough+=.071*film*grip;
			// Narrow saw cut beyond a repaired service trench.
			float apron=abs(abs(q.y)-1.14)-.818;
			float use_patch=step(.0,q.y*arriving)*step(.34,fract(dot(place.xy,vec2(.941,.378))));
			float seam=max(abs(q.x-6.55)-.88,apron)+shard*.38;
			float patch=use_patch*line(max(.0,seam+.029),.029,.024+aa);
			float rim=use_patch*line(abs(seam),.027,aa)*min(1.,.057/aa);
			road.color*=1.-.237*patch-.362*rim;
			road.rough-=.077*patch+.172*rim;
		}
	}
	float fine=min(1.,.035/aa);
	float lip=line(abs(edge+.176+shard*.46),.183,.038+aa);
	float track=line(abs(edge+.364+shard*.289),.021,aa)*fine;
	if(edge>-.552) {
		// The concrete channel gradually darkens against the raised lip.
		float grime=smoothstep(.263,.865,coat+.187*crust.b);
		vec3 mud=mix(vec3(.127,.101,.069),vec3(.056,.051,.044),grime);
		float dirt=line(abs(edge+.011),.11,.161+aa);
		float concrete=smoothstep(.578,.716,coat+shard);
		vec3 channel=mix(mud,vec3(.17,.165,.151),concrete);
		road.color=mix(road.color,channel*(.654+.689*stone.b),.51*lip);
		road.color*=1.-.43*track-.433*dirt;
		road.rough-=.086*dirt;
		road.normal+=(stone.rg-.5)*lip*.57;
	}
	if(edge>.01 && edge<2.318) {
		// Slabs are contiguous in plan. Vary the cast and bevel at each
		// course, so that a seam catches light from its own side.
		vec2 local=p/1.026;
		vec2 tile=floor(local);
		vec2 cell=fract(local)-.5;
		vec2 groove=abs(cell);
		float dist=.5-max(groove.x,groove.y)+shard*.127;
		float id=fract(dot(fract(tile*vec2(.5937,.7919)),vec2(10.91,13.93)));
		float exposure=1.-smoothstep(1.89,2.316,edge+.081*grit);
		float crack=line(dist,.008,aa)*fine;
		float bevel=line(abs(dist-.016),.011,aa)*fine;
		float deck=exposure*smoothstep(.112,.373,edge);
		vec2 side=step(groove.yx,groove.xy)*sign(cell);
		road.color*=1.-deck*(.21-.286*id+.604*crack+.049*bevel+.113*(.5-stone.b));
		road.normal+=deck*(side*bevel*.413+(stone.rg-.5)*.29);
		road.rough+=deck*(.076*(id-.5)+.021*crack);
		if (branch>.0 && abs(gap)<1.62 && inside>.0) {
			// Two courses of cast warning tiles, with low round bosses.
			vec2 uv=vec2(gap,inside-.689);
			float margin=max(abs(uv.x)-.897,abs(uv.y)-.296);
			float insert=line(max(.0,margin+.013),.013,aa);
			float joint=min(abs(mod(uv.x+.15,.3)-.15),abs(uv.y));
			vec2 dot_uv=mod(uv,.05)-.025;
			float dome=line(length(dot_uv),.014,aa)*min(1.,.021/aa);
			float outline=line(abs(margin),.012,aa)*fine;
			float seams=line(joint,.004,aa)*fine;
			vec3 pigment=mix(vec3(.411,.258,.071),vec3(.255,.087,.037),small);
			float wash=(.566+.616*stone.b+.172*grit)*(.86+.177*dome-.39*seams);
			road.color=mix(road.color,pigment*wash,.847*insert);
			road.color*=1.-.56*outline;
			road.normal+=insert*dome*(axis*dot_uv.x*sign(dot(d,axis))+axis.yx*dot_uv.y*sign(q.y))*31.;
			road.rough+=.04*insert;
		}
	}
	return road;
}
