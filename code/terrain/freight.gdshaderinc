// [FICTIONAL] Distance to rolled service paving. The freight camera,
// loose cobbles and terrain use the same transfer apron and road width.
uniform vec2 freight_yard;

vec4 rs_service(vec2 p) {
	if (dot(freight_yard,freight_yard)<.01) return vec4(1e3);
	vec2 forward = -normalize(freight_yard);
	vec2 local = vec2(dot(p-freight_yard,forward),dot(p-freight_yard,vec2(-forward.y,forward.x)));
	float depot = max(abs(local.x)-10.17,abs(local.y)-9.62);
	float freight = max(abs(local.y)-3.76,max(-local.x,local.x-length(freight_yard)));
	float berth=max(abs(local.x-length(freight_yard)+25.64)-3.66,abs(local.y+3.47)-2.11);
	float paving = min(berth,min(depot,min(freight,length(p)-11.86)));
	return vec4(local,freight,paving);
}
