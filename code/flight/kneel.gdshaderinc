// [FICTIONAL] Impact plane in the unbanked model frame. The shell, glazing,
// instruments and edge strips carry the same permanent crush offset.
#define AIRFRAME_WEAR
instance uniform vec4 hot_spot : instance_index(4) = vec4(0.);
instance uniform vec4 pinched : instance_index(5) = vec4(0.);

vec3 compact_airframe(vec3 p) {
	if(dot(pinched.xyz,pinched.xyz)>.25) {
		float depth=max(0.,pinched.w-dot(p,pinched.xyz));
		vec3 crease=vec3(sin(p.y*10.61+p.z*8.47),sin(p.x*9.1-p.z*14.51),cos(p.y*6.35+p.x*7.8));
		crease-=pinched.xyz*dot(crease,pinched.xyz);
		p+=.872*depth*pinched.xyz+crease*min(.091,.173*depth);
	}
	return p;
}
