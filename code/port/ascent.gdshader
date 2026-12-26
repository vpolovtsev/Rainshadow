shader_type spatial;
// [FICTIONAL] Short columns of light merging into a rolling, brighter
// core behind the airframe. Vertices are in the engine cluster's frame.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/lift.gdshaderinc"

void vertex(){
    float distance_m=cue.y;
    float r=1.13+.157*distance_m;
    center=vec3(.0,-distance_m*.48,.0);
    half_box=vec3(r,.525*distance_m+.247,r);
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
    float t=cue.x;
    float step_m=(clip.y-clip.x)/cue.z;
    float contact=cue.w;
    vec3 light=vec3(.0);
    float room=1.;
    for(int i=0;i<40;++i){
        float d=clip.x+step_m*float(i);
        if(d>=clip.y || room<.006) break;
        vec3 p=eye+(d+step_m*.5)*ray;
        float down=-p.y;
        if(down<-.21 || down>cue.y) continue;
        float age=clamp(down/cue.y,.0,1.);
        float spread=1.-exp(-down*.372);
        float radius=.613+.196*spread+.084*down;
        if(length(p.xz)>1.42+down*.17) continue;
        // Fold the first few nodes into a central glow and a ring.
        float a=atan(p.z,p.x+.00001);
        float petal=(fract(a*1.27323954+.5)-.5)*.785398;
        float r=length(p.xz);
        float inlet=min(r,length(vec2(cos(petal)*r-.55,sin(petal)*r)));
        float weight=clamp((inlet-.17-down*.079)*7.,-1.,2.);
        vec3 uvw=vec3(p.x,p.y*.483,p.z)*.36+vec3(.0,t*6.91,.0)+drift;
        vec4 curl=eddies(uvw*.528);
        vec4 turn=eddies(uvw*1.71+.114*curl.yzx);
        vec4 tooth=eddies(uvw.zxy*3.614+turn.yxz*.076);
        vec2 warped=p.xz+radius*(.22*curl.xy+.156*turn.zw+.044*tooth.xw)*spread;
        float plume=mix(weight,length(warped)/radius-1.,smoothstep(.161,1.37,down));
        float breakup=(curl.z*.359+turn.y*.267+tooth.z*.131)*(.54+age*.856);
        float shock=contact*.136*sin(down*(6.2-.108*down));
        float hot=.29-plume+breakup+shock-.917*age*age;
        float weight_air=smoothstep(-.137,.617,hot)*(1.-smoothstep(.668,1.,age))*
                         smoothstep(-.18,.013,down);
        if(weight_air<.002) continue;
        float core=smoothstep(.0,1.15,hot+.276-.462*age);
        vec3 tint=mix(vec3(1.,.096,.011),vec3(1.,.426,.076),smoothstep(-.11,.61,hot));
        tint=mix(tint,vec3(.986,.961,.814),core);
        float glow=contact*(.86+15.97*core*core+5.67*weight_air)*(1.-.96*age*age);
        float optical=1.-exp(-weight_air*step_m*(1.833+core*4.419));
        light+=room*optical*tint*glow;
        room*=1.-optical;
    }
    float opacity=1.-room;
    if(opacity<.004) discard;
    ALBEDO=mix(light/opacity,ridge_air.rgb,1.-exp(-ridge_air.w*clip.x));
    ALPHA=opacity*smoothstep(.0,.18,contact);
}
