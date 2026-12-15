shader_type spatial;
// [FICTIONAL] Presentation rig, movement and surface response use game values.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, sss_mode_skin;

#include "res://code/people/yarn.gdshaderinc"

global uniform float wetness;
global uniform float field_time;
// [FICTIONAL] Each leg has an independent saturation line. Time advances
// with the field so a paused comparison holds the same damp cloth.
instance uniform vec4 water_marks = vec4(0.,0.,-100.,-100.);
instance uniform float tint_glass = 0.0;
// [FICTIONAL] Angle of the outside and inside tabs in shoulder space.
// The sewing program records each tab's length and distance from its root.
instance uniform vec4 strap_swing = vec4(0.);
uniform sampler2D canvas : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float effort = .0;
// [FICTIONAL] People inside a cab stay under the roof during rain.
instance uniform float sheltered = .0;
instance uniform float page_focus = 0.0;
instance uniform vec3 cadence = vec3(0., .1, 1.);
uniform sampler2D print_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D fibres : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D finish : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 dye : source_color;
uniform sampler2D portraits : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D skin_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 iris_dye;
uniform float portrait;

varying float exposure;
varying float splash;
varying float wet_edge;
varying float damp;

// UV2 tags the skin. Both UV sets follow the same projection so the normal
// field follows the displaced surface through every pose of the head.
vec2 face_uv(vec2 uv) {
	vec2 tile = vec2(mod(portrait,5.),floor(portrait*.2));
	return (clamp(uv,vec2(.02),vec2(.98))+tile)*vec2(.2,.25);
}

// [FICTIONAL] Orbit geometry. The first UV set has a one-tile offset
// on each corneal dome. The second set always retains the skin projection.
// Outside of the near view the frame has no visible screen-sized effect.
instance uniform vec4 head_frame = vec4(0.,0.,0.,1.);
varying vec2 orbit;
varying float globe;

vec3 head_vector(vec3 local_axis) {
	vec3 a=head_frame.xyz;
	return local_axis+2.*cross(a,cross(a,local_axis)+head_frame.w*local_axis);
}

float blink(float t) {
	return smoothstep(.0,.066,t) * (1. - smoothstep(.086,.201,t));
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
	return blink(t-2.95-seed*.19)+blink(t-5.93)+blink(t-10.09+seed*.21);
}

// Shift the curved lid margin over the eye in head space. Both corners
// stay pinned. Ease the lower margin up as the upper one comes down.
vec3 lid_motion(vec2 p,float clock) {
	float side=sign(p.x);
	float a=abs(p.x)-35.6;
	float b=p.y+side*.4;
	float middle=-1.16-.133*a;
	float upper=1.-smoothstep(middle-.45,middle+.35,b);
	float gap=clamp(1.-.00319*a*a,.0,1.);
	float taper=1.-smoothstep(9.56,14.4,abs(a));
	float hold=taper*(1.-smoothstep(3.6,10.8,abs(b-middle)));
	float roll=closed_eye(clock,side);
	float intent=clamp(.37*sin(.93*clock)+.59*sin(portrait*2.38+side*.57),-1.,1.);
	float up=-(1.17-.68*intent);
	float down=1.34-.26*intent;
	float rise=mix(down,up,upper)*hold;
	float travel=gap*(5.21+down-up-.25);
	float close=mix(-1.08,travel,upper);
	float margin=smoothstep(4.,10.,a)*(1.-smoothstep(10.,14.,a));
	float reading=page_focus*(1.-roll)*mix(.33,2.58,upper)*gap;
	float shift=rise+reading*hold+roll*(close+margin*(1.74*upper-.47))*hold;
	float protrude=hold*(.31+(2.17+.67*margin)*roll+.28*upper);
	float width=side*.191*a*(1.-smoothstep(10.,22.,abs(a)))*(1.-smoothstep(3.6,11.,abs(b-middle)));
	return vec3(width,shift,protrude);
}

// [FICTIONAL] The free ends bend about a horizontal axis. Turn the cloth
// frame through the same arc to keep the contact highlight on the fold.
vec3 bent_frame(vec3 v,vec3 a,float bend,float back) {
	vec3 across=cross(a,v);
	return v+bend*across+back*cross(a,across);
}

