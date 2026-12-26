// [FICTIONAL] Procedural world, surface response and animation use authored game values.
// World XZ metres. Shared by the ground and anything rooted to it.
// Each 32 m cell points into compact runs of paved segments, gravel, then yards.
uniform sampler2D rs_network : filter_nearest, repeat_disable;
uniform sampler2D rs_earthworks : filter_nearest, repeat_disable;
uniform sampler2D rs_mounds : filter_linear, repeat_enable;
uniform sampler2D rs_forms : filter_linear, repeat_disable;
uniform sampler2D rs_elevation : filter_linear, repeat_enable;
uniform sampler2D rs_cover : filter_linear, repeat_enable;
uniform vec2 rs_origin;
uniform float rs_grade;
uniform int rs_region;

ivec2 rs_texel(int address) {
	return ivec2(address & 255, address >> 8);
}

int rs_cell(vec2 p) {
	ivec2 cell = clamp(ivec2(floor(p / 32.0)) + 32, ivec2(0), ivec2(63));
	return cell.x + 64 * cell.y;
}

vec2 rs_map(vec2 p) {
	return (p + rs_origin + 0.5) / 2048.0;
}

ivec4 rs_bounds(vec2 p) {
	return ivec4(texelFetch(rs_network, rs_texel(rs_cell(p)), 0));
}

// Paving and gravel distances from centre, chainage and next crossing.
vec4 rs_routes(vec2 p, ivec4 limits) {
	// The same segments determine movement, grading and the material.
	vec4 tracks = vec4(20.,19.,0.,20.);
	float road_id = -1.;
	for (int i = limits.x; i < limits.z; i++) {
		vec4 line = texelFetch(rs_network, rs_texel(i), 0);
		vec2 d = line.zw - line.xy;
		float t = clamp(dot(p - line.xy, d) / dot(d, d), 0.0, 1.0);
		float dist = length(p - line.xy - d * t);
		if (i < limits.y) {
			// Continue stripes through bends. Only a different street
			// interrupts the paint, even when a curve has short segments.
			i++;
			vec2 chain=texelFetch(rs_network,rs_texel(i),0).xy;
			if (road_id!=chain.y) tracks.w=min(tracks.w,max(dist,tracks.x));
			if (dist < tracks.x) {
				tracks.x = dist;
				tracks.z = chain.x+t*length(d);
				road_id=chain.y;
			}
		} else {
			tracks.y = min(tracks.y, dist);
		}
	}
	// Round the central platform, then reconnect to the radial streets.
	// Keep paint clear of every junction and use arc length on the ring.
	if (dot(p,p) < 35.*35.) {
		float radius = length(p);
		float circle = abs(radius-14.8);
		float street = tracks.x;
		if (radius < 14.8 || circle < street) {
			tracks.x = circle;
			tracks.z = radius > .01 ? atan(p.y,p.x)*14.8 : 0.;
			tracks.w = street;
		} else {
			tracks.w = min(tracks.w,circle);
		}
	} else {
		for (int i = limits.z; i < limits.w; i++) {
			vec4 yard = texelFetch(rs_network,rs_texel(i),0);
			vec2 q = p-yard.xy;
			if (yard.w < 40. || dot(q,q) > 48.*48.) continue;
			vec2 ahead = -normalize(yard.xy);
			float t = clamp((abs(dot(q,ahead))-6.)/21.,0.,1.);
			float bend = 12.1*(1.-t*t*(3.-2.*t));
			float slope = 12.1*6./21.*t*(1.-t);
			tracks.x = abs(dot(q,vec2(-ahead.y,ahead.x))+bend)*inversesqrt(1.+slope*slope);
			break;
		}
	}
	return tracks;
}

float rs_edge(vec4 routes) {
	return min(16.0, min(routes.x - 3.5, routes.y - 2.7));
}

float verge(vec2 p) {
	return rs_edge(rs_routes(p, rs_bounds(p)));
}

float tillage(vec2 p) {
	return rs_region == 0 ? textureLod(rs_cover, rs_map(p), 0.0).g : 0.0;
}

// Yard bench height, bench weight, distance outside the worked apron.
vec3 rs_yard(vec2 p, ivec4 limits) {
	vec3 result = vec3(0.0, 0.0, 32.0);
	for (int i = limits.z; i < limits.w; i++) {
		vec4 yard = texelFetch(rs_network, rs_texel(i), 0);
		float edge = length(p - yard.xy) - yard.w;
		if (edge < result.z) {
			result = vec3(yard.z, 1.0 - smoothstep(0.0, 30.0, edge), edge);
		}
	}
	return result;
}

// [FICTIONAL] Scaled landform shapes with an authored, fragmented lip.
// Match terrain.gd's signed hash, exact sampling centers and 1.53 cutoff.
vec4 rs_form(vec2 center, vec2 delta) {
	ivec2 c = ivec2(floor(center*8.));
	int tag = ((c.x*73) ^ (c.y*137) ^ ((c.x+c.y*13)>>3) ^ (c.x>>6)) & 127;
	if ((tag&64)!=0) delta = delta.yx;
	if ((tag&16)!=0) delta.x = -delta.x;
	if ((tag&32)!=0) delta.y = -delta.y;
	vec2 tile = vec2(float(tag&3),float((tag>>2)&3));
	return textureLod(rs_forms,(tile+.5+delta*.3125)*.25,0.);
}

