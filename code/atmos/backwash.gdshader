shader_type spatial;
// [FICTIONAL] White gas strikes the ground in a warm, brief flare. A
// cooler head rolls back over the expanding low fan of kicked-up grit.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/lift.gdshaderinc"
instance uniform vec4 grade : instance_index(2);
instance uniform vec4 clay : instance_index(3);

void vertex(){
    float s=1.-exp(-7.73*cue.x);
    float v=1.-exp(-.672*cue.x);
    half_box=vec3(2.75+8.74*s+6.87*v,grade.x*.5+2.75+3.62*s+6.*v,3.42+9.63*s+6.28*v);
    center=vec3(.0,.5*grade.x+.93*s+4.62*v,.83+3.79*s+2.91*v);
    VERTEX=center+VERTEX*2.*half_box;
    place=VERTEX;
    mat3 inv=transpose(mat3(MODEL_MATRIX));
    eye=inv*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
    sun=inv*ridge_sun.xyz;
}

void fragment(){
    vec3 ray=normalize(place-eye);
    vec2 clip=limits(ray,SCREEN_UV,INV_PROJECTION_MATRIX);
    if(clip.y<=clip.x) discard;
    float step_size=(clip.y-clip.x)/cue.z;
    float t=cue.x;
    float s=1.-exp(-9.72*t);
    float e=1.-exp(-18.94*t);
    float v=1.-exp(-.841*t);
    float fan=1.-exp(-2.94*max(.0,t-.038));
    float decay=1.-smoothstep(1.17,5.37,t);
    float phase=pow(max(.0,dot(ray,sun)),4.6);
    vec3 back=vec3(.0,-clay.w,sqrt(max(.0,1.-clay.w*clay.w)));
    vec3 port=vec3(.0,grade.x,.0);
    vec3 wind=drift*t*(.63+.3*v);
    float y=grade.x*(1.-.98*e);
    vec3 centerline=vec3(.0,y+.23*s+.54*v,.49+2.24*e+3.97*v);
    vec3 core=centerline+vec3(.0,.785*s+.638*t,1.16*v);
    vec3 size=vec3(.327+2.976*s+2.886*v,.382+2.024*s+3.133*v,.47+3.834*s+2.834*v);
    float rollup=.591+2.626*s+2.471*v;
    float hot=cue.w;
    float dry=grade.w*smoothstep(.028,.203,t)*(1.-smoothstep(.71,4.013,t));
    vec3 offset=cue.y*vec3(.39,.791,.477);
    vec3 illumination=vec3(1.,.39,.087);
    float room=1.;
    vec3 color=vec3(.0);
    for(int i=0;i<44;++i) {
        float d=clip.x+step_size*float(i);
        if(d>=clip.y || room<.009) break;
        vec3 local=eye+(d+.5*step_size)*ray;
        float height=local.y-dot(local.xz,grade.yz);
        if(height<-.88) continue;
        vec3 p=local-wind;
        vec3 a=(p-core)/size;
        a.x-=.135*sin(1.711*a.z+cue.y)*v;
        a.y-=.097*a.z;
        // The lower lobe spreads out sideways and curls up at the edges.
        vec3 b=p-centerline;
        b.x=abs(b.x)-rollup*.893;
        b.y-=.57*s+.33*v+.141*b.z;
        b/=vec3(.215+.493*rollup,.24+.624*rollup,.41+.831*rollup);
        vec3 stem=local-port;
        float along=clamp(dot(stem,back),.0,.62+5.49*e);
        vec3 pipe=(stem-back*along)/(.24+.184*along+.54*e);
        float h=height/(.52+1.23*fan);
        vec2 qd=(p.xz-vec2(.0,2.468*fan+.883))*vec2(1.,.865);
        float ring=(length(qd)-7.58*fan)/(.51+2.36*fan);
        bool dust=(h<2.91 && dry>.003 && abs(ring)<1.83);
        float closest=min(dot(a,a),dot(b,b));
        if(closest>3.64 && !dust && (dot(pipe,pipe)>4.01 || hot<.004)) continue;
        // Advect noise with the primary lobe, then turn a higher octave
        // over the surface. White gas and brown dust share the same eddies.
        vec3 q=(p-.88*core)*(.154/(.72+.36*s+.47*v));
        vec4 base=eddies(q*.584+offset.zxy);
        vec3 turn=q+offset+.102*base.xyz-vec3(.0,.069,.027)*t;
        vec4 curls=eddies(turn);
        vec4 fine=eddies(q.zxy*2.874+offset.yzx+.089*curls.yzw+vec3(.086,-.057,.039)*t);
        vec3 fold=.296*base.zxy+.168*curls.yzw+.061*fine.xzy;
        float breakup=.387*base.w+.36*curls.w+.217*fine.w;
        float arch=length(a+fold);
        float lobes=length(b+fold.zxy*1.343);
        float billow=1.032-min(arch,lobes)+breakup+.31*(1.-smoothstep(.13,.758,arch));
        float gas=smoothstep(-.297,.537,billow)*(1.-smoothstep(2.05,3.64,closest));
        gas*=decay*(1.894-1.42*v);
        float lip=1.-length(vec2(ring+fold.x+.187*h,h-.652+fold.y))+breakup;
        float grit=smoothstep(-.23,.46,lip)*dry*.72*(1.-smoothstep(1.19,1.83,abs(ring)));
        grit*=smoothstep(-.86,.16,height)*(1.-smoothstep(1.86,2.91,h));
        // The early core connects to the rear opening and spreads flat
        // at the foot of the cloud. Its light fades ahead of the smoke.
        float lumen=1.-min(length(pipe+.32*fold),arch*1.21)+breakup*.731;
        float flame=hot*smoothstep(-.31,.519,lumen);
        float mass=gas+grit+flame*2.51;
        if(mass<.003) continue;
        vec3 outward=arch<lobes?a:vec3(sign(p.x)*b.x,b.yz);
        vec3 shade=scattering(turn,curls.w,outward+fold,mass,phase);
        // Occlude the underside and vary the light along the upper edge
        // to reveal the volume against both bright sky and dark hedges.
        float hemi=smoothstep(.18,1.34,height/(.53+2.619*s+1.754*v)+.189*fold.y);
        float rim=clamp(.513+.42*dot(outward,sun)+.291*fold.x,.0,1.);
        float lightness=.583+.483*hemi+.322*rim+.073*fine.y+.086*curls.x;
        vec3 smoke=vec3(.761,.739,.683)*lightness;
        vec3 light=shade*(smoke*gas+clay.rgb*grit)/mass;
        float lightfall=exp(-.119*dot(p-centerline,p-centerline));
        light+=illumination*hot*lightfall*(1.35+4.894*hot);
        vec3 fire=mix(illumination,vec3(1.,.873,.59),smoothstep(.051,.91,lumen));
        light+=fire*(14.+94.*smoothstep(.0,.71,lumen))*flame*hot/mass;
        float change=room*(1.-exp(-mass*step_size*1.34));
        color+=light*change;
        room-=change;
    }
    float alpha=1.-room;
    if(alpha<.003) discard;
    ALBEDO=mix(color/alpha,ridge_air.rgb,1.-exp(-ridge_air.w*clip.x));
    ALPHA=alpha;
}
