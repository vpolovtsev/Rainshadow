// [FICTIONAL] Shared cladding, glass, damage and motion for buildings.
#include "res://code/hamlet/glass.gdshaderinc"
#include "res://code/hamlet/rain.gdshaderinc"
#ifdef CUT_WALL
#include "res://code/hamlet/scars.gdshaderinc"
#endif
#include "res://code/hamlet/district.gdshaderinc"
#include "res://code/hamlet/furnish.gdshaderinc"
#include "res://code/hamlet/streetlight.gdshaderinc"
uniform sampler2DArray district_detail : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float field_time;
global uniform float wetness;
uniform sampler2DArray pigments : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray courtyard : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray finishes : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray exposure_maps : filter_linear_mipmap, repeat_disable;
uniform sampler2D window_marks : filter_nearest, repeat_disable;
instance uniform int window_row=-1;
// [FICTIONAL] A single near bay can be drawn in true depth with transparent glass.
instance uniform int viewed_frame=0;
uniform vec4 opening_bias=vec4(0.);
uniform bool sectional=false;
uniform sampler2D intact : filter_nearest, repeat_disable;
uniform bool frost;
uniform float dusk;
instance uniform vec4 cloth : source_color = vec4(.3,.39,.45,1.);
instance uniform vec2 hinge = vec2(0.);
instance uniform float built = 1.0;
instance uniform float loadout = -1.0;
instance uniform float entry = 0.;
instance uniform float distress = 0.0;
instance uniform float fall_time = -10.;
instance uniform bool demolish = false;
instance uniform float patina = 1.0;
instance uniform float powder = 0.;
instance uniform vec4 joint = vec4(0.);

#ifndef CUT_WALL
// [FICTIONAL] Match Bent._bend at the end of the swing. Change angle
// through the arc so a thick post keeps its section as the base folds.
// Negative angles describe a rail split at the actual crossing point.
instance uniform vec4 post_flex=vec4(.0);

void deflect(inout vec3 p,inout vec3 n){
	float line=post_flex.z;
	float angle=post_flex.w;
	if(angle<.0){
		float dx=p.x-line;
		vec2 pivot=vec2(line,.657);
		float a=dx<.0 ? -angle : angle;
		float c=cos(a),s=sin(a);
		mat2 side=mat2(vec2(c,s),vec2(-s,c));
		p.xy=side*(p.xy-pivot)+pivot;
		p.y-=.319*sin(angle);
		p.z-=cos(clamp(dx*3.93,-PI,PI))*.054*angle;
		n.xy=side*n.xy;
	}else if(p.y<line){
		vec3 axis=vec3(post_flex.x,.0,post_flex.y);
		float a=-angle*clamp((line-p.y)/.44,.0,1.);
		float c=cos(a),s=sin(a);
		p.y-=line;
		p=p*c+cross(axis,p)*s+axis*dot(axis,p)*(1.-c);
		p.y+=line;
		n=n*c+cross(axis,n)*s+axis*dot(axis,n)*(1.-c);
	}
}
#endif

varying vec3 local;
varying vec3 paint;
varying float upward;
varying flat int group;
varying flat float layer;
varying flat vec2 phase;
varying vec2 receiver;

