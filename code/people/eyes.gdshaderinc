// [FICTIONAL] Orbit geometry. The first UV set has a one-tile offset
// on each corneal dome. The second set always retains the skin projection.
// Outside of the near view the frame has no visible screen-sized effect.
instance uniform vec4 head_frame = vec4(0.,0.,0.,1.);
instance uniform vec3 startle_time = vec3(-100.,0.,0.);
varying vec2 orbit;
varying float globe;

vec3 head_vector(vec3 local_axis) {
	vec3 a=head_frame.xyz;
	return local_axis+2.*cross(a,cross(a,local_axis)+head_frame.w*local_axis);
}

float blink(float t) {
	return smoothstep(.0,.064,t) * (1. - smoothstep(.102,.222,t));
}

// Each fixation lands before the neck turns, then eases back as it catches
// up. The longer holds are paired with Walker.glance; small corrections and
// blink spacing differ per actor. Offsets are in the source head's mm.
vec2 fixation(float t, float clock) {
	float first = smoothstep(.38,.472,t)-smoothstep(1.68,1.76,t);
	first -= .63*(smoothstep(.55,.98,t)-smoothstep(1.79,2.16,t));
	float second = smoothstep(6.,6.103,t)-smoothstep(7.81,7.92,t);
	second -= .72*(smoothstep(6.14,6.75,t)-smoothstep(7.95,8.42,t));
	float small = smoothstep(.42,.57,sin(2.1*clock+portrait))-.5;
	return vec2(cadence.z*(first*2.85-second*3.2)+small*.84,
		-.47-.68*first+1.11*second+.32*sin(clock*1.17));
}

float closed_eye(float clock, float side) {
	float t=mod(clock*(.83+1.8*cadence.y)-.004*side,12.8);
	float seed=mod(portrait,5.);
	float routine=blink(t-2.95-seed*.19)+blink(t-5.93)+blink(t-10.09+seed*.21);
	if(startle_time.z<=0.) return routine;
	float age=(field_time-startle_time.x)*startle_time.y+.003*side;
	float press=smoothstep(0.,.041,age)-smoothstep(.117,.263,age);
	float ease=smoothstep(.164,.24,age)-smoothstep(.36,.718,age);
	float forced=max(press*min(1.,startle_time.z*2.3),ease*.42*startle_time.z);
	return max(routine,forced);
}

// [FICTIONAL] The reader follows a page with the head lowered. A slight
// change of height also follows a glance. Blink pressure overrides both.
float pressure(float clock,float side) {
	float attention=.131+.024*sin(.92*clock+.75*side)+.031*sin(portrait*1.226);
	float t=mod(clock*(.83+1.8*cadence.y),12.8);
	vec2 aim=fixation(t,clock);
	float rest=clamp(attention+.027*aim.y+.023*effort,.012,.22);
	return mix(mix(rest,.361,page_focus),1.,max(quiet_face,closed_eye(clock,side)));
}

// x is the lash type, y the proximity to a folded edge.
varying vec2 fringe;

uniform sampler2D irides : filter_linear_mipmap_anisotropic, repeat_disable;

