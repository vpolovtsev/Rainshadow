shader_type sky;
// [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

uniform sampler2D photograph : filter_linear, repeat_enable;
uniform sampler2D weather_layer : filter_linear, repeat_enable;
uniform float cloud;
uniform vec3 key;
uniform float daylight;
uniform float warmth;

void sky() {
	vec3 ray = EYEDIR;
	float elevation = asin(clamp(ray.y, -1., 1.));
	float rel = atan(ray.z * key.x - ray.x * key.z, dot(ray.xz, key.xz));
 	// Exclude both photographed skylines. A smooth rational warp aligns
 	// the bright patch at noon without crushing clouds into a dusk stripe.
 	float altitude = asin(clamp(key.y, 0., 1.));
 	float high = .5 * PI;
 	float lift = max(0.,elevation);
 	float tilt = max(.52,altitude);
 	vec2 anchor = vec2(.836,.606);
 	vec2 k = (anchor-.102)*(high-tilt)/(tilt*(high-anchor));
 	vec2 angle = .102+(high-.102)*k*lift/(high+(k-1.)*lift);
 	vec2 sky_uv = vec2(.595 + rel / TAU, .5 - angle.x / PI);
 	vec2 cloud_uv = vec2(.4666 + rel / TAU, .5 - angle.y / PI);
 	float sun_up = smoothstep(.24,.52,altitude);
 	vec3 sky_light = min(texture(photograph, sky_uv).rgb, vec3(mix(.79,13.,sun_up)));
 	vec3 overcast = texture(weather_layer, cloud_uv).rgb * .47;
	vec3 c = mix(sky_light, overcast, cloud);
	// Clear high sky retains more blue than the sunward, dusty horizon.
	float open_air = smoothstep(-.019,.149,ray.y)*(1.-cloud)*(1.-warmth);
	c *= mix(vec3(1.),vec3(.625,.822,1.127),open_air);
	c *= mix(vec3(1.), vec3(1.22,.77,.54), warmth * (1. - .48 * cloud));
	float alignment = clamp(dot(key, ray), 0., 1.);
	c += vec3(1.,.65,.37) * pow(alignment, 14.) * warmth * (1.-cloud);
	c += vec3(.29,.242,.182) * pow(alignment, 36.) * (1.-cloud);
	vec3 disc = (1. - cloud) * vec3(8.,7.2,6.3) * smoothstep(.999980,.999993,alignment);
	vec3 night = vec3(.022,.031,.058) + .043 * overcast.bgr;
 	float veil = 1.-smoothstep(-.034,.114,ray.y);
 	vec3 mist = mix(vec3(.68,.76,.85),vec3(.94,.626,.417),warmth*(1.-.66*cloud));
 	vec3 result = mix(night, mix(c,mist,.83*veil)+disc, daylight);
	float horizon = smoothstep(-.48,.014,ray.y);
	vec3 lower_dome = vec3(.079,.086,.057) * (.13 + daylight);
	COLOR = mix(lower_dome, result, horizon);
}
