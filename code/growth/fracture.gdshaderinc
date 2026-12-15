// [FICTIONAL] A split is only evaluated on the handful of broken specimens.
// Heartwood and bark use the same clipped triangle boundary. The moving
// branch only needs the other half of the original crown, never a duplicate.

varying float above_tear;
varying vec3 cambium;
varying float ground_shade;

float split_height(vec3 p) {
	// Linear interpolation across an edge matches crosscut.py exactly.
	float tear=.36*p.x-.207*p.z+.192*sin(p.x*7.6+p.z*2.64)+.093*sin(p.z*17.72-p.x*4.7);
	return p.y-clamp(tear,-.58,.58);
}

float fitted_curve(vec4 values, float t) {
	vec3 w=clamp(t*3.-vec3(.0,1.,2.),vec3(.0),vec3(1.));
	return values.x+dot(w, values.yzw-values.xyz);
}

// The four cross sections follow the broken ground below each specimen.
// Outer twigs soften and spread across it. Hard material uses the CPU pose.
vec4 land_bough(vec3 root,vec3 offset,float flex,vec3 eye) {
	float crush=smoothstep(.28,.91,collapse.y);
	vec2 along=bed_axis.zw;
	vec2 side=vec2(along.y,-along.x)/max(.00001,length(along));
	vec2 s=root.xz+offset.xz-bed_axis.xy;
	float t=dot(s,along);
	float across=dot(s,side);
	float bed=fitted_curve(bed_curve,t)+fitted_curve(bed_slope,t)*across;
	float face=root.y+offset.y-bed;
	float low=max(.0,.037-face)*crush;
	// [FICTIONAL] Give twigs space to splay before fitting them to a bank.
	// At eye level read the same displaced ground as the visible soil.
	offset.xz+=side*(.17*clamp(across,-1.,1.)*low*flex);
	float range=length(root-eye);
	float near_ground=(1.-smoothstep(22.,41.,range))*(1.-smoothstep(1.35,2.2,face));
	if(near_ground>.0) {
		bed=mix(bed,relief(root.xz+offset.xz),near_ground);
		face=root.y+offset.y-bed;
	}
	float weight=crush*(1.-smoothstep(.04,.42,face));
	// The compressible lower crown keeps volume even when several
	// layers touch. Firm wood only moves at the ground itself.
	float cushion=.007+clamp(.128*old_root.w,.09,1.36)*flex*flex;
	if(face<cushion) {
		float support=cushion*exp(face/cushion-1.);
		offset.y+=max(.0,.008+support-face)*crush;
	}
	return vec4(offset,1.-.46*weight);
}

// Colour follows material space through a roll. The narrowest fibres fade
// as the camera rises, while the pith and the larger cracks stay visible.
vec3 open_wood(vec3 v,float sky) {
	vec2 p=v.xz+vec2(.17,-.115);
	float washed=texture(cloudlets,p*.72).r-.5;
	float grain=p.x+.173*p.y+.077*sin(p.y*3.36+p.x*.7)+.035*washed;
	float width=max(.00008,fwidth(grain));
	float radius=length(p*vec2(1.1,.9))+.044*washed+.031*sin(grain*8.3);
	float ring=radius*18.+.24*sin(6.53*radius)+.37*sin(p.y*3.);
	float line=smoothstep(.36,.94,cos(ring*6.283))*(1.-smoothstep(.03,.51,fwidth(ring)));
	float dry=texture(cloudlets,vec2(grain*1.46,v.y*.077+p.y*.12)).r;
	float threads=sin(287.*grain+washed*4.)*.087+sin(752.*grain-1.8*v.y)*.049;
	float fibres=1.+threads*(1.-smoothstep(.001,.011,width));
	float split=smoothstep(.93,.999,sin(47.*grain+2.6*dry))*smoothstep(.0,.57,washed+.28);
	vec3 flesh=mix(vec3(.294,.137,.074),vec3(.586,.382,.217),smoothstep(.06,.76,radius));
	float exposed=smoothstep(.66,1.27,length(v.xz));
	flesh=mix(flesh,vec3(.189,.097,.054),exposed*.86);
	return flesh*fibres*(.82+.32*dry-.22*line-.55*split+.36*washed)*(.53+.52*sky);
}