// [FICTIONAL] The view-dependent sheen moves across the iris. It shares
// the ambient and direct lighting of the face, even under the brim.
vec3 expression(vec3 base,vec2 p,float clock,float span,vec2 view_side,inout float gloss) {
	float side=sign(p.x);
	float a=abs(p.x)-35.6;
	float b=p.y+side*.4;
	float t=mod(clock*(.83+1.8*cadence.y),12.8);
	float shut=pressure(clock,side);
	float lid=pow(max(.0,1.-a*a*.00582),.715);
	float seat=-.1*a;
	float seam=-.064*a+1.57*pow(lid,2.53);
	float low=mix(2.54*lid+seat,seam,shut);
	float high=mix(-4.57*lid+seat,seam,shut);
	float rim=1.-smoothstep(11.,14.5,abs(a));
	float arc=b-high;
	float under=low-b;
	float corner=1.-smoothstep(.34,3.48,length(vec2(a+11.52,(b-.76)*1.28)));
	float fade=1.-smoothstep(.31,1.11,span);
	if (globe<.5) {
		// Follow the actual narrow edge, even during a half blink.
		// Only the skin beyond the crease receives the broad brow tint.
		float station=1.-fringe.y;
		float lower=1.-smoothstep(-.35,.028,pattern.y);
		float fold=1.-smoothstep(.031,.126,abs(station-.46));
		float root=1.-smoothstep(.018,.154,abs(station-.055));
		float line=1.-smoothstep(.011,.068+span*.03,station);
		float edge=smoothstep(.019,.038,station)*(1.-smoothstep(.052,.13,station));
		float curl=smoothstep(.014,.197,station)*(1.-smoothstep(.211,.392,station));
		float vein=.5+.5*sin(2.67*a+sin(6.11*a)+b*.53+portrait);
		base*=1.+rim*(.161*curl-.298*fold*(1.-shut*.73)-.165*edge);
		base*=1.-.29*root*(1.-lower*.722)*rim-.279*line;
		base=mix(base,base*vec3(1.16,.806,.721),edge*.71+curl*.119);
		base=mix(base,vec3(.165,.051,.035),corner*.743);
		float wet=rim*lower*(1.-shut)*edge;
		// A broken strip of light follows the lip of the actual mesh.
		float thread=(1.-smoothstep(.006,.024+.017*span,abs(station-.031)))*lower*rim;
		float glint=pow(.5+.5*cos(a*1.76+view_side.x+sin(a*3.6)),3.);
		base+=vec3(.11,.081,.069)*wet*(.41+.86*vein*fade);
		base+=vec3(.527,.456,.437)*thread*(1.-shut)*(.149+.923*glint+.39*vein*fade);
		gloss=.333*wet+.177*corner;
		return base;
	}
	vec2 look=fixation(t,clock);
	look=mix(look,vec2(sin(clock*2.87)*1.36,3.16-.23*cos(clock*5.21)),page_focus);
	vec2 center=vec2(a*side,b);
	vec2 q=center-look+vec2(side*.25,.661)-view_side*vec2(.376,.267);
	float r=length(q);
	float angle=atan(q.y,q.x+.0001);
	// [FICTIONAL] Independent pigment, fibre paths and branching capillaries
	// for each identity. Turn the second pattern slightly in the other eye.
	float pupil=2.079+.171*sin(portrait*1.32)+.096*sin(clock*.921);
	float outer=5.562+.143*sin(6.77*portrait+.21*side);
	vec2 id=vec2(mod(portrait,5.),floor(portrait*.2));
	vec2 origin=vec2(384.,576.)*id;
	vec2 dims=vec2(1920.,2304.);
	vec2 sample_p=side>.0 ? vec2(.833*q.x-.553*q.y,.553*q.x+.833*q.y) : q;
	sample_p*=mix(2./pupil,5.61/outer,smoothstep(1.83,5.23,r));
	vec2 fibers=texture(irides,(origin+192.+clamp(sample_p*29.538,vec2(-183.),vec2(183.)))/dims).rg;
	float tone=clamp(fibers.r*2.096,.103,1.876);
	float warm=clamp(fibers.g*1.14,.0,1.);
	vec3 colorant=mix(iris_dye*vec3(1.07,.92,.82),iris_dye*vec3(1.17,.683,.34)+vec3(.033,.009,.002),warm);
	vec3 iris=colorant*tone*(.527+.393*smoothstep(-1.87,3.32,q.y));
	float rings=sin(13.*angle-r*.46)*.036+.021*sin(21.*angle+portrait);
	float lip=.092+span;
	iris*=.69+.31*smoothstep(1.87,2.34,r+rings);
	iris=mix(vec3(.0029,.0022,.0024),iris,smoothstep(pupil-lip,pupil+lip,r+rings));
	vec2 sclera=(center-look*.81)*vec2(side,1.)+vec2(.0,side*1.19);
	vec2 coat=texture(irides,(origin+vec2(192.,480.)+clamp(sclera*12.,vec2(-185.,-87.),vec2(185.,87.)))/dims).rg;
	float edge=smoothstep(4.,13.1,abs(a));
	vec3 white=mix(vec3(.379,.352,.319),vec3(.238,.134,.116),edge);
	white*=1.+.637*(coat.r-.5);
	white*=1.-1.39*fade*coat.g*vec3(.176,.734,.721);
	float mix_width=.376+span*.88;
	vec3 eye=mix(iris,white,smoothstep(outer-mix_width,outer+mix_width,r+rings));
	eye=mix(eye,vec3(.246,.073,.056),corner*.914);
	float shade=(.286+.666*smoothstep(.77,4.52,arc))*(.76+.21*smoothstep(.1,.99,under));
	eye*=shade;
	// A broad interrupted reflection across the upper dome and a crisp
	// secondary glint. Their travel differs from that of the moving pupil.
	vec2 at=center-.224*look-vec2(-1.42,-1.71)-view_side*vec2(2.05,1.08);
	float radial=length(at);
	float mask=1.-smoothstep(.139,.426+span*.19,radial+.044*sin(2.*angle+at.x*7.));
	float sky=length((at+vec2(-.23,.23))*vec2(.293,1.09));
	float overhang=sin(.87*a*a+1.14*at.y+sin(a*3.09+at.y)+.49*sin(a*7.11-at.y));
	float plane=(1.-smoothstep(.261,1.426+span,sky))*(.821-.217*smoothstep(.11,.86,overhang)*fade);
	float glimmer=1.-smoothstep(.052,.246+span*.36,length(at-vec2(.796,.303)));
	float horizon=1.-smoothstep(.0,.67+span,abs(at.y+.03*at.x*at.x-.977));
	horizon*=1.-smoothstep(1.7,5.41,abs(at.x));
	eye+=vec3(.541,.581,.673)*(1.37*mask+.314*plane+.274*glimmer+.054*horizon)*smoothstep(.13,1.19,arc);
	float edge_light=1.-smoothstep(.0,.29+span*.21,abs(under-.071));
	float gleam=.5+.5*sin(1.76*a+side+.81*view_side.x+sin(3.227*a));
	eye+=vec3(.091,.076,.069)*edge_light*(.072+.73*gleam*gleam)*(1.-shut)*rim;
	eye+=vec3(.265,.182,.164)*corner*pow(max(gleam,.0),5.)*(1.-shut);
	eye=mix(eye,base*.67,smoothstep(10.,13.1,abs(a))*.721);
	gloss=.864*(1.-smoothstep(.69,.974,shut));
	return mix(eye,base*.274,smoothstep(.814,.971,shut));
}
