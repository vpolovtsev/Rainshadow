// [FICTIONAL] The wheel, tread and contact imprint share the same seven
// support positions, including uneven wheel spacing on the donor mesh.
uniform vec4 primary_z;
uniform vec3 middle_z;

float running_height(float z,vec4 heights,vec3 middle) {
	int i=z<primary_z.y?0:(z<primary_z.z?1:2);
	float pivot=middle_z[i];
	if(z<pivot){
		float t=clamp((z-primary_z[i])/max(.001,pivot-primary_z[i]),0.,1.);
		return mix(heights[i],middle[i],t);
	}
	float t=clamp((z-pivot)/max(.001,primary_z[i+1]-pivot),0.,1.);
	return mix(middle[i],heights[i+1],t);
}
