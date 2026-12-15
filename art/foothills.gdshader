shader_type spatial;
// [FICTIONAL] Only the far apron outside the field uses this slope,
// runoff and air model. Tree roots follow profile_y in the overlap.
render_mode cull_disabled, unshaded;
#include "res://code/terrain/basin.gdshaderinc"
global uniform vec4 valley_sun;
global uniform vec4 valley_lens;
global uniform vec4 ridge_sun;
global uniform vec4 ridge_key;
global uniform vec4 ridge_air;
global uniform vec4 ridge_fill;
global uniform float field_time;
global uniform float wetness;
uniform sampler2D bank : filter_linear, repeat_enable;
varying vec3 world;
varying vec2 low_grade;
varying float shelter;

float altitude(vec4 rock) {
	return max(-8.,dot(rock.rg,vec2(65280.,255.))/48.-197.)*height_gain+18.;
}

// Search outward from sunlit ground, first for small steps, then for
// whole intervening ridges. Interpolate an angle, not a binary mask.
float horizon(vec2 p,float h) {
	float height_ratio=length(ridge_sun.xz);
	if(height_ratio<.09) return 1.;
	vec2 step_to=ridge_sun.xz/height_ratio;
	float horizon_angle=-.69;
	float travel=15.8;
	for(int i=0;i<15;i++){
		vec2 test=p+travel*step_to;
		float top=max(abs(test.x),abs(test.y))<1380. ? profile_y(test) : altitude(bedrock(test));
		horizon_angle=max(horizon_angle,(top-h-2.3)/travel);
		travel*=1.457;
	}
	return clamp((ridge_sun.y/height_ratio-horizon_angle)*3.67,-.7,1.);
}

void vertex() {
	float w=887.+4860.*UV.y*(.37+.63*UV.y);
	VERTEX=vec3((UV.x*2.-1.)*w,0.,-w);
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 p=world.xz;
	world.y=profile_y(p)-19.*(1.-smoothstep(887.,996.,w));
	VERTEX.y=world.y;
	low_grade=vec2(.0);
	if(w<1440.) {
		vec2 dx=vec2(5.86,.0);
		low_grade=vec2(profile_y(p-dx)-profile_y(p+dx),profile_y(p-dx.yx)-profile_y(p+dx.yx))/11.72;
		float t=clamp((w-887.)/109.,.0,1.);
		low_grade+=normalize(MODEL_MATRIX[2].xz)*(114./109.)*t*(1.-t);
	}
	shelter=w<1366. ? 1. : mix(1.,horizon(p,world.y),smoothstep(1366.,1510.,w));
}

vec2 spurs(vec2 p) {
	vec2 step_x=vec2(4.17,.0);
	float x=altitude(bedrock(p-step_x))-altitude(bedrock(p+step_x));
	float z=altitude(bedrock(p-step_x.yx))-altitude(bedrock(p+step_x.yx));
	return vec2(x,z)/8.34;
}

vec3 outcrop(vec2 p,vec4 banked,vec4 fine,float fibers) {
	float beds=world.y*.191+p.x*.014+p.y*.021+fine.a*.384;
	float strata=sin(beds)+.624*sin(beds*2.78+.267*fibers)+.81*fibers;
	vec3 dry=mix(vec3(.041,.049,.061),vec3(.142,.116,.093),.38+fibers*.39);
	if(rs_region==3) dry=mix(vec3(.154,.072,.033),vec3(.352,.202,.123),.53+fibers*.47);
	if(rs_region==4) dry=mix(vec3(.031,.036,.042),vec3(.117,.103,.087),.39+fibers*.41);
	return dry*(.814+strata*.139+.19*banked.b);
}

vec3 mineral(vec2 p,vec2 d,vec4 rock,vec4 wood,vec4 fine,float far,out float cavity) {
	float tree=mix(wood.r,.17+.644*fine.r+.23*wood.r,far);
	float fiber=wood.a-.5+.86*(fine.a-.5);
	float incline=length(d);
	float stone=smoothstep(.43,1.37,incline+.531*(rock.b-.54)+fiber*.44);
	vec3 land=mix(vec3(.139,.114,.052),vec3(.035,.069,.019),wood.g);
	land=mix(land,vec3(.12,.076,.038),wood.b);
	vec3 leaves=mix(vec3(.019,.046,.013),vec3(.046,.073,.026),fine.g);
	if(rs_region==1) tree=max(tree,.61);
	if(rs_region==3) {
		land=vec3(.285,.182,.104);
		leaves=vec3(.151,.089,.041);
		tree*=.389;
	} else if(rs_region==4) {
		land=vec3(.132,.122,.105);
		leaves=vec3(.036,.042,.033);
	}
	float woods=smoothstep(.28,.57,tree+.083*fiber+.169*rock.a);
	woods*=1.-smoothstep(.44,1.551,incline);
	vec3 soil=mix(land,leaves,clamp(mix(tree,woods,far),.0,1.));
	vec3 albedo=mix(soil,outcrop(p,rock,fine,fiber),stone);
	// Angular exposures shed snow. Snow drifts under broken lips and
	// in channels. Leave a dark line of trees below the windward face.
	float aspect=dot(d,vec2(.187,.141));
	float altitude_gain=world.y*.000291;
	float wind=incline*.53+stone*.235+fiber*.179+.43*(rock.b-.54)+aspect*.75;
	float lodge=smoothstep(.19,.881,rock.a+altitude_gain-.153*wind);
	float ice=smoothstep(733.,961.,world.y+130.*lodge-216.*wind);
	if(rs_region==4 || snowing) {
		float pine=woods*(1.-smoothstep(147.,404.,world.y+fiber*79.));
		float sticking=1.-smoothstep(.456,1.208,wind-.57*lodge+.047*far);
		float drift=smoothstep(21.,269.,world.y+105.*fiber+36.*rock.a);
		ice=sticking*(1.-pine*(.668-.49*drift))*(.87+.13*drift);
		if(rs_region!=4) ice*=.81;
	}
	vec3 snow=mix(vec3(.424,.497,.583),vec3(.746,.786,.833),lodge*.77+.16);
	cavity=mix(.963,clamp(1.141-rock.a*.53+.061*fiber,.47,1.),far);
	albedo=mix(albedo,snow,ice);
	return albedo*clamp(1.+fiber*(.98-.47*ice)+.24*(fine.g-.5),.52,1.68)*(1.-.17*wetness);
}

