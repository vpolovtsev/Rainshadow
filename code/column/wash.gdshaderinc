// [FICTIONAL] The seven cab fittings follow their own pivots, hinge,
// sweep, dwell and return. Every copy uses the same field clock as rain.
// washer holds the base height, depth, rake and horizontal scale.
// linkage contains the arm and blade angles, the wing slope and chart.
uniform vec4 washer = vec4(.0);
uniform vec4 linkage = vec4(.0);
uniform vec4 blade_fit = vec4(.0,1.,.0,.0);
uniform sampler2D passes : filter_linear, repeat_disable;

bool motor_running(float wet, float damage, float loose_part) {
	return wet>.57 && washer.w>.0 && damage<.78 && loose_part<.5;
}

// The middle of the stroke is faster than either limit. Dwell at the
// bottom lets new drops collect before the blade travels up again.
vec3 wash_clock(float t,float id) {
	float half_span=.558+.089*id;
	float span=2.*half_span+.336+.811*fract(id*9.476);
	return vec3(mod(t+id*1.94,span),half_span,span);
}

vec3 wash_point(float x,float h,float d) {
	h*=blade_fit.y;
	return vec3(blade_fit.x+x*washer.w,washer.x+h,washer.y+washer.z*h+linkage.z*x-d);
}

bool wet_link(vec3 p,vec3 a,vec3 b,float radius) {
	vec3 run=b-a;
	float v=dot(p-a,run)/dot(run,run);
	vec3 d=(p-a)-run*clamp(v,.0,1.);
	return v>=-.001 && v<=1.001 && dot(d,d)<radius*radius;
}

mat3 wind_turn(mat3 frame,float angle) {
	float c=cos(angle);
	float s=sin(angle);
	mat3 turn=mat3(vec3(c,-s,.0),vec3(s,c,.0),vec3(.0,.0,1.));
	return frame*turn*transpose(frame);
}

// The two driver ids are shared by the original trim and the inset
// pins, shoes and spring that only appear on closer vehicles.
void wash_driven(inout vec3 point,inout vec3 normal,bool nickel,vec3 cycle) {
	vec3 mirror=vec3(point.x<.0 ? -1. : 1.,1.,1.);
	vec3 p=mirror*point;
	vec3 motor=wash_point(.78,-.018,.055);
	vec3 hinge=wash_point(.485,.098,.058);
	// Express the swing in the chart's coordinate system. Transforming
	// both endpoints this way gives the shadow and the drop atlas the
	// same path, even when a blade hangs down from the brow.
	bool fitted=blade_fit.z>.0;
	float span=fitted?blade_fit.z:washer.w;
	float tilt=fitted?blade_fit.w:washer.z;
	float rake=fitted?(abs(linkage.w-1.)<.5?.041:.0):linkage.z;
	vec3 axis_x=normalize(vec3(1.,.0,rake/span));
	vec3 axis_z=normalize(cross(axis_x,vec3(.0,1.,tilt)));
	mat3 frame=mat3(axis_x,cross(axis_z,axis_x),axis_z);
	float stroke=.5-.5*cos(3.141592654*min(2.,cycle.x/cycle.y));
	mat3 arm=wind_turn(frame,linkage.x*stroke);
	mat3 body=arm;
	if(!nickel) body=wind_turn(frame,linkage.y*stroke);
	if (fitted) {
		mat3 reshape=mat3(vec3(washer.w/span,.0,(linkage.z-rake)/span),
		                  vec3(.0,blade_fit.y,washer.z*blade_fit.y-tilt),vec3(.0,.0,1.));
		mat3 original=inverse(reshape);
		arm=reshape*arm*original;
		body=reshape*body*original;
		normal=normalize(mirror*(transpose(inverse(body))*(normal*mirror)));
	} else normal=mirror*(body*(normal*mirror));
	vec3 joint=motor+arm*(hinge-motor);
	point=mirror*(joint+body*(p-hinge));
}

// Original sleeves, blades and pivots from pipeline/column/cab.py.
// Limit the more expensive work to the narrow strip under the glass.
float wash_motion(inout vec3 point,inout vec3 normal,float tone,vec3 cycle) {
	float h=point.y-washer.x;
	if(h<-.046 || h>.146 || abs(point.z-washer.y)>.11) return .0;
	vec3 mirror=vec3(point.x<.0 ? -1. : 1.,1.,1.);
	vec3 p=mirror*point;
	vec3 motor=wash_point(.78,-.018,.055);
	vec3 hinge=wash_point(.485,.098,.058);
	bool part=wet_link(p,motor,hinge,.01255)
		|| wet_link(p,wash_point(.168,.084,.035),wash_point(.865,.113,.035),.01455)
		|| wet_link(p,wash_point(.302,.095,.049),wash_point(.695,.111,.049),.00955);
	if(!part) return .0;
	// Part colours are constant over disconnected islands of the cab.
	bool nickel=tone>.067;
	wash_driven(point,normal,nickel,cycle);
	return nickel ? 1. : 2.;
}

