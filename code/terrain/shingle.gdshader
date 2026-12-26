shader_type spatial;
// [FICTIONAL] Procedural world, surface response and animation use authored game values.
render_mode world_vertex_coords, cull_back, diffuse_burley;
#include "res://code/terrain/relief.gdshaderinc"
#include "res://code/terrain/pressure.gdshaderinc"

#include "res://code/terrain/freight.gdshaderinc"
global uniform float wetness;
uniform sampler2DArray photos : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 observer;
varying vec2 chip_uv;
varying float shade;

void vertex() {
	vec2 center = MODEL_MATRIX[3].xz;
	// Small loose chips concentrate near the lens; cobbles keep the full
	// span. Retire each size completely before its torus changes address.
	float radius = INSTANCE_CUSTOM.z;
	float span = radius < .052 ? 134./3. : 134.;
	vec2 delta = mod(center-observer.xz+.5*span,span)-.5*span;
	vec2 p = observer.xz+delta;
	float cutoff = min(.48*span,14.+radius*293.);
	float fade = 1.-smoothstep(cutoff*.74,cutoff,length(delta));
	if (fade>0. && dot(p,p)<174.*174.) fade*=smoothstep(.03,.69,rs_service(p).w-radius);
	if (fade == 0.) {
		VERTEX = vec3(0.);
	} else {
		ivec4 limits = rs_bounds(p);
		float edge = rs_edge(rs_routes(p,limits));
		float bank = 1.-smoothstep(1.6,5.2,abs(edge-2.45));
		float concentration = rs_region == 3 || rs_region == 4 ? .67 : .24;
		float mass = min(1.,concentration+.71*bank);
		float clearance = (radius < .052 ? -.43 : .31) + (rs_region == 2 ? 2.3 : 0.);
		float size = fade*smoothstep(clearance,clearance+.62,edge)*smoothstep(-.14,0.,mass-INSTANCE_CUSTOM.a);
		vec3 offset = VERTEX-MODEL_MATRIX[3].xyz;
		chip_uv = (offset.xz+.54*offset.y)/1.25 + INSTANCE_CUSTOM.xy;
		shade = (.50+.70*INSTANCE_CUSTOM.x)*smoothstep(-.4,.62,offset.y/radius);
		float y = rs_level(p,rs_yard(p,limits),edge)+rs_stamp(p).x;
		if(rut_active) {
			vec3 page=rut_address(p);
			if(page.z>=0.) y+=rut_change(page);
		}
		size *= 1.-smoothstep(cutoff*.74,cutoff,abs(y-observer.y));
		VERTEX = vec3(p.x,y,p.y)+offset*size;
	}
}

void fragment() {
	vec3 rock = texture(photos, vec3(chip_uv, 20.0)).rgb;
	vec3 tint = rs_region == 3 ? vec3(1.08, 0.80, 0.57) : vec3(0.78, 0.75, 0.70);
	ALBEDO = rock * tint * (0.16 + shade * 0.68) * (1.0 - 0.31 * wetness);
	ROUGHNESS = 0.87 - 0.28 * wetness;
	SPECULAR = 0.33;
}
