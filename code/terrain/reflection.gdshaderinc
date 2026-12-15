// [FICTIONAL] A local screen-space reflection in a water film. The same
// functions run in our synthetic depth tests. Use only opaque pixels already
// in this view. Misses, near-plane crossings, edges and unrelated foreground
// fall back to the sky. The projection uses Forward+ reversed depth.
float water_depth_at(vec2 st,mat4 ip) {
	float z=textureLod(water_depth,st,0.).r;
	return -(ip[2].z*z+ip[3].z)/max(.0000001,ip[2].w*z+ip[3].w);
}

vec2 water_uv(vec3 p,mat4 projection) {
	vec4 clip=projection*vec4(p,1.);
	return clip.xy/max(.001,clip.w)*.5+.5;
}

vec4 water_return(vec3 source,vec3 ray,vec3 up,mat4 projection,mat4 ip) {
	// Fade a grazing ray that is about to disappear into the bed. Sky
	// lighting is already a good approximation at steep overhead angles.
	float rise=dot(ray,up);
	float range_m=length(source);
	float strength=smoothstep(.026,.122,rise)*(1.-smoothstep(.73,.94,rise));
	strength*=1.-smoothstep(8.,18.,range_m);
	if(strength<.01) return vec4(0.);
	float left=.0;
	float stride=.042;
	for(int i=0;i<11;i++) {
		float right=left+stride;
		vec3 p=source+ray*right;
		if(p.z>-.055) break;
		vec2 uv=water_uv(p,projection);
		if(max(abs(uv.x-.5),abs(uv.y-.5))>=.498) break;
		float gap=-p.z-water_depth_at(uv,ip);
		if(gap>=0.) {
			// Find the near boundary before testing the gap. A large jump
			// that remains after refinement is an intervening silhouette.
			for(int j=0;j<3;j++) {
				float along=(left+right)*.5;
				vec3 middle=source+ray*along;
				vec2 q=water_uv(middle,projection);
				float delta=-middle.z-water_depth_at(q,ip);
				if(delta>=0.) {
					right=along;
					gap=delta;
					uv=q;
				} else {
					left=along;
				}
			}
			float tolerance=.021+stride*.126+.003*range_m;
			strength*=1.-smoothstep(tolerance,2.*tolerance,gap);
			vec2 border=min(uv,vec2(1.)-uv);
			strength*=smoothstep(.004,.052,min(border.x,border.y));
			strength*=smoothstep(.007,.061,right)*(1.-smoothstep(2.41,3.85,right));
			if(strength<.01) break;
			return vec4(textureLod(water_scene,uv,0.).rgb,.87*strength);
		}
		left=right;
		stride*=1.41;
	}
	return vec4(0.);
}
