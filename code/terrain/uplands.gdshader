shader_type spatial;
// [FICTIONAL] Two triangles per distant tree. Each stands on the same
// draped face as the rock and turns with the valley. Firs, spruce, lime
// and alder share their cut silhouettes with the lower woodland.
render_mode cull_disabled, world_vertex_coords, diffuse_lambert, specular_disabled;

uniform sampler2D groves : source_color, filter_linear_mipmap;
uniform vec2 lime;
uniform vec2 alder;
uniform vec2 fir;
uniform vec2 spruce;
uniform float height_gain;
uniform int region;
uniform bool snow;
varying vec3 tint;

void vertex() {
	vec3 root=MODEL_MATRIX[3].xyz;
	float season=INSTANCE_CUSTOM.a;
	float age=INSTANCE_CUSTOM.g;
	float density=INSTANCE_CUSTOM.b;
	float extent=max(abs(root.x),abs(root.z));
	float alpine=smoothstep(181.,438.,root.y+107.*(season-.5)-137.*density);
	float growth=1.-smoothstep(375.,688.,root.y+175.*(season-.5));
	if(region==4) growth=1.-alpine;
	float amount=region==1 ? 1. : (region==4 ? .601 : .68);
	amount*=.128+.872*smoothstep(1340.,1901.,extent);
	float broad=region==4 ? .0 : (region==1 ? .29 : .52);
	float variant=fract(season*14.87);
	bool needles=variant>broad*(1.-alpine);
	vec2 origin=needles ? (season>.43 ? spruce : fir) : (season<.55 ? lime : alder);
	float crown=1.-UV.y;
	if(season>amount || growth<.12 || extent<1390.) {
		VERTEX=root;
	} else {
		float height=age*(.41+.492*growth);
		float span=INSTANCE_CUSTOM.r*(needles ? 1. : 2.04)*(.59+.41*growth);
		vec2 to_lens=normalize(MAIN_CAM_INV_VIEW_MATRIX[3].xz-root.xz);
		vec2 turn=vec2(to_lens.y,-to_lens.x);
		VERTEX.xz=root.xz+turn*span*(UV.x-.5);
		VERTEX.y=root.y*height_gain+17.63+height*(crown-.082);
		NORMAL=normalize(vec3(to_lens.x,.46+.72*crown,to_lens.y)+vec3(turn.x,.0,turn.y)*(UV.x-.5)*2.21);
	}
	float variation=fract(season*8.37);
	float value=(.31+.96*crown)*(1.28-.55*density+.26*variation);
	tint=mix(vec3(.46,.661,.619),vec3(1.01,.879,.531),variation)*value;
	if(needles) tint*=vec3(.679,.903,.886);
	if(snow) tint=mix(tint,vec3(.74,.881,.941)*value,.61);
	UV=origin+vec2(UV.x,crown)*(239./4096.);
	UV2=vec2(crown,variation);
}

void fragment() {
	vec4 specimen=texture(groves,UV,-.49);
	vec3 color=specimen.rgb*tint;
	if(snow) color+=vec3(.082,.098,.124)*smoothstep(.29,.991,UV2.x+.28*specimen.g);
	ALBEDO=color;
	ROUGHNESS=.996;
	ALPHA=specimen.a;
	// Keep distant edges in the opaque pass. Sample coverage on subpixel
	// trees leaves one-sample holes against fogged ground in Forward+.
	ALPHA_SCISSOR_THRESHOLD=.283;
}