void vertex() {
	#ifdef CUT_WALL
	cut_eye=MAIN_CAM_INV_VIEW_MATRIX[3].xyz-MODEL_MATRIX[3].xyz;
	#endif
	#ifndef CUT_WALL
	if(post_flex.w!=.0) deflect(VERTEX,NORMAL);
	#endif
	sash=floor(CUSTOM1*255.+.5);
	address=glass_address(MODEL_MATRIX[3].xz);
	// Installation, breach partition, surface and the finish group are constant
	// across each polygon. All structures keep their single opaque surface.
	group = int(UV2.y + .5);
	layer = mod(UV2.x,16.0);
	local = VERTEX;
	upward = (MODEL_NORMAL_MATRIX * NORMAL).y;
	phase = fract(MODEL_MATRIX[3].xz * vec2(.3177,.7381));
	// Anchor grime and the brick projection before a street fragment turns.
	if(powder>0.){
		phase=vec2(powder*.68,powder*.42);
		if(group==17) UV=abs(NORMAL.y)>.5 ? local.xz*.5 : vec2(local.x+local.z,-local.y)/1.44;
	}
	// Per-building shelter plates in metric coordinates, independent of the
	// courses and of the house's rotation. RG: elevations; BA: roof plan.
	vec3 p = vec3(-local.x,local.y,local.z);
	receiver = p.xz/18.+.5;
	if (group>=32 && group<64) {
		bool side = abs(NORMAL.x)>.5;
		vec2 offset = vec2(step(0.,side ? p.x : p.z),side ? 1. : 0.);
		receiver = .5*(offset+vec2((side ? p.z : p.x)/18.+.5,(15.-p.y)/16.));
	}
	paint = COLOR.rgb * COLOR.rgb;
	if (group == 3) {
		float travel = .16 + .77 * max(smoothstep(.18,.98,loadout),entry);
		if (VERTEX.y < .44) {
			VERTEX.y += 3.35 * travel;
			UV.y -= layer == 10.0 ? 1.675 * travel : 0.0;
		}
	} else if (group == 4) {
		paint *= cloth.rgb;
	} else if (group == 12) {
		// Six rows along the fly. The hoist stays pinned, even on a gust;
		// rotate the normals with both traveling creases for moving highlights.
		float u = UV.x, v = UV.y;
		float t = field_time + phase.y*8.0;
		float gust = .72+.22*sin(t*1.54)+.06*sin(t*4.7);
		float fold = 7.6*u - 4.25*t + 1.33*v;
		float ripple = 16.7*u - 8.48*t - 2.31*v;
		float billow = .186*sin(fold)+.061*sin(ripple);
		VERTEX.z += gust*u*billow;
		VERTEX.y += u*(.061*sin(fold*.5+v)-.227*(1.-gust));
		VERTEX.x += u*(.117*(1.-gust)+.039*sin(fold));
		float dx = gust*(billow+u*(1.414*cos(fold)+1.019*cos(ripple)));
		float dy = gust*u*(.247*cos(fold)-.141*cos(ripple));
		NORMAL = sign(NORMAL.z)*normalize(vec3(dx/1.434,dy/.806,1.));
		paint *= cloth.rgb*(.82+.19*gust);
	} else if (group == 9 || group == 10) {
		float theta = max(smoothstep(.65,.96,loadout)*1.22,entry*1.48);
		mat2 turn = mat2(vec2(cos(theta),-sin(theta)),vec2(sin(theta),cos(theta)));
		VERTEX.xz = hinge + turn*(VERTEX.xz - hinge);
		NORMAL.xz = turn*NORMAL.xz;
		if (group == 10) { group = 1; }
	}
	// The pennant straddles the authored cut. Release the whole cloth together.
	bool missing = (UV2.x >= 16.0 || group==12) && distress >= .65;
	if(sectional) {
		// [FICTIONAL] The last rupture records which structural pieces
		// still have a path to the ground. One byte per exact mesh ID.
		missing=group==26 || texelFetch(intact,ivec2(int(CUSTOM2.x+.5),0),0).r<.001;
	}
	// [FICTIONAL] Build in courses. Windows, wall faces, upper trim and
	// temporary rails settle independently before their respective handoff.
	float phase_in = built+.002-COLOR.a;
	bool hide = phase_in<0. || (group==7 && (built>=.947 || built<.126));
	if (built<1. && !hide && group!=7 && COLOR.a>.045) {
		VERTEX.y += .185*(1.-smoothstep(0.,min(.044,1.002-COLOR.a),phase_in));
	}
	if (missing || demolish) {
		float elapsed = field_time-fall_time;
		if (elapsed>1.48 || (demolish && missing)) {
			hide = true;
		} else {
			// Local bays lose support at slightly different times. Gravity
			// advances on the field clock, including pause and slow motion.
			float offset = .5+.5*sin(phase.x*19.+local.x*.82+local.z*.43);
			if (joint.w>.5) {
				// One pivot per half for a rigid unsupported porch or roof rack.
				float side=UV2.x>=16. ? -1. : 1.;
				offset=fract(phase.x+phase.y*1.433+.31*side);
				float spin=max(0.,elapsed-.19*offset);
				float angle=side*min(1.38,spin*spin*(1.17+offset));
				mat2 turn=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
				VERTEX.yz=joint.yz+turn*(VERTEX.yz-joint.yz);
				NORMAL.yz=turn*NORMAL.yz;
				VERTEX.z+=side*spin*spin*.82;
			}
			float t = max(0.,elapsed-.19*offset);
			float distance_fallen = t*t*(joint.w>.5 ? 10.8 : 7.9);
			VERTEX.y -= distance_fallen;
			VERTEX.x += t*t*(offset-.5)*1.9;
			VERTEX.z -= t*t*(.33+.41*offset);
		}
	}
	if (viewed_frame>0 && int(sash.x)==viewed_frame) hide=true;
	if (hide) VERTEX = vec3(0.0);
}