// The table gives the two ends of contact during the outward stroke.
// The reverse stroke reaches them in reverse order. Before the first
// touch, keep the elapsed time from the preceding return.
float wash_age(vec3 cycle,vec2 touch) {
	vec2 edge=touch*cycle.y;
	float now=cycle.x;
	if(now<edge.x) return now+cycle.z-2.*cycle.y+edge.x;
	if(now<=edge.y) return .0;
	if(now<2.*cycle.y-edge.y) return now-edge.y;
	return max(.0,now-2.*cycle.y+edge.x);
}

// A pixel across the hinge can be touched twice. Interpolate ages
// after the two intervals have been resolved, otherwise a neighbour
// with a single long touch can incorrectly push the second one back.
float pivot_age(ivec2 at, vec3 cycle) {
	vec2 interval=texelFetch(passes,at,0).xy;
	vec3 extra=texelFetch(passes,at+ivec2(0,512),0).xyz;
	float age=wash_age(cycle,interval);
	if(extra.z>.5) age=min(age,wash_age(cycle,extra.xy));
	return age;
}

// Returns recently cleared water, a narrow wet lip and dragged streaks.
vec3 wash_trace(vec2 point,vec3 cycle) {
	vec2 v=vec2((abs(point.x)-blade_fit.x)/(washer.w*1.19),((point.y-washer.x)/blade_fit.y+.026)/.704);
	vec2 at=vec2((clamp(v.x,.001,.999)+linkage.w)/3.,clamp(v.y,.001,.999)*.5);
	vec4 first=textureLod(passes,at,.0);
	float age=wash_age(cycle,first.xy);
	if(v.x>.695 && v.x<.798 && v.y>.144 && v.y<.207) {
		vec2 px=at*vec2(2304.,1024.)-.5;
		ivec2 origin=ivec2(floor(px));
		vec2 w=fract(px);
		age=mix(mix(pivot_age(origin,cycle),pivot_age(origin+ivec2(1,0),cycle),w.x),
				mix(pivot_age(origin+ivec2(0,1),cycle),pivot_age(origin+ivec2(1,1),cycle),w.x),w.y);
	}
	float recent=first.z*(1.-smoothstep(.105+.21*first.w,1.15+.35*first.w,age));
	float lip=(1.-smoothstep(.0,.036,age))*first.z;
	return vec3(recent,lip,first.w*recent);
}
// [FICTIONAL] Contact under the rubber and the higher shoulder of
// the arm. Only the glass vertices need to project the supporting line.
// Both sides share one projection. Near the middle post mirror x.
vec2 pane_shadow(vec3 point,vec3 axis) {
    return point.xy-axis.xy*dot(axis,point-vec3(.0,washer.x,washer.y));
}

void blade_light(vec3 cycle, out vec4 strip, out vec4 lever) {
    vec3 axis=normalize(vec3(linkage.z/washer.w,washer.z,-1.));
    vec3 pivot=wash_point(.78,-.018,.055);
    vec3 joint=wash_point(.485,.098,.058);
    vec3 left=wash_point(.168,.084,.035);
    vec3 right=wash_point(.865,.113,.035);
    vec3 n=axis;
    wash_driven(left,n,false,cycle);
    wash_driven(right,n,false,cycle);
    wash_driven(joint,n,true,cycle);
    strip=vec4(pane_shadow(left,axis),pane_shadow(right,axis));
    lever=vec4(pane_shadow(pivot,axis),pane_shadow(joint,axis));
}

float shade_gap(vec2 p,vec4 ends) {
    vec2 d=ends.zw-ends.xy;
    vec2 a=p-ends.xy;
    return length(a-d*clamp(dot(d,a)/max(1.e-7,dot(d,d)),.0,1.));
}

float blade_shade(vec2 pane,vec4 strip,vec4 lever) {
    vec2 p=vec2(abs(pane.x),pane.y);
    float tight=shade_gap(p+vec2(.0,.002),strip);
    float broad=shade_gap(p+vec2(.0,.019),strip);
    float joint=shade_gap(p+vec2(.0,.026),lever);
    float shade=.67*(1.-smoothstep(.001,.012,tight));
    shade+=.297*(1.-smoothstep(.005,.061,broad));
    shade+=.203*(1.-smoothstep(.0,.068,joint));
    return 1.-min(.91,shade);
}
