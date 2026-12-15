// [FICTIONAL] Metre UVs on fitted objects, normalized UVs on lining. Also included in the
// secondary hit pass, with a ray footprint in place of screen derivatives.
float bay_line(float x, float spread, float width) {
	float r = max(.001, spread*.62);
	return (1.-smoothstep(width-r,width+r,abs(fract(x+.5)-.5)))*(1.-smoothstep(.22,.64,spread));
}

vec3 bay_finish(int kind, float fabric, vec2 uv, vec2 pixel, vec3 dye, vec3 stock) {
	float spot = dot(stock,vec3(.25,.58,.17));
	// Preserve the actual finish grain without darkening the chosen dye
	// a second time. Shallow lines in the weave fall away before aliasing.
	vec3 colour = dye * mix(.735,1.194,smoothstep(.013,.44,spot));
	if (kind==27 && fabric==4.) {
		// Dust and a narrow strip of darkness at the partition, floor
		// and ceiling junctions, with more open plaster towards the middle.
		vec2 sides=min(uv,1.-uv);
		float wash=smoothstep(.0,.152,sides.x)*smoothstep(.0,.237,sides.y);
		float leak=1.-smoothstep(.761,.994,uv.y);
		colour*=.494+.42*wash;
		colour*=.694+.306*leak;
		float overlap=bay_line(uv.x*7.,pixel.x*7.,.005);
		colour*=1.-.223*overlap;
	} else if (kind==27) {
		colour*=.769;
	} else if (kind==28) {
		colour*=vec3(.741,.711,.677)+.73*stock;
	} else if (kind==29 || (kind==31 && fabric==1.)) {
		float warp=bay_line(uv.x*99.,pixel.x*99.,.21);
		float weft=bay_line(uv.y*114.,pixel.y*114.,.17);
		colour*=1.064-.145*warp-.148*weft;
		if (kind==31) {
			float yarn=bay_line(uv.y*3.69,pixel.y*3.69,.111);
			float weave=bay_line(3.69*uv.x,pixel.x*3.69,.051);
			colour=mix(colour,vec3(.423,.269,.118),.41*yarn+.21*weave);
		}
	} else if (kind==31) {
		bool boards=fabric==6.;
		vec2 freq=boards ? vec2(.567,6.67) : vec2(2.91);
		vec2 q=uv*freq;
		if (boards) q.x+=floor(q.y)*.438;
		float bay_seam=max(bay_line(q.x,freq.x*pixel.x,.009),bay_line(q.y,freq.y*pixel.y,boards ? .016 : .009));
		float vary=fract(dot(floor(q),vec2(.7127,.419)));
		colour*=((boards ? .778 : .844)+.224*vary)*(1.-.592*bay_seam);
	}
	return colour;
}