// Intersect a room behind the sash and look up the photographed panorama
// from its centre. Side walls, floors and ceilings enter at grazing angles.
vec3 room(vec2 aperture, vec3 ray, float start, float hall) {
	vec3 extent = mix(vec3(1.73,1.42,2.08),vec3(3.36,2.49,4.07),hall);
	vec3 eye = vec3((aperture-.5)*vec2(1.17,1.43),-extent.z);
	vec3 path = (extent-sign(ray)*eye)/max(abs(ray),vec3(.0001));
	vec3 hit = eye + ray*min(path.x,min(path.y,path.z));
	vec2 pano = vec2(start+atan(hit.x,hit.z)/TAU,.5+atan(hit.y,length(hit.xz))/PI);
	return texture(courtyard,vec3(pano,hall)).rgb;
}

// The photograph is seen through two independently moving cutouts, rather
// than superimposed on someone else's photographed glass and window frame.
vec4 furnishing(vec2 q, float item, float sheet) {
	vec2 offset = vec2(mod(item,2.),floor(item*.5));
	vec4 card = texture(finishes,vec3((clamp(q,.019,.981)+offset)*.5,sheet));
	card.rgb *= card.rgb;
	return card;
}

vec3 interior(vec2 q, vec3 ray, vec3 seed, float hall) {
	vec3 room_color = room(q,ray,seed.y,hall);
	if (hall<.5) {
		vec2 slope = ray.xy/max(.23,ray.z);
		// Desk, plants and hand-bound volumes stand further back than the
		// hanging linen. Leave some windows entirely undressed.
		if (seed.z<.82) {
			vec2 at = .5+(q-.5)*.77+slope*vec2(.19,.15);
			at.x = seed.y<.5 ? at.x : 1.-at.x;
			float item = floor(seed.z*9.75);
			vec4 still = furnishing(at,mod(item,4.),5.+floor(item*.25));
			room_color = room_color*(1.-still.a)+still.rgb;
		}
		if (seed.x<.84) {
			vec2 at = .5+(q-.5)*.89+slope*vec2(.084,.068);
			float item = floor(seed.x*4.75);
			at.y += (seed.y-.5)*(.25+.12*item);
			vec4 fabric = furnishing(at,item,4.);
			vec3 linen = mix(vec3(.73,.807,.866),vec3(.91,.753,.584),seed.z);
			room_color = room_color*(1.-fabric.a*.934)+fabric.rgb*linen;
		}
	}
	return room_color;
}