void vertex() {
	pattern=CUSTOM0;
	if (pattern.w>7.015 && pattern.w<7.3) {
		float length_m=(pattern.w-7.)*.915;
		float t=COLOR.a;
		vec2 angle=mix(strap_swing.xy,strap_swing.zw,step(.0,pattern.x));
		// Integrate a circular bend. The slope at the sewn end stays
		// fixed. Raising the tip as it swings keeps the length close.
		angle.y=max(-.109,angle.y);
		float arc=dot(angle,angle)*t*t;
		vec3 axis=vec3(-angle.y,.0,angle.x)*t;
		float bend=1.-arc*(.1666667-.0083333*arc);
		float back=.5-arc*(.0416667-.00138889*arc);
		NORMAL=bent_frame(NORMAL,axis,bend,back);
		TANGENT=bent_frame(TANGENT,axis,bend,back);
		BINORMAL=bent_frame(BINORMAL,axis,bend,back);
		VERTEX.xz+=length_m*t*t*angle*(.5-arc*.0416667);
		VERTEX.y+=length_m*t*arc*(.1666667-arc*.0083333);
	}
	orbit=UV2*256.-vec2(128.,77.);
	globe=step(1.1,UV.x);
	if (UV2.x > .04 && COLOR.a > .0) {
		if (globe>.5) {
			float seal=closed_eye(field_time+cadence.x,sign(orbit.x));
			VERTEX+=head_vector(vec3(.0,.0,.00068*seal));
		} else if (abs(abs(orbit.x)-35.6)<22. && abs(orbit.y)<14.) {
			vec3 offset=lid_motion(orbit,field_time+cadence.x);
			orbit+=offset.xy;
			VERTEX+=head_vector(-offset)*.000929;
		}
		float contour = textureLod(portraits, face_uv(UV2), 0.).a;
		VERTEX += NORMAL * (COLOR.a * (contour * 255. - 128.) / 16000.);
		// Release the jaw with the exhale, below the upper lip. The shell
		// and headgear carry no portrait coordinates and remain rigid.
		float breath = (field_time + cadence.x) * (1.26 + cadence.y*4.4);
		vec2 mm = UV2 * 256. - vec2(128.,77.);
		float jaw = smoothstep(74.,89.,mm.y)*(1.-smoothstep(21.,70.,abs(mm.x)));
		VERTEX -= head_vector(vec3(.0,1.,.0)) * COLOR.a * jaw * (.00091 + .00115*sin(breath) - .00021*sin(2.*breath));
	}
	float up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	exposure = wetness * (1.-sheltered) * (.25 + .75 * smoothstep(-.28, .94, up));
	splash = 1. - smoothstep(.06, .34, VERTEX.y);
	float elevation = max(0.,(abs(UV2.y-.5)-.041)/.55);
	vec2 stain = UV2.y>.5 ? water_marks.xz : water_marks.yw;
	wet_edge = elevation-stain.x;
	damp = step(.001,stain.x)*(1.-smoothstep(3.,21.,field_time-stain.y));
}

