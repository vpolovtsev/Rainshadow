shader_type spatial;
// [FICTIONAL] Painterly exposure along the moving rack's forward axis.
// The leading light travels inside a widening strand of white exhaust.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/lift.gdshaderinc"
instance uniform vec3 sky : instance_index(2);

// Same curve as the point source. No second, diverging jet.
instance uniform vec3 arc : instance_index(3);
void vertex(){
    float t=cue.x;
    float v=1.-exp(-.85*t);
    float span=cue.w;
    vec3 flow=drift*.763*t+sky*(.58*t+.73*v);
    half_box=vec3(2.28+6.17*v,2.42+6.66*v,3.41+span*.5+4.32*v);
    float u=min(.5,span/max(arc.z,.001));
    vec2 width=arc.xy*(.5*u*(1.-u));
    half_box.xy+=abs(width);
    center=flow+vec3(width,-span*.5);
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
    float step_size=(clip.y-clip.x)/cue.z;
    float t=cue.x;
    float span=cue.w;
    float v=1.-exp(-.85*t);
    float fire=(1.-smoothstep(33.,49.,span))*smoothstep(.0,.036,t)*smoothstep(.0,1.2,arc.z-span);
    float dissipate=1.-smoothstep(.793,4.801,t);
    float forward=pow(max(.0,dot(ray,sun)),5.);
    vec3 offset=cue.y*vec3(.336,.74,.521);
    vec3 flow=sky*(.58*t+.73*v)+drift*(.763*t);
    vec3 color=vec3(.0);
    float room=1.;
    for(int i=0;i<44;++i){
        float d=clip.x+float(i)*step_size;
        if(d>=clip.y || room<.008) break;
        vec3 local=eye+(d+.5*step_size)*ray;
        float along=-local.z;
        float fraction=clamp(along/max(.001,arc.z),.0,1.);
        local.xy-=arc.xy*(fraction*(1.-fraction));
        float tail=span-along;
        // A fresh thread at the tip, a thick, slower boiling column
        // further down. Wind catches the oldest part first.
        float spent=max(.0,t-.608*sqrt(clamp(along/37.,.0,1.)));
        float develop=1.-exp(-4.69*spent);
        float borne=smoothstep(.0,5.,tail)*(.437+.563*develop);
        vec3 p=local-flow*borne;
        float width=.278+.973*develop+1.92*v*v+.385*smoothstep(.0,8.,tail);
        width*=1.-.247*smoothstep(12.,38.,along);
        float hot_size=.232+.324*smoothstep(.0,1.75,tail);
        float nozzle=length(vec2(length(local.xy)/hot_size,(tail-1.39)/2.09));
        float radius=length(p.xy)/width;
        if((along< -3.-v || radius>2.31 || tail< -1.) && (fire<.004 || nozzle>1.81)) continue;
        vec3 q=(p+vec3(.0,.0,.247*t))*(.208/(.63+.81*v));
        q.z*=.726;
        vec4 base=eddies(q*.514+offset.zxy);
        vec3 turn=q+offset+.081*base.xyz-sky*.077*t;
        vec4 curls=eddies(turn);
        vec4 fine=eddies(q.yzx*3.03+offset.yzx+.087*curls.zxy+.091*t);
        vec2 fold=.317*base.xy+.195*curls.yz+.062*fine.zx;
        float edge=.423*base.w+.296*curls.w+.216*fine.w;
        vec2 wall=p.xy/width+fold;
        float outside=length(wall);
        float shape=1.-outside+edge;
        float gas=smoothstep(-.313,.477,shape)*(1.-smoothstep(1.61,2.31,radius));
        gas*=smoothstep(-1.661-v,1.1,along+edge)*smoothstep(-.81,.91,tail+edge);
        gas*=(1.-smoothstep(24.,50.,along))*dissipate*(1.594-1.238*v);
        // A sharply lit point with a wider golden collar behind it. Keep
        // the glow in the cloud so solid objects still mask the exposure.
        float white=1.-nozzle+edge*.417;
        float heat=smoothstep(-.297,.468,white)*fire;
        float mass=gas+heat*3.76;
        if(mass<.002) continue;
        vec3 shade=scattering(turn,curls.w,vec3(wall,.09),mass,forward);
        vec3 light=shade*vec3(.74,.764,.781)*(.963+.263*wall.y+.132*curls.x+.086*fine.z)*gas/mass;
        float spill=exp(-.286*abs(tail-1.273)-.673*outside);
        light+=vec3(1.,.48,.176)*(9.75*fire*spill);
        vec3 core=mix(vec3(1.,.347,.068),vec3(1.,.933,.731),smoothstep(-.171,.674,white));
        light+=core*(37.+162.*smoothstep(.0,.66,white))*heat/mass;
        float change=room*(1.-exp(-mass*step_size*1.652));
        color+=light*change;
        room-=change;
    }
    float alpha=1.-room;
    if(alpha<.003) discard;
    ALBEDO=mix(color/alpha,ridge_air.rgb,1.-exp(-ridge_air.w*clip.x));
    ALPHA=alpha;
}
