shader_type spatial;
// [FICTIONAL] Game environment and presentation model. Values are artistic approximations.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, blend_mul;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D recorded : repeat_disable, filter_linear;
uniform sampler2D front : repeat_disable, filter_linear;
uniform float width_m;
uniform float strength;
void vertex() {
	POSITION=vec4(VERTEX.xy,1.,1.);
}
void fragment() {
	float depth = textureLod(depth_map, SCREEN_UV, 0.).r;
	vec4 camera = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2. - 1.,depth,1.);
	vec3 world = (INV_VIEW_MATRIX * vec4(camera.xyz/camera.w,1.)).xyz;
	float response = textureLod(recorded,world.xz/width_m+.5,0.).r;
	float edge = max(abs(world.x),abs(world.z)) / width_m;
	float fade = (1.-response)*strength;
	float aa = max(.00024,fwidth(edge));
	float border = smoothstep(.5-aa,.5+aa,edge);
	float line = 1.-smoothstep(.5*aa,1.55*aa,abs(edge-.5));
	float exterior = strength * border * smoothstep(.0,.095,edge-.5);
	vec3 field = mix(vec3(1.),vec3(.35,.42,.5),fade);
	field *= 1.-strength*border*.32;
	field = mix(field, vec3(.074,.107,.133),exterior);
	field = mix(field,vec3(.86,.92,.79),line*strength*.89);
	vec2 p = world.xz/width_m+.5;
	vec2 step_x = vec2(.71/96.,0.);
	float area = .36*textureLod(front,p,0.).r;
	area += .16*(textureLod(front,p+step_x,0.).r+textureLod(front,p-step_x,0.).r+
		textureLod(front,p+step_x.yx,0.).r+textureLod(front,p-step_x.yx,0.).r);
	float stroke = .024+min(.22,fwidth(area)*1.24);
	float band = 1.-smoothstep(.0,stroke,abs(area-.50));
	field *= mix(vec3(1.),vec3(.12,.99,.73),band*strength*(1.-border));
	ALBEDO = depth > 0. ? field : vec3(1.);
	ALPHA = 1.;
}
