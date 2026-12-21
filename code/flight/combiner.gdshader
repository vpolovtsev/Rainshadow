shader_type spatial;
// [FICTIONAL] Project an invented attitude ladder inside the glass.
// All motion comes from the visible mesh. No tracking or range data.
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;

instance uniform vec3 aviation_pose : instance_index(6) = vec3(0.);
#include "res://code/flight/kneel.gdshaderinc"
#include "res://code/aftermath.gdshaderinc"
varying vec3 direction;


void vertex(){
	rest_point=VERTEX;
	rest_axis=NORMAL;
	VERTEX=compact_airframe(buckle(VERTEX));
	direction=inverse(MODELVIEW_MATRIX)[3].xyz-VERTEX;
}


float stroke(float d,float feather){
	return 1.-smoothstep(.0012,.0033+feather*.74,abs(d));
}


float bar(vec2 p,vec2 extent,float feather){
	vec2 d=abs(p)-extent;
	return stroke(length(max(d,vec2(0.))),feather);
}


void fragment(){
	vec2 p=(UV-.5)*vec2(1.,-1.);
	vec3 ray=normalize(direction);
	float beam=smoothstep(.78,.965,ray.z)*(1.-smoothstep(.091,.415,abs(ray.x)));
	// Shift as an observer moves, with a gradual falloff at the edges
	// of the projector. Keep the silhouette of the clear glass at rest.
	vec2 q=p+vec2(.507*ray.x,.518*(ray.y-.047));
	float pixel=max(.0006,length(fwidth(q)));
	vec2 axis=vec2(sin(aviation_pose.y),cos(aviation_pose.y));
	vec2 guide=vec2(dot(q,vec2(axis.y,-axis.x)),dot(q,axis)+.716*aviation_pose.x);
	vec2 ladder=vec2(abs(guide.x),mod(guide.y+.056,.112)-.056);
	float lines=bar(ladder-vec2(.119,0.),vec2(.057,.0004),pixel);
	lines+=bar(abs(ladder)-vec2(.175,.008),vec2(.0,.008),pixel);
	lines*=1.-smoothstep(.211,.311,length(q));
	lines+=bar(vec2(abs(guide.x)-.196,guide.y),vec2(.114,.0006),pixel);
	vec2 outer=vec2(abs(q.x),q.y);
	float roll=stroke(length(q)-.312,pixel)*smoothstep(.051,.123,abs(q.x));
	float dial=bar(vec2(outer.x-.372,mod(q.y+.02,.04)-.02),vec2(.012,0.),pixel);
	dial*=1.-smoothstep(.217,.247,abs(q.y));
	float heading=bar(vec2(mod(q.x+.022,.044)-.022,q.y-.353),vec2(.0001,.011),pixel);
	heading*=1.-smoothstep(.16,.249,abs(q.x));
	float pointer=stroke(length(q)-.021,pixel)+bar(outer-vec2(.044,.0),vec2(.022,.0),pixel);
	pointer+=bar(q-vec2(0.,.036),vec2(.0,.013),pixel);
	float ink=clamp(lines+.528*roll+pointer+.734*dial+.789*heading,.0,1.);
	ink*=beam*smoothstep(.13,.48,aviation_pose.z)*(1.-smoothstep(.51,.858,loss));
	ink*=1.-smoothstep(.018,.065,pixel);
	float grazing=1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.);
	ALBEDO=vec3(.029,.127,.069);
	ROUGHNESS=.177;
	SPECULAR=.24;
	METALLIC=.087;
	EMISSION=vec3(.12,1.49,.544)*ink;
	ALPHA=.093+.192*grazing+.673*ink;
}
