// [FICTIONAL] Close inspection of disturbed soil. The extra meshes use
// the same height field and the same grid origin as the main surface.
// Only the apparent depth between grains is a visual offset.
bool rs_near_split(float spacing, int mode) {
	return (mode==1 && spacing<.0625) || (mode==2 && spacing<.03125);
}

float rs_bank_morph(vec2 xz, vec2 anchor, vec3 observer_pos, float spacing, float density_value) {
	vec3 gap=vec3(anchor-observer_pos.xz,max(.0,abs(observer_pos.y)-8.));
	float scale=spacing*density_value*.755;
	float fade=smoothstep(.68,.98,length(gap)/scale);
	if(fade>=1.) return 1.;
	// A 128-cell parent edge can meet an unsplit neighbor. Collapse just
	// the extra midpoint in that case. Inside the cut both neighbors must
	// exist, so keep their full shared edge. Never fold a diagonal within
	// the tile by choosing a different LOD per grain.
	vec2 grid=mod(round(xz/spacing),128.);
	if(min(grid.x,grid.y)==0.) {
		vec2 mark=rs_stamp(xz);
		if(mark.y<=.001 && abs(mark.x)<=.001) return 1.;
	}
	return fade;
}

float rs_bank_light(vec2 p) {
	return textureLod(rs_mounds,p*.125,0.).g;
}

mat2 rs_chips() {
	return mat2(vec2(.922,.387),vec2(-.387,.922))*2.19;
}

float rs_grain(vec2 point, float mip, bool stones) {
	float dirt=textureLod(spoil_slope,point/2.84,mip).a;
	if(!stones) return dirt;
	float grit=textureLod(detail,vec3(rs_chips()*point,6.),mip+1.62).a;
	return mix(dirt,grit,smoothstep(.47,.9,grit)*.63);
}

// Follow the viewing ray through the same scanned height layer that
// supplies the tangent slopes. Trace only the final centimetre, with
// linear refinement between the last two depths. The contact surface,
// main deformation, waterline and silhouette already have true height.
vec2 rs_grain_offset(vec2 p, vec3 eye, vec3 grade, float footprint, float damage, int mode) {
	float metres=length(eye);
	float reach=mode==2 ? 14. : 9.6;
	float amount=(1.-smoothstep(.50*reach,reach,metres))*smoothstep(.03,.65,damage);
	amount*=1.-smoothstep(.0028,.009,footprint);
	if(amount<.001 || metres<.001 || mode==0) return vec2(0.);
	vec3 direction=eye/metres;
	float angle=dot(direction,grade);
	float span=.0117*amount*smoothstep(.04,.28,angle)*max(.35,grade.y)/max(.26,angle);
	if(span<.0001) return vec2(0.);
	vec2 ray=span*direction.xz;
	float mip=clamp(log2(max(1.,footprint*(2048./2.84))),.0,2.6);
	int count=mode==2 ? 9 : 5;
	float stride=1./float(count);
	bool stones=mode==2;
	float last_gap=1.-rs_grain(p+.5*ray,mip,stones);
	float layer=1.;
	for(int i=0;i<9;i++) {
		if(i>=count) break;
		layer-=stride;
		float gap=layer-rs_grain(p+(layer-.5)*ray,mip,stones);
		if(gap<=0.) {
			layer+=stride*clamp(-gap/max(.00001,last_gap-gap),0.,1.);
			break;
		}
		last_gap=gap;
	}
	return (layer-.5)*ray;
}