// [FICTIONAL] The trench centreline jogs between banks, with open
// ramps at either end. terrain/trench.gd and grade/surface.hpp mirror
// this profile for feet, projectiles, the camera and indirect shadows.
vec4 rs_trench(vec2 p, vec4 mark) {
	float yaw=-mark.z-1.;
	vec2 a=vec2(cos(yaw),sin(yaw));
	vec2 q=mat2(a,vec2(-a.y,a.x))*(p-mark.xy);
	float along=abs(q.x);
	float z=q.y+.086-.219*smoothstep(-2.91,-1.42,q.x)+.191*smoothstep(.948,2.71,q.x);
	float len=abs(z);
	float ends=1.-smoothstep(3.18,5.16,along);
	if(ends<=.0 || len>=2.193) return vec4(.0);
	float line=len-.117*(1.-smoothstep(.341,1.306,along));
	float floor_cut=1.-smoothstep(.509,1.161,line);
	float lip=smoothstep(.78,1.25,line)*(1.-smoothstep(1.297,2.07,line));
	float lift=.239+.042*sin(q.x*4.77+q.y*1.23)+.034*sin(q.x*7.93-q.y*2.04);
	if(z>.0) lift*=.761;
	float deep=1.163-.309*(1.-smoothstep(-.304,-.094,z));
	float wall=1.-smoothstep(1.576,2.07,line);
	return ends*vec4((lift*lip-deep*floor_cut)*mark.w,wall*mark.w,
					(.187*floor_cut+.94*lip)*min(1.,mark.w*5.),lip*mark.w);
}


vec3 rs_damage(vec2 p) {
	ivec3 run = ivec3(texelFetch(rs_earthworks, rs_texel(rs_cell(p)), 0).xyz);
	ivec2 bounds = run.xy;
	if (run.z > 0) {
		ivec2 child = ivec2(floor(p*.25)) & ivec2(7);
		bounds = ivec2(texelFetch(rs_earthworks,rs_texel(run.z+child.x+8*child.y),0).xy);
	}
	vec3 outwork = vec3(0.);
	float rough_spoil = 0.;
	vec3 channel=vec3(0.);
	for (int i = bounds.x; i < bounds.y; i++) {
		vec4 stamp_data = texelFetch(rs_earthworks, rs_texel(i), 0);
		if(stamp_data.z<.0){
			vec4 work=rs_trench(p,stamp_data);
			channel+=work.rga;
			rough_spoil=max(rough_spoil,work.b);
			continue;
		}
		vec2 delta = (p - stamp_data.xy) * stamp_data.z;
		if (dot(delta,delta)>2.34) continue;
		vec4 form = rs_form(stamp_data.xy, delta);
		rough_spoil = max(rough_spoil,form.b*smoothstep(0.,.32,stamp_data.w));
		outwork.x += form.r * stamp_data.w;
		outwork.yz = max(outwork.yz,form.ga);
	}
	outwork.x+=clamp(channel.x,-1.163,.337);
	outwork.yz=max(outwork.yz,min(channel.yz,vec2(1.)));
	if (rough_spoil>0.) outwork.x += rough_spoil*.163*(textureLod(rs_mounds,p*.125,0.).r-.5);
	outwork.x = clamp(outwork.x,-1.85,.58);
	return outwork;
}

vec2 rs_stamp(vec2 p) {
	return rs_damage(p).xy;
}

float rs_roadbed(float edge) {
	float crown = 0.11 * (1.0 - smoothstep(-3.4, 0.85, edge));
	float ditch = 1.0 - smoothstep(0.0, 1.75, abs(edge - 2.4));
	float berm = 1.0 - smoothstep(0.0, 2.7, abs(edge - 5.6));
	float curb = smoothstep(0.05, 0.37, edge) * (1.0 - smoothstep(1.85, 2.42, edge));
	return crown + (rs_region == 2 ? 0.115 * curb : -0.36 * ditch) + 0.115 * berm;
}

// [FICTIONAL] See city_plan.gd for road widths and open-arm flags.
vec4 rs_junction(vec2 p) {
	ivec2 cell = ivec2(floor(p*.25)) + 64;
	if (any(lessThan(cell,ivec2(0))) || any(greaterThanEqual(cell,ivec2(128)))) return vec4(0.);
	return texelFetch(rs_network,rs_texel(4096+cell.y*128+cell.x),0);
}

vec2 rs_arms(vec4 at,vec2 delta) {
	ivec2 flags=ivec2(at.zw*.25);
	ivec2 bits=ivec2(delta.x<.0?1:2,delta.y<.0?1:2);
	return step(vec2(.5),vec2(flags&bits));
}

float rs_crossing_ramp(vec2 p) {
	vec4 at=rs_junction(p);
	if (at.z==.0) return .0;
	vec2 d=p-at.xy;
	vec2 edge=abs(d)-mod(at.zw,4.);
	vec2 ramp=rs_arms(at,d)*(1.-smoothstep(vec2(.965),vec2(1.763),abs(edge-2.02)))*
		(1.-smoothstep(vec2(.51),vec2(1.689),abs(edge.yx)));
	return max(ramp.x,ramp.y);
}

float rs_level(vec2 p, vec3 yard, float edge) {
	float contour = textureLod(rs_elevation, rs_map(p), 0.0).r * rs_grade;
	float grade = rs_roadbed(edge);
	if(rs_region==2 && edge>.05 && edge<2.42) {
		grade-=.103*rs_crossing_ramp(p)*smoothstep(.05,.37,edge)*(1.-smoothstep(1.85,2.42,edge));
	}
	return mix(contour + grade, yard.x, yard.y);
}

float relief(vec2 p) {
	ivec4 bounds = rs_bounds(p);
	vec3 yard = rs_yard(p,bounds);
	float y = yard.x;
	if (yard.y < 1.) y = rs_level(p,yard,rs_edge(rs_routes(p,bounds)));
	return y + rs_stamp(p).x;
}
