// [FICTIONAL] Coning, droop and twist of the illustrated blades.
// The closed section and its shadow take the same bend at the root.
uniform float radius=1.;
uniform float tail=0.;
instance uniform vec4 flex : instance_index(0) = vec4(0.);

vec3 section(inout vec3 p,inout vec3 n,vec2 profile,vec2 station,float shutter,float breadth){
	float r=profile.x*radius;
	vec2 along=vec2(cos(station.x),sin(station.x));
	vec2 across=vec2(-along.y,along.x);
	float offset=dot(p.xz,across)-profile.y*station.y;
	float u=smoothstep(mix(.174,.288,tail),1.,profile.x);
	float flap=(flex.x+dot(flex.zw,along))*radius;
	float pitch=flex.y+(.067-.113*profile.x)*(1.-tail);
	float rise=flap*mix(u*u,u,.81);
	float chord=station.y*breadth;
	float edge=chord*profile.y;
	// Integrate the shutter on the curved path. Keep the pitch of the
	// solid section independent of any broadening in the photograph.
	float half_motion=shutter*r*.5;
	float arc=profile.y*half_motion/r;
	vec2 radial=along*cos(arc)+across*sin(arc);
	vec2 tangent=vec2(-radial.y,radial.x);
	p.xz=radial*r+tangent*(offset+edge);
	p.y+=rise-pitch*edge;
	float dx=dot(n.xz,along)-flap*1.53/radius*sin(3.14159*u)*n.y;
	float dz=dot(n.xz,across);
	n.xz=dx*radial+tangent*(dz+n.y*pitch);
	n.y-=dz*pitch;
	n=normalize(n);
	return vec3(profile.y*(chord+half_motion),chord,half_motion);
}