// [FICTIONAL] Local iris pigment and lashes. Light is reflected through
// ALBEDO, so even the catchlight goes dark in an unlit room.
vec3 expression(vec3 base, vec2 p, float clock, float span, float view_x, inout float gloss) {
	float side=sign(p.x);
	float a=abs(p.x)-35.6;
	float b=p.y+side*.4;
	float shut=closed_eye(clock,side);
	float first=mod(clock*(.83+1.8*cadence.y),12.8);
	float lid=clamp(1.-a*a*.0059,.0,1.);
	float intent=clamp(.37*sin(.93*clock)+.59*sin(portrait*2.38+side*.57),-1.,1.);
	float down=mix(2.66-.23*intent,1.48,shut);
	float low=(down+.33*page_focus*(1.-shut))*lid-.113*a;
	float high=mix((-4.77+.56*intent+2.58*page_focus)*lid-.12*a,low-.14,shut);
	float rim=1.-smoothstep(11.,15.1,abs(a));
	float arc=b-high;
	float underside=b-low;
	float tear=1.-smoothstep(.115,.62+span*.37,abs(underside+.05));
	float crease=1.-smoothstep(.16,1.38+span*.33,abs(arc+3.21));
	float lash=1.-smoothstep(.24,1.62+span*.28,abs(arc+.17));
	float corner=1.-smoothstep(.42,3.961,length(vec2(a+11.29,b-.52)));
	if(globe<.5){
		float pad=smoothstep(-3.4,-1.51,arc)*(1.-smoothstep(-1.57,-.16,arc));
		float thread=smoothstep(.06,.86,sin(a*4.7+arc*.86+sin(a*1.76)));
		float fine=thread*pad*(1.-smoothstep(.38,.87,span))*.16;
		float lower=1.-smoothstep(.32,1.91,abs(underside-.78));
		base*=1.+rim*(.111*pad-.36*crease*(1.-shut)-.21*tear-.66*lash-fine+.14*lower);
		base+=vec3(.027,.012,.01)*rim*lower*(1.-shut);
		gloss=.21*tear*rim*(1.-shut);
		base=mix(base,vec3(.188,.069,.061),corner*.62);
		return base;
	}
	vec2 look=fixation(first,clock);
	// The map reader follows a line, then lifts his eyes before his chin.
	look=mix(look,vec2(sin(clock*2.87)*1.36,3.26-.23*cos(clock*5.21)),page_focus);
	vec2 q=vec2(a*side,b)-look+vec2(side*.29,.44);
	float r=length(q);
	float angle=atan(q.y,q.x+.0001);
	float pupil=2.068+.161*sin(portrait*1.32)+.072*sin(clock*.921);
	float wave=angle*21.+portrait*7.8+.6*sin(angle*6.+r*.73);
	float spoke=sin(wave)+.54*cos(2.36*wave-.16*r)+.43*sin(5.*wave+side);
	float fibers=1.+spoke*.16*(1.-smoothstep(.221,.89,span));
	float core=1.-smoothstep(2.62,4.33,r);
	float band=smoothstep(2.48,3.93,r)*(1.-smoothstep(3.94,5.58,r));
	vec3 iris=iris_dye*fibers*(.38+.48*band+.27*smoothstep(-1.,3.6,q.y));
	iris=mix(iris,iris*vec3(.93,.67,.41)+vec3(.038,.012,.004),core);
	iris*=1.-.76*smoothstep(4.49,5.42,r);
	iris=mix(vec3(.0033,.0026,.0024),iris,smoothstep(pupil-span,pupil+span,r));
	float angle_fade=smoothstep(4.,13.8,abs(a));
	vec3 white=mix(vec3(.52,.486,.457),vec3(.207,.137,.124),angle_fade);
	white+=vec3(.023,.014,.018)*sin(q.y*2.+a*.52)*angle_fade;
	vec3 eye=mix(iris,white,smoothstep(5.57-span,5.66+span,r));
	eye=mix(eye,vec3(.224,.083,.064),corner*.86);
	float shade=(.36+.55*smoothstep(.22,4.28,arc))*(.65+.35*smoothstep(-.06,1.46,-underside));
	eye*=shade;
	vec2 glint=q-vec2(-1.71+view_x*1.39,-1.22);
	float point=1.-smoothstep(.128,.758+span*.31,length(glint));
	float sky_arc=length((glint+vec2(-.54,.18))*vec2(.348,1.21));
	float sheen=1.-smoothstep(.08,1.03+span*.27,sky_arc);
	eye+=vec3(.63,.68,.72)*(.96*point+.214*sheen)*smoothstep(.17,1.62,arc);
	eye+=vec3(.12,.116,.108)*tear*(.49+.41*sin(1.72*a));
	// Soften only the corner against the pink return of the lid.
	eye=mix(eye,base*.67,smoothstep(10.,12.7,abs(a))*.79);
	gloss=.92;
	return mix(eye,base*.42,smoothstep(.79,.99,shut))*(1.-.38*rim*lash);
}

