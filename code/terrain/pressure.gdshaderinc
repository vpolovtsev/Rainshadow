// [FICTIONAL] Soft-ground compaction. One address per 6 m page, one
// layer per touched location, four matching filter texels on each edge.
// See ruts.gd for the CPU contacts and the sparse-page lifetime.
uniform sampler2D rut_index : filter_nearest,repeat_disable;
uniform sampler2DArray rut_pages : filter_linear,repeat_disable;
uniform bool rut_active;

vec3 rut_address(vec2 p) {
	vec2 q=floor(p/6.);
	ivec2 id=ivec2(q)+ivec2(128);
	if(any(lessThan(id,ivec2(0)))||any(greaterThanEqual(id,ivec2(256)))) return vec3(-1.);
	float layer=round(texelFetch(rut_index,id,0).r*255.)-1.;
	return vec3(((p-q*6.)*24.+4.)/152.,layer);
}

float rut_change(vec3 page) {
	vec2 v=textureLod(rut_pages,page,0.).rg;
	return .024*v.y-.062*v.x;
}

vec2 rut_slope(vec3 page) {
	vec3 dx=vec3(1.12/152.,0.,0.);
	vec3 dz=dx.yxz;
	return vec2(rut_change(page-dx)-rut_change(page+dx),
	            rut_change(page-dz)-rut_change(page+dz))*(12./1.12);
}
