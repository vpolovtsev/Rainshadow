shader_type spatial;
// [FICTIONAL] Front-to-back extinction with a short secondary light
// integral. Terminate at real terrain, people, buildings and vehicles.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/screen_bank.gdshaderinc"
// With no light grid the exposed upper rolls used to bleach out.
// Retain the previous response for the comparison rig only.
uniform bool previous_response=false;
varying vec3 rear;
varying flat vec3 eye;

void vertex(){
    VERTEX=mix(LOW,HIGH,VERTEX+.5)*bank.z;
    rear=VERTEX/bank.z;
    eye=(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)/bank.z;
}

void fragment(){
    vec3 ray=normalize(rear-eye);
    vec2 span=limits(eye,ray);
    float z=textureLod(scene_depth,SCREEN_UV,.0).r;
    vec4 back=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,z,1.);
    float end=min(span.y,length(back.xyz)/max(.000001,back.w)/bank.z);
    if(end<=span.x || bank.w<.001) discard;
    float count=clamp((span.y-span.x)*16.,5.,feed.w);
    float dt=(span.y-span.x)/count;
    vec3 sun=ridge_sun.xyz;
    float forward=pow(max(dot(ray,sun),.0),5.);
    vec3 key=ridge_key.rgb*ridge_sun.w*(.264+.253*forward);
    vec3 sky=ridge_fill.rgb;
    float pass=1.;
    vec3 light=vec3(0.);
    float strength=bank.w*(.82+.67*feed.z);
    vec3 tint=vec3(.703,.733,.759);
    for(int i=0;i<60;i++){
        float t=span.x+float(i)*dt;
        if(t>=end || pass<.007) break;
        float step_size=min(dt,end-t);
        vec3 raw=eye+ray*(t+.5*step_size);
        vec3 p=above_grade(raw);
        float fade=soften(raw)*smoothstep(-.362,.015,p.y);
        if(fade<.002 || p.y>1.99) continue;
        vec3 q=moving_coordinate(p);
        vec4 w=curl(q*.523+vec3(bank.x*.0081,.0,-bank.x*.021));
        vec3 spun=q+w.xyz*.106;
        vec4 f=curl(spun);
        float edge=shape(p,w,f);
        if(edge<-.35) continue;
        vec4 fine=vec4(.0);
        if(feed.w>12.){
            fine=curl(spun*2.67+.103*f.xyz+vec3(.0,-bank.x*.113,bank.x*.082));
            edge+=(.178+.151*grade.z)*fine.w;
            if(feed.w>32.) edge+=.063*curl(q*6.71+fine.xyz*.187-bank.x*vec3(.27,.22,.04)).w;
        }
        float mist=smoothstep(-.178,.136,edge);
        float depth=mist*fade*(.463+1.84*max(edge,.0));
        if(depth<.002) continue;
        float side=dot(vec3(p.x,p.y-.34,p.z),sun);
        float rim=.49*side;
        float cover=edge-.44*side;
        if(feed.w>12.){
            vec4 local_light=curl(spun+sun*.057);
            vec4 far_light=curl(spun+sun*.177);
            rim+=.57*(f.w-local_light.w)+.29*fine.w;
            cover+=.284*(far_light.w-f.w);
        }
        float gradient=smoothstep(-.306,.391,rim);
        float shade=1.-.937*smoothstep(-.043,.52,cover);
        float top=smoothstep(-.145,1.142,p.y);
        float haze=1.-smoothstep(.008,.86,depth);
        vec3 albedo=mix(vec3(.526,.516,.482),tint,clamp(.394+top+.267*haze,.0,1.));
        vec3 ambient=sky*(.317+.495*top+.328*haze+.174*gradient);
        vec3 lit=key*(.108+.101*top+.947*shade*(.447+.678*gradient));
        if(!previous_response){
            // Approximate a narrower sun lobe and darker hollow using
            // samples that the independent fallback already fetched.
            ambient*=.927+.153*(1.-top);
            lit*=.666+.134*gradient+.065*f.w;
            lit+=key*(.16*f.w+.23*w.w)*(.23+.77*shade);
            lit=max(vec3(.0),lit);
        }
        float cut=1.-exp(-2.18*strength*depth*(step_size*bank.z));
        light+=pass*albedo*(ambient+lit)*cut;
        pass*=1.-cut;
    }
    float alpha=1.-pass;
    if(alpha<.002) discard;
    ALBEDO=mix(light/alpha,ridge_air.rgb,1.-exp(-ridge_air.w*span.x*bank.z));
    ALPHA=1.-pass*smoothstep(.007,.029,pass);
}
