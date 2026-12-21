shader_type spatial;
// [FICTIONAL] The corrugated hose is one continuous tube between the
// live oxygen mask socket and the pilot's chest strap.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
instance uniform vec3 valve;
instance uniform vec3 bow;
instance uniform vec3 bend;
instance uniform vec3 chest;

void vertex(){
	float t=VERTEX.z;
	vec3 a=mix(valve,bow,t);
	vec3 b=mix(bow,bend,t);
	vec3 c=mix(bend,chest,t);
	vec3 p=mix(a,b,t);
	vec3 q=mix(b,c,t);
	vec3 axis=normalize(q-p);
	// Route the tube mostly down in the pilot's frame. A fallback axis
	// keeps the ribs finite on the last bend into the harness.
	vec3 guide=abs(axis.x)>.961?vec3(0.,0.,1.):vec3(1.,0.,0.);
	vec3 x=normalize(cross(axis,guide));
	vec3 y=cross(axis,x);
	vec3 side=x*VERTEX.x+y*VERTEX.y;
	VERTEX=mix(p,q,t)+side;
	NORMAL=normalize(x*NORMAL.x+y*NORMAL.y+axis*NORMAL.z);
}

void fragment(){
	float joint=1.-smoothstep(.013,.024,min(UV.y,1.-UV.y));
	vec3 cloth=vec3(.029,.031,.024)*(.506+COLOR.r*.916);
	ALBEDO=mix(cloth,vec3(.105,.102,.087),joint);
	ROUGHNESS=.574-.137*joint-.128*COLOR.r;
	METALLIC=.039+.436*joint;
	SPECULAR=.307;
}