// A long sight line passes through less air when it climbs toward a
// crest. Increase blue extinction in folded valleys and the cool shade.
vec3 veil(vec3 light,vec3 view,float distance,float clear) {
	float cloud=ridge_key.w;
	float dry=float(rs_region==3);
	float sun=valley_sun.y;
	float day=smoothstep(-.163,.193,sun);
	float dawn=1.-smoothstep(8.,12.,valley_sun.w);
	float dawn_or_dusk=smoothstep(-.158,.037,sun)*(1.-smoothstep(.04,.392,sun));
	float beam=pow(max(.0,dot(view,valley_sun.xyz)),5.);
	float height=max(.0,world.y*.76+valley_lens.y*.24);
	float bound=exp(-height*.0043);
	float near=exp(-height*.0194);
	float path=distance*(.000015+.000029*cloud+(.000033+cloud*.000128)*bound+(.000051+cloud*.000164)*near);
	path*=1.+(.52+.55*dawn)*dawn_or_dusk+.34*beam;
	vec3 tau=exp(-vec3(.962,.991,1.052)*path);
	vec3 tint=mix(vec3(.665,.812,1.164),vec3(.951,.971,1.),cloud);
	tint=mix(tint,vec3(1.16,1.01,.87),dry*.74);
	tint=mix(tint,vec3(1.04,.864,.741),dawn_or_dusk*(.67+.33*beam));
	vec3 fog=ridge_air.xyz*mix(vec3(1.),tint,smoothstep(982.,2893.,distance)*day);
	fog+=vec3(.237,.144,.096)*dawn_or_dusk*beam;
	vec3 scene=light*tau+fog*(1.-tau);
	// At dawn or in wet weather the inversion catches a lit rim against
	// the upper slopes. The command field stays below the cloud belt.
	float wet=max(dawn_or_dusk*(.53+.47*dawn),cloud);
	if(ridge_fill.w>.5 && wet>.04 && world.y>47.) {
		vec2 drift=vec2(.57,-.23)*field_time;
		float cap=texture(bank,(world.xz-drift)/2187.).r;
		float tear=texture(bank,(world.xz-.57*drift+world.y*vec2(-.53,.335))/807.).r;
		float high=texture(bank,(world.xz+drift*.277+world.y*vec2(.78,.913))/243.).r;
		float center=137.+89.*cap+34.*tear+125.*cloud;
		float envelope=(world.y-center)/(57.+51.*cap+24.*tear);
		float edge=exp(-envelope*envelope);
		float fleece=smoothstep(.123,.773,.86*cap+.638*tear+.263*high);
		float weight=wet*edge*fleece*smoothstep(47.,114.,world.y);
		vec3 scatter=mix(fog,vec3(.563,.587,.604),(.298+.135*clear)*day);
		scatter+=vec3(.316,.141,.061)*beam*dawn_or_dusk;
		scene=mix(scene,scatter,weight*(.41+.239*beam));
	}
	return scene;
}

void fragment() {
	vec2 p=world.xz;
	float w=max(abs(p.x),abs(p.y));
	float far=smoothstep(1335.,1750.,w);
	vec4 wood=texture(mosaic,p/3200.+.5);
	vec4 fine=texture(mosaic,p/1041.+.18);
	vec4 rock=bedrock(p);
	vec2 d=mix(low_grade,spurs(p),smoothstep(1374.,1418.,w));
	d+=far*vec2(wood.a-.5,fine.a-.5)*(.28+.44*rock.b);
	vec3 n=normalize(vec3(d.x,1.,d.y));
	NORMAL=(VIEW_MATRIX*vec4(n,.0)).xyz;
	float open;
	vec3 albedo=mineral(p,d,rock,wood,fine,far,open);
	vec3 path=world-valley_lens.xyz;
	float dist=length(path);
	float sunlit=smoothstep(-.22,.31,shelter);
	float diffuse=max(.0,dot(n,ridge_sun.xyz));
	vec3 fill=ridge_fill.rgb*(.59+.49*n.y)*open;
	vec3 beam=ridge_key.rgb*(ridge_sun.w/PI)*diffuse*mix(.093,1.,sunlit);
	vec3 light=albedo*(fill+beam);
	ALBEDO=veil(light,path/dist,dist,sunlit);
}
