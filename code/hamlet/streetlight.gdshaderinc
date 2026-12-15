// [FICTIONAL] Opaque shade approximation. Looking around the lantern
// displaces the interior behind six individual panes of dusty cut glass.
// Both the local luminous core and the pooled light switch off on release.
vec4 lantern_glass(vec3 local_p,vec3 look,vec2 sheet,float edge,float ageing,float lit) {
	vec3 bulb=local_p-vec3(0.,3.723,0.);
	vec3 nearest=bulb-look*dot(bulb,look);
	float inside=length(nearest*vec3(1.,.766,1.));
	float core=1.-smoothstep(.043,.101,inside);
	float glow=exp(-73.*inside*inside);
	float halo=exp(-23.*inside*inside);
	float grime=.769+.23*edge+.072*ageing;
	float seam=min(sheet.y,1.-sheet.y);
	vec3 opal=mix(vec3(.126,.138,.129),vec3(.452,.408,.297),
		edge*(.35+.58*halo+.07*core));
	opal*=grime*(.76+.24*smoothstep(.0,.106,seam));
	return vec4(opal,lit*grime*(.27+edge*(.31+1.85*halo+2.87*glow+3.8*core)));
}
