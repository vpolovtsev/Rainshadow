shader_type sky;
// [FICTIONAL] The view and lighting share one atmosphere. Radiance updates
// are throttled separately, while the visible sun and clouds move each frame.
#include "res://code/atmos/airlight.gdshaderinc"
#include "res://code/atmos/orbit.gdshaderinc"
#include "res://code/atmos/banks.gdshaderinc"
uniform vec4 exposure_key;

void sky() {
	vec3 ray=EYEDIR;
	vec4 calendar=AT_CUBEMAP_PASS ? exposure_key : valley_sun;
	vec3 sun=calendar.xyz;
	float day=smoothstep(-.152,.163,sun.y);
	float night=1.-smoothstep(-.204,-.014,sun.y);
	float alignment=dot(ray,sun);
	float footprint=clamp(max(length(dFdx(ray)),length(dFdy(ray))),.000025,.015);
	vec4 direct=atmospheric_path(ray,sun);
	float sand=float(abs(valley_lens.w-3.)<.1);
	vec3 sky_light=twilight(direct.rgb,ray,sun,1.-cloud,sand);
	if(ray.y>.0 && night>.0 && !AT_CUBEMAP_PASS) {
		sky_light+=night*night_dome(ray,sun,calendar.w,footprint);
	}
	float gap=.0;
	vec3 sky_and_air=cloud_layers(ray,valley_lens.xyz,sun,sky_light,direct.a,footprint,gap);
	float separation=length(ray-sun);
	float circle=1.-smoothstep(.0052-footprint,.0052+footprint,separation);
	float reach=smoothstep(-.017,.022,sun.y);
	float bright=pow(max(.0,alignment),34.)*.247+.891*exp(-separation*33.);
	float shine=gap*reach*clamp(.19+2.3*direct.a,.0,1.);
	vec3 sunlight=mix(vec3(1.,.49,.194),vec3(1.,.911,.762),smoothstep(.0,.371,sun.y));
	sky_and_air+=sunlight*(shine*(bright+(AT_CUBEMAP_PASS ? 2. : 37.)*circle));
	vec3 dark=vec3(.079,.086,.057)*(.123+day);
	COLOR=mix(dark,min(sky_and_air,vec3(46.)),smoothstep(-.26,.014,ray.y));
}
