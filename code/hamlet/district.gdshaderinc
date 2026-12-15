// [FICTIONAL] Regional wall and roof treatments. The exposure-plate
// numbers come from architecture.py. Keep one choice for a building from
// first construction through a breach and the last moving fragment.
uniform sampler2DArray district_faces : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int district_id = -1;

// Stone, stacked wood, red cladding, clay, folded metal, boards, precast.
int district_slot(int group, float layer, float age) {
	if (group<32 || district_id<0) return -1;
	bool lid=group>=64;
	int plate=group-(lid ? 64 : 32);
	if (lid) {
		if (layer==3. && (district_id==1 || district_id==4)) return 4;
		return -1;
	}
	if (plate==20 || plate<4) {
		if (district_id==1 && layer==6.) return 5;
		if (district_id==2 && layer==4.) return 6;
		if (district_id==3 && layer==0.) return 3;
		if (district_id==4 && (layer==3. || layer==6.)) return 4;
		return -1;
	}
	if (district_id==0) {
		if (plate==6 || plate==7 || (plate==5 && age<.32)) return 0;
	} else if (district_id==1) {
		if (plate==9 || (plate==8 && age>.59)) return 5;
		return 1;
	} else if (district_id==2) {
		if (plate==13 || (plate==14 && age<.67)) return 6;
		if (plate==12 || age>.62) return 2;
	} else if (district_id==3) {
		if (plate!=16 || age>.35) return 3;
	} else if (district_id==4) {
		return plate==19 || age<.24 ? 4 : 5;
	}
	return -1;
}

vec3 district_tint(int slot, float choice) {
	if (district_id==4) {
		if (choice<.2) return vec3(1.18,.33,.25);
		if (choice<.4) return vec3(.31,.68,1.03);
		if (choice<.6) return vec3(1.24,.92,.38);
		if (choice<.8) return vec3(.39,.74,.69);
		return vec3(1.12,1.09,.96);
	}
	if (slot==0) return mix(vec3(1.17,1.05,.89),vec3(.92,.89,.82),choice);
	if (slot==1 || slot==5) return mix(vec3(.57,.48,.41),vec3(1.28,.98,.78),choice);
	if (slot==2) return mix(vec3(.91,.71,.65),vec3(1.06,1.01,.97),choice);
	if (slot==3) return mix(vec3(1.31,1.09,.83),vec3(1.09,.79,.51),choice);
	return mix(vec3(.73,.83,.91),vec3(1.03,.975,.92),choice);
}
