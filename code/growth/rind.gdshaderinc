// [FICTIONAL] Fine fissures follow the local wood through a roll.
// A pair of overlapping vertical projections avoids a seam at the fork.
// Texture RG is the surface gradient, B fine pigment, A cavity depth.
uniform sampler2D rind : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 core_pos;

void wood_relief(vec3 at,vec3 plant,float power,inout vec3 n,inout vec3 paint) {
	vec3 x=dFdx(plant);
	vec3 y=dFdy(plant);
	vec3 plane=cross(x,y);
	vec2 weights=plane.zx*plane.zx;
	weights=weights*weights;
	float mix_x=weights.x/max(1e-25,weights.x+weights.y);
	vec4 a=textureGrad(rind,vec2(plant.x,-plant.y),x.xy*vec2(1.,-1.),y.xy*vec2(1.,-1.));
	vec4 b=textureGrad(rind,vec2(plant.z,-plant.y)+vec2(.317,.73),x.zy*vec2(1.,-1.),y.zy*vec2(1.,-1.));
	vec4 t=mix(b,a,mix_x);
	float k=(.32+1.46*t.b)*(.57+.74*t.a);
	vec3 crease=vec3((a.r-.5)*mix_x,t.g-.5,(b.r-.5)*(1.-mix_x))*2.;
	vec2 slope=vec2(dot(crease,x),dot(crease,y));
	vec3 u=dFdx(at);
	vec3 v=dFdy(at);
	vec3 tx=cross(v,n);
	vec3 ty=cross(n,u);
	float area=dot(u,tx);
	vec3 tilt=(tx*slope.x+ty*slope.y)*sign(area)/max(1e-14,abs(area));
	float shape=power*inversesqrt(1.+dot(tilt,tilt)*.91);
	n=normalize(n+tilt*(shape*.81));
	paint*=mix(1.,k,power);
}