void fragment() {
	if (UV2.x > .04) {
		float clock = field_time + cadence.x;
		vec2 p = UV2*256. - vec2(128.,77.);
		vec2 uv = UV2;
		// A slight asymmetric brow raise as the gaze crosses the horizon.
		float glance = mod(clock*(.83+1.8*cadence.y),12.8);
		float brow = (smoothstep(5.94,6.31,glance)-smoothstep(6.81,7.78,glance));
		brow *= 1.-smoothstep(3.,17.,abs(p.y+15.));
		brow *= 1.-smoothstep(16.,33.,abs(p.x+cadence.z*34.));
		uv.y += .0058*brow;
		// Lower lip releases slightly with the exhale. Keep the upper lip and
		// the corners pinned. Move colour and relief together, not the seam alone.
		if (abs(p.x)<28. && abs(p.y-78.)<16.) {
			float exhale = .5+.5*sin(clock*(1.26+cadence.y*4.4));
			float lower = smoothstep(72.,76.6,p.y)*(1.-smoothstep(81.,94.,p.y));
			uv.y -= exhale*lower*(1.-smoothstep(6.,28.,abs(p.x)))*.0042;
		}
		vec2 tile = face_uv(uv);
		vec3 pigment = texture(portraits,tile,-.28).rgb;
		vec4 finish_sample = texture(skin_map,tile);
		vec3 relief = finish_sample.rgb;
		if (COLOR.a < .999) {
			vec3 under = textureLod(portraits,face_uv(vec2(.75,.13)),4.).rgb;
			pigment = mix(under*.82,pigment,COLOR.a);
		}
		float cornea = 0.;
		float span = clamp(.56*fwidth(p.x),.21,1.81);
		if (COLOR.a > .8 && abs(abs(p.x)-35.3)<17. && abs(p.y)<13.) {
			pigment = expression(pigment,orbit,clock,span,dot(VIEW,TANGENT),cornea);
		}
		// [FICTIONAL] Perspiration follows sustained motion and dries gradually.
		// Broken glints appear at the temple, bridge and under the brim.
		float beads=finish_sample.a*COLOR.a*(1.-cornea)*clamp(effort+wetness*(1.-sheltered),.0,1.);
		float heat=effort*(1.-cornea)*(1.-smoothstep(9.,39.,length(vec2(abs(p.x)-42.,p.y-31.))));
		ALBEDO=pigment*COLOR.rgb*vec3(1.+.067*heat,1.-.036*heat,1.-.043*heat)*(1.-exposure*.084-.093*beads);
		// Warm, broad red diffusion with a tighter green and blue return.
		// Stop at the tear line, dry whiskers, cloth and the distant LOD.
		float distance_m = max(.3, -VERTEX.z);
		float tissue = (1.-cornea)*(1.-.76*smoothstep(.68,.82,relief.z));
		float radius = .24 * abs(PROJECTION_MATRIX[1][1])/distance_m;
		SSS_STRENGTH = min(.95,radius)*tissue*(1.-smoothstep(11.,17.,distance_m));
		NORMAL_MAP = vec3(relief.xy,1.);
		NORMAL_MAP_DEPTH = COLOR.a*(1.-cornea);
		// A mirror smooth eye under the brim would reflect the whole sky
		// across a few pixels. Keep the limbal ring readable through that lobe.
		ROUGHNESS = mix(max(.37,mix(.71,relief.z,COLOR.a)-exposure*.075),.369,cornea);
		ROUGHNESS = max(.221,ROUGHNESS-.393*beads);
		SPECULAR = mix(.285+exposure*.061,.167,cornea)+.266*beads;
		METALLIC = 0.;
		RIM = 0.;
	} else {
		SSS_STRENGTH = 0.;
		vec3 cloth = texture(print_map,UV).rgb*dye;
		float matte = texture(finish,UV).r;
		float nap = smoothstep(.674,.837,matte);
		float glass = tint_glass*float(UV.x>.959 && UV.x<.979);
		vec3 relief=texture(fibres,UV).rgb;
		// The canvas has a physical seam and its own charts. The narrow
		// bands in the old sheet now supply dye, never a whole pocket.
		if (pattern.w>7.75) {
			float tag=floor(pattern.w+.5);
			float trim=tag==8. ? 0. : (tag==10. ? 5. : 1.);
			vec3 ink=textureLod(print_map,vec2((1747.+40.*trim)/2048.,.716),2.).rgb;
			vec4 cotton=texture(canvas,UV);
			if(tag==11.) {
				vec2 cut=(vec2(1032.,1745.)+vec2(333.,292.)*UV.yx)/2048.;
				ink=mix(ink,texture(print_map,cut).rgb,.53);
			}
			cloth=ink*dye*clamp(.79+1.87*(cotton.b-.5),.29,1.26);
			relief=vec3(cotton.rg,1.);
			matte=cotton.a;
			nap=.88;
		} else if(pattern.w>5.75 && pattern.w<6.45) {
			vec4 seam=texture(canvas,UV);
			float tooth=step(6.24,pattern.w);
			cloth=mix(vec3(.028,.027,.023),vec3(.076,.064,.041),tooth)*(.53+1.04*seam.b);
			relief=vec3(mix(vec2(.5),seam.rg,.29),1.);
			matte=.527-.109*tooth+.24*(seam.a-.76);
			nap=.0;
		} else if ((pattern.w>3.65 && pattern.w<3.96) || (pattern.w>7.015 && pattern.w<7.3)) {
			// Keep the original lengthwise yarn. Add a narrow running stitch
			// and rub the dye out of the edge and shorter high spots.
			vec2 band=UV*2048.-vec2(1730.,1036.);
			float u=mod(band.x,40.)/34.;
			float across=min(u,1.-u);
			float width=max(.013,fwidth(u)*.537);
			float border=1.-smoothstep(.01,.052+width,across);
			float stitch=1.-smoothstep(.011,.026+width,abs(across-.095));
			float repeat=band.y*.205;
			float row=1.-smoothstep(.247,.383,abs(fract(repeat)-.5));
			float thread=stitch*row*(1.-smoothstep(.19,.66,fwidth(repeat)))*(1.-smoothstep(.037,.26,width));
			vec4 grain=texture(canvas,vec2(pattern.x*1.77+pattern.z*1.23,pattern.y*3.14));
			vec3 ink=textureLod(print_map,vec2(1787./2048.,.716),2.).rgb*dye;
			cloth=mix(cloth,ink,.461)*clamp(.591+1.23*(grain.b-.5),.24,.89);
			cloth*=1.+.31*border+.518*thread;
			relief.xy=clamp(relief.xy+.29*(grain.xy-.5),vec2(.079),vec2(.916));
			matte=.728-.107*border;
			nap=.77;
		}
		// A single bind-space field crosses each printed patch. Preserve
		// the existing normal map under the smaller woven relief.
		if (pattern.w>2.5) {
			vec3 px=dFdx(pattern.xyz);
			vec3 py=dFdy(pattern.xyz);
			vec3 dx=dFdx(VERTEX);
			vec3 dy=dFdy(VERTEX);
			if (pattern.w>4. && pattern.w<5.5) {
				// Fan, length and palm depth were measured before the hand
				// curled around the timber. Two separate glove panels share a
				// turned side seam so the back does not show through the palm.
				vec2 uv=(pattern.xy+vec2(.12,.044))/vec2(.48,.272);
				float palm=smoothstep(-.016,.006,pattern.z);
				vec4 back=texture(gloves,uv);
				vec4 inner=texture(gloves,uv+vec2(.5,0.));
				vec4 surface=mix(back,inner,palm);
				float welt=1.-smoothstep(.00072,.00234+fwidth(pattern.z),abs(pattern.z+.006));
				float cuff=smoothstep(.004,.045,pattern.y);
				float age=fract(portrait*.342+cadence.y*6.);
				vec3 suede=mix(vec3(.092,.062,.036),vec3(.223,.156,.091),age);
				suede*=mix(vec3(.77,.71,.68),vec3(1.14,1.11,1.06),cuff);
				suede*=mix(1.,.791,palm);
				vec3 worked=suede*clamp(.99+2.07*(surface.b-.5),.242,1.99);
				worked*=1.-.25*welt;
				cloth=mix(cloth,worked,.846);
				vec3 slope=vec3(surface.rg*2.-1.,0.);
				vec2 bump=laid_slope(slope,px,py,dx,dy,TANGENT,BINORMAL);
				relief=vec3(clamp(vec2(.5)+.37*bump+.119*(relief.xy-.5),vec2(.09),vec2(.91)),1.);
				matte=mix(matte,surface.a,.86);
				nap=.34;
			} else if (-VERTEX.z<10. && nap>.01 && glass<.01) {
				vec3 slope;
				vec4 yarn=thread_detail(pattern.xyz,px,py,slope);
				float close=nap*(1.-smoothstep(4.8,10.,-VERTEX.z));
				vec2 bump=laid_slope(slope,px,py,dx,dy,TANGENT,BINORMAL);
				relief.xy=clamp(relief.xy+close*bump*.31,vec2(.025),vec2(.975));
				cloth*=1.+close*.74*(yarn.b-.51);
				matte+=close*.58*(yarn.a-.76);
			}
		}
		cloth = mix(cloth,vec3(.145,.105,.066),splash*.24);
		// The hem uses the bind height. Lifting a knee carries the water
		// with that panel, including irregularities along the weave.
		float wicking = .005*sin(151.*UV.x+89.*UV.y)+.006*(matte-.7);
		float soaked = damp*(1.-smoothstep(-.023,.026,wet_edge+wicking));
		cloth *= mix(vec3(1.),vec3(.435,.409,.382),soaked);
		ALBEDO = mix(cloth*COLOR.rgb*(1.-exposure*.28),vec3(.012,.022,.023),glass*.82);
		NORMAL_MAP = relief;
		NORMAL_MAP_DEPTH = (1.+nap*.14)*(1.-glass*.96);
		ROUGHNESS = mix(clamp(matte-exposure*.18-.166*soaked,.218,.98),.154,glass);
		SPECULAR = mix(.286+exposure*.11+soaked*.082,.51,glass);
		METALLIC = .18*glass;
		// Short cotton fibres scatter at a grazing angle. Less on smooth
		// fittings, and less when rain lays the nap against the cloth.
		RIM = (.034+.142*nap)*(1.-glass)*(1.-.56*exposure)*(1.-.81*soaked);
	}
	RIM_TINT = .79;
	ALBEDO *= 1.-.306*sheltered;
	SPECULAR *= 1.-.27*sheltered;
}
