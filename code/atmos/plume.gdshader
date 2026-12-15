shader_type spatial;
// [FICTIONAL] Integrate a moving density and light field between the
// eye and the nearest opaque surface. Each view uses the same world
// coordinates, with the age supplied by the game clock.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/plume.gdshaderinc"

varying vec3 location;
varying flat vec3 eye;

void vertex(){
    // Sheared, widening hull, small at the base and wide at the cap.
    VERTEX.y=mix(FLOOR,plume.w,VERTEX.y+.5);
    VERTEX.xz=VERTEX.xz*(4.66*plume.z+2.*GROW*VERTEX.y)+draft*VERTEX.y;
    location=VERTEX;
    eye=CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz;
}

void fragment(){
    vec3 ray=normalize(location-eye);
    vec3 direction=bend(ray);
    vec3 entry=bend(eye);
    float z=textureLod(scene_depth,SCREEN_UV,.0).r;
    vec4 back=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,z,1.);
    float reach=length(back.xyz)/max(.000001,back.w);
    // Let the hull set the step spacing. A wall inside the last
    // centimetre must not move every earlier sample along this ray.
    vec2 clip=segment(entry,direction,2300.);
    float end=min(clip.y,reach);
    if (clip.x>=end || fuel.z<.002) discard;
    float time=plume.x;
    float phase=plume.y;
    vec3 drift=vec3(phase*.193,phase*.291,phase*.443);
    float scale=plume.z;
    vec3 sun=ridge_sun.xyz;
    vec3 direct=ridge_key.rgb*ridge_sun.w*.31831;
    float edge=pow(max(dot(ray,sun),.0),6.);
    vec3 key=direct*(.64+1.19*edge);
    vec3 sky=ridge_fill.rgb;
    // The lofted eddies cover several times the width of a flame.
    // Where the entire ray clears the fire, take larger steps to
    // match that broader density field. The pixel grid stays native.
    float bottom=entry.y+direction.y*(direction.y<.0?clip.y:clip.x);
    float coarsen=smoothstep(2.7,12.,bottom);
    float limit=mix(fuel.w,max(10.,fuel.w*.48),coarsen);
    float samples=clamp((clip.y-clip.x)*mix(8.6,3.31,coarsen),6.,limit);
    // A fractional last interval avoids moving horizontal seams when
    // the preferred sample count crosses an integer mid-silhouette.
    float increment=(clip.y-clip.x)/samples;
    float residual=1.;
    vec3 total=vec3(.0);
    vec3 tip=bend(sun);
    for(int i=0;i<72;i++){
        float start=clip.x+increment*float(i);
        if(start>=end || residual<.01) break;
        float width=min(increment,end-start);
        float depth=start+.5*width;
        vec3 p=entry+direction*depth;
        float y=p.y;
        float altitude=max(.0,y);
        float base=1.06*scale+.192*altitude;
        float radial=length(p.xz);
        if (radial>base*1.68) continue;
        vec3 q=rolling(p,altitude,time,drift);
        vec4 curl=coarse(q,time);
        vec3 warped=q+.094*curl.xyz;
        vec4 b=flow(warped);
        vec4 fine=flow(warped.zxy*2.44-.088*curl.yzx+vec3(.033,-.026,.049)*time);
        vec2 corner=p.xz/base+.33*curl.xz+.147*b.zx;
        float lobe=length(corner);
        float ridge=.087-.233*abs(fine.w);
        float shape=1.-lobe+.41*b.w+.327*curl.w+.156*fine.w+ridge;
        float density=smoothstep(-.048,.393,shape)*(1.-smoothstep(1.46,1.68,radial/base));
        float belly=smoothstep(.04,1.62,y+.96*(b.w+fine.w*.7));
        float fade=ceiling_fade(y);
        float smoke=density*belly*fade*fuel.y*(2.65-.074*min(altitude,19.));
        float hot=0.;
        float flame=0.;
        if (y<3.85 && fuel.x>.002 && radial<2.10){
            // A line of independently folding tongues. Split the outer
            // region into hot filaments and cooler gaps near the soot.
            vec3 firepos=p*vec3(.331,.252,.331)+drift;
            firepos.y-=time*.936;
            vec4 sparks=flow(firepos+.078*b.xyz+.056*curl.yzx);
            vec4 tongues=flow(firepos.yzx*2.07+sparks.yxz*.109+vec3(.126*time,.0,.0));
            vec2 root=p.xz+sparks.xz*.378+.222*b.zx+.133*fine.xz;
            float spread=length(root*vec2(1.092,.93));
            float tongue=1.141+.511*sparks.w+.577*tongues.w+.273*fine.w+.219*curl.w-spread;
            float ember=tongue-abs(y-.23)*.435-(1.-fuel.x)*.862;
            float ignition=smoothstep(FLOOR,-.33,y)*(1.-smoothstep(2.24,3.84,y));
            ignition*=1.-smoothstep(1.3,2.1,radial);
            flame=3.04*ignition*fuel.x*smoothstep(.045,.491,ember);
            hot=clamp(ember+.252*tongues.z,.0,1.4);
            smoke*=1.-smoothstep(.138,.496,ember);
        }
        float extinction=smoke+flame;
        if(extinction<.003) continue;
        // Toward the key sample both the immediate fold and the overhang
        // above. Use the sky to colour the unlit side of each roll.
        vec4 sunward=flow(warped+tip*.071);
        vec4 beyond=flow(warped+tip*.187);
        float rim=dot(corner,tip.xz)+.321*tip.y;
        float overhang=shape+.43*(beyond.w-b.w)-.57*rim;
        float slope=.97*(b.w-sunward.w)+.36*fine.w+.39*rim;
        float angle=smoothstep(-.32,.7,slope);
        float shadow=1.-.934*smoothstep(-.11,.44,overhang);
        float scatter=clamp(.98-.89*density+.49*angle,.08,1.);
        float ash=smoothstep(.45,1.,altitude/plume.w)*(1.-.73*fuel.x);
        vec3 soot_color=mix(vec3(.047,.046,.046),vec3(.154,.151,.14),ash);
        vec3 soot_light=soot_color*(sky*(.226+scatter*.94)+key*(.018+1.52*angle*shadow));
        float scattering=exp(-.87*max(y,.0)-1.31*radial)*fuel.x;
        soot_light+=vec3(1.44,.163,.014)*scattering*(.87+.38*fine.w);
        vec3 ember_color=mix(vec3(1.12,.033,.002),vec3(4.95,.816,.014),smoothstep(.04,.911,hot));
        ember_color=mix(ember_color,vec3(10.29,4.04,.364),smoothstep(.77,1.42,hot));
        vec3 source=(soot_light*smoke+ember_color*flame)/extinction;
        float absorbed=1.-exp(-extinction*width);
        total+=residual*source*absorbed;
        residual*=1.-absorbed;
    }
    float coverage=1.-residual;
    if(coverage<.003) discard;
    float fog=1.-exp(-ridge_air.w*clip.x);
    ALBEDO=mix(total/coverage,ridge_air.rgb,fog);
    // Smoothly finish the nearly opaque tail. Carrying a fixed remnant
    // through early termination would leave a ghost of the brightest sky.
    ALPHA=(1.-residual*smoothstep(.01,.036,residual))*fuel.z;
}