void fragment() {
	bool street = group>=17 && group<=19;
	bool facade = group>=32 && group<64;
	bool roofing = group>=64 || layer==2. || layer==9.;
	bool glass = group==1 || group==6 || group==15 || group==16;
	bool window = glass && layer==12.;
	vec2 surface_uv = UV;
	if (street && powder<=0.) {
		surface_uv = upward>.5 ? local.xz*.5 : vec2(local.x+local.z,-local.y)/1.44;
	}
	// Signed derivatives keep both the DirectX scans and the direction of
	// room parallax correct on reflected UVs and reverse-facing glass.
	vec3 dp = dFdx(VERTEX), dq = dFdy(VERTEX);
	vec2 du = dFdx(surface_uv), dv = dFdy(surface_uv);
	float handed = sign(du.x*dv.y-dv.x*du.y);
	vec3 t = dp*dv.y-dq*du.y, v = dq*du.x-dp*dv.x;
	t *= handed*inversesqrt(max(dot(t,t),1e-20));
	v *= handed*inversesqrt(max(dot(v,v),1e-20));
	vec3 plane = NORMAL;
	vec3 ray = vec3(-dot(VIEW,t),-dot(VIEW,v),max(.033,dot(plane,VIEW)));
	float exposed = smoothstep(.08,.85,upward);
	vec2 wall = vec2(local.x+local.z*.89,local.y);
	vec2 broad = mix(wall,local.xz,exposed);
	vec4 weather = texture(finishes,vec3(broad*vec2(.145,.111)+phase,0.));
	float stain = weather.r;
	float streak = weather.g;
	float damp = street ? 0. : (1.-smoothstep(-.09,.26+.87*stain+.27*streak,local.y))*(1.-.73*exposed);
	float burn=distress;
	if(sectional) {
		float distance_to_cut=length(local-opening_bias.xyz);
		float broken=1.-smoothstep(.73,1.75,distance_to_cut/(opening_bias.w+.47*stain+.18));
		burn=max(.62*burn,.76*broken);
	}
	float charred = smoothstep(.12,1.02,burn*(1.47-.59*stain)*(.9-.04*local.z));
	float soot = 1.-.862*charred;
	vec2 shelter = vec2(0.);
	if (facade || group>=64) {
		float plate = float(group-(facade ? 32 : 64));
		vec4 contact = texture(exposure_maps,vec3(receiver,plate));
		shelter = (facade ? contact.rg : contact.ba)*smoothstep(.69,.94,built);
	}
	float runoff = min(1.,shelter.y*(.34+1.13*streak)+.18*weather.a);
	float rain = wetness*clamp(.23+.43*exposed+.31*stain+.35*runoff-.28*shelter.x,0.,1.);
	float spec = .41;
	float metal = group==8 ? .42 : (layer==3. || layer==5. || layer==10. ? .29 : 0.);
	float gloss = .78;
	float cavity = 1.;
	vec3 base = vec3(0.);
	if (window) {
		vec2 cell = UV*vec2(4.,2.);
		vec2 q = fract(cell);
		float key = floor(cell.x)+floor(cell.y)*4.;
		vec3 seed = fract(vec3(.398,.524,.189)+key*vec3(.3779,.1721,.6313)
			+phase.xyx*vec3(1.771,3.17,2.611)+phase.yxx);
		float hall = group>=15 ? 1. : 0.;
		vec3 room_color = interior(q,ray,seed,hall);
		float weathering=distress;
		if(window_row>=0 && sash.x>.5) {
			float mark=texelFetch(window_marks,ivec2(int(sash.x)-1,window_row),0).r;
			weathering=max(weathering,mark);
		}
		vec4 loss=broken_glass(q,du,dv,weathering,sash,address);
		// Soft occlusion from the reveal and sill; a little accumulated dirt
		// where water beads meet the putty. Reflections follow the world eye.
		vec2 edge = min(q,1.-q);
		float reveal = smoothstep(.007,.116,min(edge.x,edge.y));
		vec4 water = texture(finishes,vec3(q*vec2(.871,1.)+seed.xy,2.));
		vec2 warp = .026*(q-.5)+.019*(seed.yz-.5)+wetness*(water.rg-.5)*.32;
		float footprint = max(length(dp),length(dq));
		vec4 drops = rain_window(q,sash,address,loss.x,wetness,field_time,footprint);
		warp=(warp+loss.w*vec2(.159,-.106)+drops.xy)*(1.-loss.x);
		NORMAL = normalize(plane+t*warp.x+v*warp.y);
		vec3 r = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		vec2 horizon = vec2(atan(r.x,r.z)/TAU+.51,clamp(.748-r.y*1.15,.018,.978));
		vec3 skyline = texture(finishes,vec3(horizon,3.)).rgb;
		skyline *= skyline;
		vec3 canopy = texture(courtyard,vec3(.52+.39*r.x+.057*r.z,clamp(.796-.68*r.y,.03,.976),2.)).rgb;
		vec3 reflection = mix(canopy,skyline,smoothstep(-.48,-.08,r.y)*(.71+.25*phase.y));
		float grazing = pow(1.-clamp(ray.z,0.,1.),4.);
		float film = clamp(water.b*.57+.42*(1.-reveal)+water.a*wetness,0.,1.);
		float through = (1.-.81*grazing)*(.58+.42*reveal)*soot;
		gloss = .104+.164*film+.038*hall;
		metal = 0.;
		spec = .49;
		base = (vec3(.009,.016,.019)+room_color*vec3(.36,.392,.42))*through*mix(vec3(1.),paint,.37);
		base += .023*film*soot;
		// Only the near skyline is composited here. The engine's specular
		// lobe remains responsible for the far sky and for actual lamps.
		EMISSION = reflection*(.106+.253*grazing)*(1.-.64*film)*(1.-.94*dusk)
			*(1.-.83*smoothstep(.31,.77,r.y))*soot;
		base*=1.-.56*drops.z;
		EMISSION=EMISSION*(1.-.65*drops.z)+vec3(.736,.856,.973)*drops.w*(.41-.365*dusk)*soot;
		// Keep the room visible through a missing pane. Drop its sky,
		// surface film and reflection, leaving a thin bevel around the hole.
		base=mix(base,(.0019+room_color*vec3(.211,.226,.241))*(.51+.49*reveal)*soot,loss.x);
		base*=1.-.88*loss.y;
		gloss=mix(gloss,.864,loss.x);
		spec=mix(spec,.037,loss.x);
		EMISSION*=1.-loss.x;
		EMISSION+=vec3(.75,.894,1.)*loss.z*(.32+.92*grazing)*(.18+.82*soot)*(1.-.91*dusk);
		bool occupied = group==6 || group==16;
		if (hall<.5 && seed.y<.14) { occupied = !occupied; }
		if (occupied) {
			vec3 lamp = mix(vec3(1.,.459,.167),vec3(.824,.886,.968),hall+.32*seed.x*(1.-hall));
			float pool = .49+.51*smoothstep(.014,.48,q.y);
			EMISSION += dusk*lamp*(.027+room_color*(.78+.76*seed.z))*through*pool*(1.-.62*loss.x);
		}
	} else if (group==2 && layer==12.) {
		// PANE stock with the lamp tag is reserved for faceted street lanterns.
		vec3 eye=normalize(transpose(mat3(VIEW_MATRIX*MODEL_MATRIX))*VIEW);
		vec2 edge=min(UV,1.-UV);
		float border=smoothstep(.0,.113,min(edge.x,edge.y*2.));
		vec4 dirt=textureGrad(finishes,vec3(UV*vec2(.41,.66)+phase,2.),du*.58,dv*.58);
		float lit=loadout< -1.5 ? 0. : dusk;
		vec2 trail_uv=UV*vec2(.733,.214)+phase;
		vec2 trail=textureGrad(finishes,vec3(trail_uv,0.),du*vec2(.733,.214),dv*vec2(.733,.214)).ga;
		vec4 colour=lantern_glass(local,eye,UV,border,dirt.b,lit);
		colour*=.757+.18*trail.x+.104*trail.y-.2*smoothstep(.694,.986,UV.y+.143*trail.x);
		base=colour.rgb*(loadout< -1.5 ? .31 : 1.);
		float grazing=pow(1.-clamp(ray.z,0.,1.),3.);
		NORMAL=normalize(plane+(t*(dirt.r-.5)+v*(dirt.g-.5))*(.067+wetness*.134));
		vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		vec2 horizon=vec2(atan(r.x,r.z)/TAU+.51,clamp(.78-r.y*1.11,.018,.978));
		vec3 reflected=textureLod(finishes,vec3(horizon,3.),1.).rgb;
		EMISSION=reflected*reflected*(.078+grazing*.32)*(1.-.96*dusk)
			+vec3(1.,.565,.253)*colour.a;
		gloss=.196+.13*dirt.b-.074*rain;
		metal=.0;
		spec=.5;
	} else if (group==8 && layer==12.) {
		// Low-sheen enamel and cast metal. Narrow specular highlights
		// follow the actual rolled edges. Keep pinholes under sun and rain.
		vec2 patina_uv=UV*5.1+phase;
		vec3 oxide=textureGrad(pigments,vec3(patina_uv,5.),du*5.1,dv*5.1).rgb;
		vec3 coat=textureGrad(relief,vec3(patina_uv,5.),du*5.1,dv*5.1).rgb;
		vec2 long_uv=UV*vec2(3.85,.84)+phase.yx;
		vec2 veil=textureGrad(finishes,vec3(long_uv,0.),du*vec2(3.85,.84),dv*vec2(3.85,.84)).ba;
		float pitting=clamp(.299+.281*stain+.244*veil.r+.302*veil.g-.64*oxide.r,.0,1.);
		float wear=smoothstep(.596,.763,pitting+.074*rain+.164*damp);
		vec2 slope=(coat.rg-.5)*(1.249+.638*wear);
		NORMAL=normalize(plane+t*slope.x+v*slope.y);
		base=paint*(.546+.264*stain+.124*streak+.163*veil.r)*(1.-.259*rain-.361*damp);
		base=mix(base,oxide*vec3(.411,.323,.264),wear*.729);
		base*=.497+1.16*oxide.r;
		gloss=clamp(.204+.237*veil.g+.307*wear-.169*rain,.163,.881);
		metal=.428+.31*max(paint.g,paint.b)-.279*wear;
	} else if (group>=27 && group<=31) {
		// The cut is open to daylight but still under a ceiling. Maintain
		// the signed tangent on adjoining faces and shelter textiles from
		// the full exterior wetness and snow. No interior light source.
		vec2 pixel=abs(du)+abs(dv);
		vec3 lookup=vec3(UV,layer);
		vec3 stock=textureGrad(pigments,lookup,du,dv).rgb;
		vec3 detail=textureGrad(relief,lookup,du,dv).rgb;
		vec2 slope=detail.rg*2.-1.;
		float strength=group==31 ? .49 : (group==30 ? .109 : .241);
		NORMAL=normalize(plane+strength*(t*slope.x+v*slope.y));
		base=bay_finish(group,layer,UV,pixel,paint,stock);
		float rim=1.-smoothstep(.48,1.93,local.z);
		float scorch=charred*(.25+rim*.44);
		float dust=clamp((weather.b*.51+stain*.29+.42*streak-.411)*(.51+.47*exposed),.0,.46);
		base=mix(base,vec3(.298,.237,.169),dust*.55);
		base*=patina*(.877+.195*stain)*(1.-scorch)*(1.-rim*rain*.26);
		gloss=group==29 ? .93 : .516+detail.b*.24;
		if (group==30 && (layer==8. || layer==3.)) {
			gloss=layer==8. ? .157 : .338+.18*stain;
			metal=layer==8. ? .02 : .39;
		}
		// Retain dirt along the back of the bay and broken ceiling. A
		// second, stretched lookup follows the vertical water tracks.
		if(group==27 && layer==4.){
			float season=fract(dot(paint,vec3(7.158,11.012,.616))+floor(local.y/2.98)*.368);
			vec2 stripe=vec2(UV.x*1.463,UV.y*.442)+phase+vec2(.671,1.141)*season;
			vec4 trail=textureGrad(finishes,vec3(stripe,0.),du*vec2(1.463,.442),dv*vec2(1.463,.442));
			float salt=smoothstep(.638,.92,.48*weather.a+.328*trail.g+.471*trail.b);
			float drop=smoothstep(.377,1.06,.642*UV.y+.231*trail.g+.156*streak);
			float seepage=drop*smoothstep(.38,.827,trail.g+.15*trail.a);
			vec3 calx=mix(vec3(.448,.397,.311),vec3(.193,.126,.091),salt);
			base=mix(base,calx,salt*.343);
			base*=1.-(.179+.173*season)*seepage-.126*drop;
			cavity*=.82+.18*trail.b;
			gloss=.845;
		} else {
			float dirt=.377*weather.b+.54*stain+.312*weather.a;
			float shell=smoothstep(1.14,4.791,local.z);
			base*=1.-.236*shell-.318*smoothstep(.769,1.086,dirt);
		}
		soot*=rim;
	} else {
		// Stagger repeats along real horizontal mortar or slate seams. Keep
		// pre-offset gradients for correct mips across those discontinuities.
		if (facade || roofing) {
			surface_uv.x += phase.x;
			if (layer==0. || layer==2.) {
				surface_uv.x += floor(surface_uv.y)*.433;
			}
		}
		int district=district_slot(group,layer,fract(phase.x+phase.y*1.893));
		vec3 map;
		if (district>=0) {
			vec2 tile=UV+vec2(phase.x,0.);
			float reach=district==1 ? 1.54 : (district==6 ? 1.19 : .95);
			tile*=reach;
			vec2 dx=du*reach, dy=dv*reach;
			vec3 sample_at=vec3(tile,float(district));
			vec4 skin=textureGrad(district_faces,sample_at,dx,dy);
			if (-VERTEX.z<58.) {
				// Repeat the height lookup along the view to reduce parallax
				// overshoot on the stacked beams and the edges of stone.
				float amount=(district==1 || district==0 ? .018 : .007);
				vec2 slope=ray.xy*amount*(1.-smoothstep(23.,58.,-VERTEX.z))/max(.31,ray.z);
				vec2 step_uv=slope*(.54-skin.a);
				float echo=textureGrad(district_faces,sample_at+vec3(step_uv,0.),dx,dy).a;
				sample_at.xy+=slope*(.54-mix(skin.a,echo,.49));
				skin=textureGrad(district_faces,sample_at,dx,dy);
			}
			vec4 detail=textureGrad(district_detail,sample_at,dx,dy);
			cavity=.68+.32*detail.a;
			map=detail.rgb;
			float wash=fract(phase.x+phase.y*1.893);
			vec3 dye=district_tint(district,wash);
			base=skin.rgb*mix(vec3(1.),paint,.43);
			if (facade) base*=mix(dye,vec3(.86,.815,.74),.33*smoothstep(.61,.88,weather.b));
			else base*=vec3(.75,.84,.91);
			if (district==4) metal=.31;
		} else {
			if (layer==0. || layer==2. || layer==9. || layer==3.) {
				vec4 bed = textureGrad(finishes,vec3(surface_uv,1.),du,dv);
				float high = layer==0. ? bed.r : (layer==2. ? bed.g : (layer==9. ? bed.b : bed.a));
				float relief_scale = layer==9. ? .014 : (layer==3. ? .009 : .006);
				float closeup = 1.-smoothstep(18.,44.,-VERTEX.z);
				surface_uv += ray.xy*(relief_scale*closeup*(.53-high)/max(.36,ray.z));
				cavity = .735+.265*smoothstep(.057,.43,high);
			}
			vec3 sample_at = vec3(surface_uv,layer);
			base = textureGrad(pigments,sample_at,du,dv).rgb * paint;
			map = textureGrad(relief,sample_at,du,dv).rgb;
		}
		vec2 xy = map.rg*2.-1.;
		float strength = (facade || roofing) ? .978 : .79;
		NORMAL = normalize(plane+(t*xy.x+v*xy.y)*strength);
		gloss = clamp(map.b*(1.-rain*.49),.194,.96);
		if (roofing) {
			float age = fract(phase.y+.718*phase.x);
			float growth = smoothstep(.633,.883,weather.a+.19*runoff+.14*(1.-cavity));
			vec3 tint = mix(vec3(.594,.693,.793),vec3(.943,.884,.813),age);
			if (layer==9.) {
				tint = mix(vec3(.797,.699,.632),vec3(1.139,.86,.641),age);
			} else if (layer==3.) {
				tint = mix(vec3(.512,.623,.617),vec3(.917,.888,.821),age);
			}
			vec3 wear = layer==3. ? vec3(.809,.302,.122) : vec3(.471,.563,.282);
			base *= tint*mix(vec3(1.),wear,growth)*(.684+.394*stain);
			gloss = clamp(gloss*.55+.329+.138*growth-.21*rain,.194,.926);
			metal *= .86-.74*growth;
			spec = .325+.159*rain;
		} else if (group==11 || group==18) {
			vec3 tree = texture(courtyard,vec3(surface_uv*1.17+phase,3.)).rgb;
			base = min(tree,vec3(.13,.159,.066))*vec3(.792,.847,.789)*paint;
			gloss = .86;
			spec = .178;
		} else if (group==17) {
			base *= mix(vec3(.641,.725,.674),vec3(1.,1.096,1.12),stain);
			gloss = .894-.291*rain;
		} else if (group==19) {
			float edge = smoothstep(.217,.51,abs(UV.x-.5)+.119*(streak-.5));
			base *= mix(vec3(1.),vec3(.487,.503,.386),edge)*(.828+.231*stain);
			gloss = .783+.118*edge-.329*rain;
		} else if (group==14 || (layer==4. && exposed>.78 && local.y<.51)) {
			base *= .579+.465*stain+.176*streak;
			gloss = max(.247,.823-.439*rain);
		} else if (facade) {
			// Independent washes keep repeated house types recognisable but
			// don't replicate their exact brick kilns, siding and repairs.
			float wash = fract(phase.x+phase.y*1.893);
			vec3 cool = layer==0. ? vec3(.687,.791,.839) : vec3(.608,.781,.796);
			vec3 warm = layer==0. ? vec3(1.135,.762,.531) : vec3(1.064,.809,.596);
			vec3 tint = mix(cool,warm,wash);
			float lime = smoothstep(.68,.936,weather.a+.17*weather.b);
			base *= (district>=0 ? vec3(1.) : tint)*(.742+.43*stain);
			base = mix(base,vec3(.314,.29,.246)*paint,lime*.36);
			base *= mix(vec3(1.),vec3(.462,.428,.372),runoff);
			gloss = clamp(.227+.647*map.b+.102*lime-.344*rain,.238,.96);
		} else if (group==21) {
			vec3 enamel = mix(vec3(.628,.718,.677),vec3(1.,.962,.861),phase.y);
			float chips = smoothstep(.774,.921,weather.b+.169*streak);
			base *= mix(enamel,vec3(.426,.296,.19),chips);
			gloss = .451+.21*chips-.217*rain;
		} else if (group==22) {
			base *= mix(vec3(.491,.46,.358),vec3(.975,.94,.87),smoothstep(.183,.684,weather.b+.19*streak));
			gloss = .809-.386*rain;
		} else if (layer==0. || layer==4. || layer==6. || layer==1.) {
			base *= mix(vec3(.897,.918,.937),vec3(1.,.933,.847),phase.x);
		}
		float weathered = .739+.268*stain+.116*streak;
		base *= patina*weathered*soot*(1.-.304*rain)*mix(vec3(1.),vec3(.363,.349,.234),damp);
		base *= (1.-.58*shelter.x)*cavity;
		if (glass) {
			gloss = .133+.063*stain;
			metal = .037;
		} else if (group==2) {
			// Chipped masonry uses every instance slot. Street lamps have
			// no production animation. Reserve -2 for a cold diffuser.
			bool blackout=loadout< -1.5;
			EMISSION = blackout ? vec3(0.) : vec3(1.,.611,.288)*(.097+5.48*dusk)*soot;
			if(blackout) base*=vec3(.29,.273,.241);
		} else if (group==5 && loadout>=0.) {
			EMISSION = vec3(1.,.391,.066)*(.61+1.4*loadout+.4*sin(6.*field_time));
		}
	}
	if (frost && upward>.28) {
		// Scouring at proud slate edges and the lee of dormers lets roof
		// detail survive even from directly above a snow-covered town.
		float cover = .32+.387*stain+.253*weather.b+.193*(1.-cavity);
		float snow = smoothstep(.28,.91,upward)*clamp(cover-.517*shelter.x,0.,1.)*soot;
		if (glass) { snow *= .29; }
		base = mix(base,vec3(.656,.696,.741),snow);
		gloss = mix(gloss,.78,snow);
		metal *= 1.-snow;
	}
	AO = clamp((1.-damp*.461-.28*charred-.725*shelter.x)*cavity,.21,1.);
	if(powder>0.){
		float grit=clamp((.28+.96*stain+.44*streak)*powder,0.,.8);
		base=mix(base*.81,vec3(.109,.073,.044)*(.48+.78*stain),grit);
		gloss=mix(gloss,.89,grit);
	}
	#ifdef CUT_WALL
	if(facade){
		vec3 centre=cut_eye;
		if(dot(centre,centre)<11025.){
			vec3 slope=vec3(.0);
			vec4 damage=lost_surface(local,transpose(mat3(MODEL_MATRIX))*centre,slope);
			if(damage.r>.5) discard;
			float crack=damage.b;
			float soot_edge=damage.g*.45+damage.r*.21;
			vec3 lime=vec3(.377,.32,.245)*(.864-.59*rain);
			base=mix(base*(1.-soot_edge),lime,damage.a*.78)*(1.-.91*crack);
			NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX*MODEL_MATRIX)*slope);
			gloss=mix(gloss,.79-.32*rain,damage.g);
			AO*=1.-max(.81*crack,.342*damage.g);
		}
	}
	#endif
	ALBEDO = base;
	SPECULAR = spec;
	ROUGHNESS = gloss;
	METALLIC = metal;
}
