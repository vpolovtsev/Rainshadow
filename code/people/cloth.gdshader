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
// [FICTIONAL] Outdoor loss. Ease the lid, jaw and gaze to rest.
instance uniform float quiet_face = 0.0;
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

#include "res://code/people/skin_detail.gdshaderinc"

#include "res://code/people/eyes.gdshaderinc"
#include "res://code/people/headwear.gdshaderinc"

instance uniform vec2 boom_follow=vec2(.0);

// [FICTIONAL] The free ends bend about a horizontal axis. Turn the cloth
// frame through the same arc to keep the contact highlight on the fold.
vec3 bent_frame(vec3 v,vec3 a,float bend,float back) {
	vec3 across=cross(a,v);
	return v+bend*across+back*cross(a,across);
}

void vertex() {
	pattern=CUSTOM0;
	if(pattern.w>25.5 && pattern.w<27.5) {
		// [FICTIONAL] Common bend for the foam, sleeves and paired
		// wires. Full travel on the foam and zero at the pivot.
		float reach=-pattern.z-.102;
		float u=pattern.w<26.5 ? 1. : smoothstep(.0,.079,reach);
		VERTEX+=head_vector(vec3(boom_follow*u,.0));
	}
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
	fringe=vec2(.0);
	if (UV2.x > .04 && COLOR.a > .0) {
		if (globe>.5 || pattern.w>11.8) {
			float clock=field_time+cadence.x;
			float seal=pressure(clock,sign(orbit.x));
			if (globe>.5) {
				VERTEX+=head_vector(vec3(.0,.0,.00152*seal*seal));
			} else {
				// Both endpoints are in the same bind chart as the skin.
				// Down in this chart is negative local Y. The head bone
				// turns the whole delta, including the projecting lash.
				float hair=float(pattern.w<13.8);
				fringe.x=hair*(pattern.w<12.8 ? 1. : -1.);
				fringe.y=(1.-hair)*clamp(1.-(pattern.w-14.)/.85,.0,1.);
				vec3 offset=pattern.xyz*seal;
				orbit+=offset.xy;
				VERTEX-=head_vector(offset)*.000915;
				vec3 axis=head_vector(vec3(1.,.0,.0))*offset.y*(-.044);
				NORMAL=bent_frame(NORMAL,axis,1.,.5);
				TANGENT=bent_frame(TANGENT,axis,1.,.5);
				BINORMAL=bent_frame(BINORMAL,axis,1.,.5);
			}
		}
		float contour = textureLod(portraits, face_uv(UV2), 0.).a;
		VERTEX += NORMAL * (COLOR.a * (contour * 255. - 128.) / 16000.)*(1.-abs(fringe.x));
		// Release the jaw with the exhale, below the upper lip. The shell
		// and headgear carry no portrait coordinates and remain rigid.
		float breath = (field_time + cadence.x) * (1.26 + cadence.y*4.4);
		vec2 mm = UV2 * 256. - vec2(128.,77.);
		float jaw = smoothstep(74.,89.,mm.y)*(1.-smoothstep(21.,70.,abs(mm.x)));
		VERTEX -= head_vector(vec3(.0,1.,.0)) * COLOR.a * jaw * (.00091 + (1.-quiet_face)*(.00115*sin(breath) - .00021*sin(2.*breath)));
	}
	float up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	exposure = wetness * (1.-sheltered) * (.25 + .75 * smoothstep(-.28, .94, up));
	splash = 1. - smoothstep(.06, .34, VERTEX.y);
	float elevation = max(0.,(abs(UV2.y-.5)-.041)/.55);
	vec2 stain = UV2.y>.5 ? water_marks.xz : water_marks.yw;
	wet_edge = elevation-stain.x;
	damp = step(.001,stain.x)*(1.-smoothstep(3.,21.,field_time-stain.y));
}

