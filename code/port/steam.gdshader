shader_type spatial;
// [FICTIONAL] Rolling water vapour spilling out of the pad. The
// upper edge rises later than the two fronts travelling over the apron.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/lift.gdshaderinc"
instance uniform vec4 vents : instance_index(2);

void vertex(){
    float t=cue.x;
    float surge=1.-exp(-1.056*t);
    float roll=1.-exp(-.32*t);
    center=vec3(drift.x*t,1.51+5.39*roll+t*.415,drift.z*t);
    half_box=vec3(4.14+27.68*surge,3.91+9.97*roll+1.4*t,4.29+19.73*surge);
    VERTEX=center+2.*half_box*VERTEX;
    place=VERTEX;
    mat3 inv=transpose(mat3(MODEL_MATRIX));
    eye=inv*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
    sun=inv*ridge_sun.xyz;
}

void fragment(){
    vec3 ray=normalize(place-eye);
    vec2 clip=limits(ray,SCREEN_UV,INV_PROJECTION_MATRIX);
    if(clip.y<=clip.x) discard;
    float step_m=(clip.y-clip.x)/cue.z;
    float t=cue.x;
    float surge=1.-exp(-1.056*t);
    float roll=1.-exp(-.32*t);
    float left=1.-exp(-1.48*t);
    float born=smoothstep(.0,.158,t);
    float room=1.;
    vec3 color=vec3(.0);
    float forward=pow(max(.0,dot(ray,sun)),6.);
    float density_scale=born*(1.-smoothstep(3.49,11.93,t));
    vec3 wind=vec3(drift.x*t,.0,drift.z*t);
    vec3 fly=vec3(vents.x,vents.z,vents.y)*.916;
    vec3 source=vec3(.0,1.19,.0);
    for(int i=0;i<44;++i){
        float d=clip.x+float(i)*step_m;
        if(d>=clip.y || room<.008) break;
        vec3 sample_pos=eye+(d+step_m*.5)*ray;
        vec3 p=sample_pos-wind;
        if(p.y<-.31) continue;
        float side=p.x<.0?-1.:1.;
        float r=1.194+5.6*surge+4.28*roll;
        vec3 motion=vec3(-side*(.094*roll+.113*t),-.122*t,.0);
        vec3 q=p*(.166/(1.+1.31*roll))+motion+fly;
        vec4 swirl=eddies(q*.533);
        vec4 curls=eddies(q*1.414+swirl.xyz*.143);
        vec3 spun=p+r*(.318*swirl.ywz+.184*curls.zxy);
        vec3 centre=spun-vec3(.0,.731+t*.59+2.1*roll,1.27*roll);
        vec3 lead=spun-vec3(side*(.26+15.812*left),1.33+2.87*roll+t*.54,side*1.65*surge);
        vec3 flank=spun-vec3(side*8.937*surge,.37+2.63*roll+t*.38,-6.841*surge);
        vec3 crown=spun-vec3(side*6.52*roll,3.07+11.13*roll+t*.86,.57);
        float lo=length(centre*vec3(.537,1.36,1.));
        float mid=length(lead*vec3(.837,1.083,1.14));
        float off=length(flank*vec3(.939,1.281,1.18));
        float column=length(crown*vec3(1.21,.714,1.09))+.743*r*(1.-roll);
        float edge=min(min(lo,mid),min(off,column))/r;
        if(edge>2.13)continue;
        vec4 fine=eddies(q.zxy*3.63+.113*curls.xzy-.047*t);
        vec4 thread=eddies(q.yzx*7.31+.128*fine.yzx-.021*t);
        float soil=.276*swirl.w+.45*curls.w+.308*fine.z+.135*thread.w;
        float density=smoothstep(-.34,.72,1.-edge+soil)*smoothstep(-.29,.22,p.y);
        if(density<.002)continue;
        vec3 face=lo<mid?centre:lead;
        if(off<lo && off<mid) face=flank;
        if(column<min(lo,min(mid,off))) face=crown;
        vec3 normal=normalize(face/r+.501*curls.yzx+.189*fine.xzy);
        vec3 light=scattering(q*1.414+swirl.xyz*.143,curls.w,normal,density,forward);
        vec3 albedo=mix(vec3(.78,.824,.888),vec3(.464,.392,.276),
                .38*(1.-smoothstep(.0,3.21,p.y))*(1.-roll));
        light*=albedo*(.626+.51*smoothstep(1.3,8.9,p.y));
        float heat=cue.w*exp(-length(sample_pos-source)*.292);
        light+=vec3(1.,.344,.058)*heat*7.22;
        float alpha=1.-exp(-density*density_scale*step_m*(1.771-1.21*roll));
        color+=light*(alpha*room);
        room*=1.-alpha;
    }
    float opacity=1.-room;
    if(opacity<.005) discard;
    ALBEDO=mix(color/opacity,ridge_air.rgb,1.-exp(-ridge_air.w*clip.x));
    ALPHA=opacity;
}
