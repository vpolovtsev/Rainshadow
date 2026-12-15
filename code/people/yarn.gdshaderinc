// [FICTIONAL] Linear surface relief attached to the original cloth and
// open palm. The current skinned triangle carries the slopes into view.
uniform sampler2D twill : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gloves : filter_linear_mipmap_anisotropic, repeat_disable;
varying vec4 pattern;

// Recover a surface gradient in the current tangent plane from slopes
// expressed in the pattern. Perspective and nonuniform scale are retained.
vec2 laid_slope(vec3 slope,vec3 px,vec3 py,vec3 dx,vec3 dy,vec3 tangent,vec3 binormal) {
	vec2 sx=vec2(dot(dx,tangent),dot(dx,binormal));
	vec2 sy=vec2(dot(dy,tangent),dot(dy,binormal));
	float determinant=sx.x*sy.y-sx.y*sy.x;
	float u=dot(slope,px);
	float v=dot(slope,py);
	vec2 s=vec2(sy.y*u-sx.y*v,sx.x*v-sy.x*u);
	s*=sign(determinant)/max(1.e-10,abs(determinant));
	return s*inversesqrt(1.+dot(s,s));
}

// Three projections meet without a hard break at the elbow. The repeat
// stays at 84 mm even where the original garment atlas was compressed.
vec4 thread_detail(vec3 point,vec3 px,vec3 py,out vec3 gradient) {
	vec3 weights=cross(px,py);
	weights/=max(length(weights),1.e-12);
	weights*=weights;
	weights*=weights;
	weights/=max(dot(weights,vec3(1.)),.00001);
	vec3 p=point/.084;
	vec4 a=texture(twill,p.zy);
	vec4 b=texture(twill,p.xz);
	vec4 c=texture(twill,p.xy);
	gradient=(vec3(0.,a.g-.5,a.r-.5)*weights.x+
		vec3(b.r-.5,0.,b.g-.5)*weights.y+
		vec3(c.r-.5,c.g-.5,0.)*weights.z)*2.;
	return a*weights.x+b*weights.y+c*weights.z;
}