void fragment() {
	if (UV2.x > .04) {
		float clock = mix(field_time + cadence.x, .0, step(.999,quiet_face));
		vec2 p = UV2*256. - vec2(128.,77.);
		vec2 uv = UV2;
		// A slight asymmetric brow raise as the gaze crosses the horizon.
		float glance = mod(clock*(.83+1.8*cadence.y),12.8);
		float brow = (smoothstep(5.94,6.31,glance)-smoothstep(6.81,7.78,glance));
		brow *= 1.-smoothstep(3.,17.,abs(p.y+15.));
		brow *= 1.-smoothstep(16.,33.,abs(p.x+cadence.z*34.));
		uv.y += .0058*brow*(1.-quiet_face);
		// Lower lip releases slightly with the exhale. Keep the upper lip and
		// the corners pinned. Move colour and relief together, not the seam alone.
		if (abs(p.x)<28. && abs(p.y-78.)<16.) {
			float exhale = .5+.5*sin(clock*(1.26+cadence.y*4.4));
			float lower = smoothstep(72.,76.6,p.y)*(1.-smoothstep(81.,94.,p.y));
			uv.y -= (1.-quiet_face)*exhale*lower*(1.-smoothstep(6.,28.,abs(p.x)))*.0042;
		}
		vec2 tile = face_uv(uv);
		vec3 pigment = texture(portraits,tile,-.28).rgb;
		vec4 finish_sample = texture(skin_map,tile);
		vec3 relief = finish_sample.rgb;
		if (COLOR.a < .999) {
			vec3 under = textureLod(portraits,face_uv(vec2(.75,.13)),4.).rgb;
			pigment = mix(under*.82,pigment,COLOR.a);
		}
		if (COLOR.a>.8 && globe<.5 && abs(fringe.x)<.5 && -VERTEX.z<5.13) {
			skin_detail(p,uv,-VERTEX.z,1.-COLOR.a,pigment,relief);
		}
		float scalp=.0;
		if(pattern.w<3.5 && pattern.z>-.122) {
			scalp=nape_detail(pattern.xyz,VERTEX,TANGENT,BINORMAL,pigment,relief);
		}
		float cornea = 0.;
		float span=clamp(.511*max(fwidth(p.x),fwidth(p.y)),.041,1.81);
		if (COLOR.a > .8 && abs(abs(p.x)-35.3)<17. && abs(p.y)<13.) {
			pigment=expression(pigment,orbit,clock,span,vec2(dot(VIEW,TANGENT),dot(VIEW,BINORMAL)),cornea);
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
		float radius = .199 * abs(PROJECTION_MATRIX[1][1])/distance_m;
		SSS_STRENGTH = min(.95,radius)*tissue*(1.-smoothstep(11.,17.,distance_m));
		NORMAL_MAP = vec3(relief.xy,1.);
		NORMAL_MAP_DEPTH = max(scalp,COLOR.a)*(1.-cornea);
		// A mirror smooth eye under the brim would reflect the whole sky
		// across a few pixels. Keep the limbal ring readable through that lobe.
		ROUGHNESS = mix(max(.37,mix(.71,relief.z,COLOR.a)-exposure*.075),.369,cornea);
		ROUGHNESS = max(.221,ROUGHNESS-.393*beads);
		SPECULAR = mix(.285+exposure*.061,.167,cornea)+.266*beads;
		METALLIC = 0.;
		RIM = 0.;
		// The tightly rolled return of the lid is hidden beneath the lashes.
		float contact=smoothstep(.84,.991,fringe.y);
		ROUGHNESS=mix(ROUGHNESS,.869,contact);
		SPECULAR*=1.-.948*contact;
		ALBEDO*=1.-.37*contact;
		SSS_STRENGTH*=1.-.72*contact;
		if (abs(fringe.x)>.5) {
			float f=fract(pattern.w)/.38;
			ALBEDO=vec3(.069,.042,.026)*(.798+f*.997)*(.57+.43*COLOR.rgb);
			ALBEDO*=fringe.x<.0 ? 1.374 : 1.;
			SSS_STRENGTH=0.;
			NORMAL_MAP_DEPTH=0.;
			ALBEDO=mix(ALBEDO,pigment,min(.51,.072+.374*f+.14*smoothstep(.58,2.34,-VERTEX.z)));
			NORMAL=normalize(mix(NORMAL,VIEW,.714));
			ROUGHNESS=.84;
			SPECULAR=.045;
		}
	} else {
		SSS_STRENGTH = 0.;
		vec3 cloth = texture(print_map,UV).rgb*dye;
		float matte = texture(finish,UV).r;
		float nap = smoothstep(.674,.837,matte);
		float glass = tint_glass*float(UV.x>.959 && UV.x<.979);
		vec3 relief=texture(fibres,UV).rgb;
		// The canvas has a physical seam and its own charts. The narrow
		// bands in the old sheet now supply dye, never a whole pocket.
		float metal=.0;
		if(pattern.w>15.5) {
			headwear(floor(pattern.w+.5),UV,pattern.xyz,cloth,relief,matte,nap,metal);
		} else if (pattern.w>7.75) {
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
		METALLIC = max(.18*glass,metal);
		// Short cotton fibres scatter at a grazing angle. Less on smooth
		// fittings, and less when rain lays the nap against the cloth.
		RIM = (.034+.142*nap)*(1.-glass)*(1.-.56*exposure)*(1.-.81*soaked);
	}
	RIM_TINT = .79;
	ALBEDO *= 1.-.306*sheltered;
	SPECULAR *= 1.-.27*sheltered;
}
