shader_type spatial;
// [FICTIONAL] Local, advected flow at a pipe or valve. The second,
// detached layer lives in field space after it leaves the stream.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

global uniform vec4 ridge_sun;
global uniform vec4 ridge_key;
global uniform vec4 ridge_fill;
global uniform vec4 ridge_air;
uniform sampler3D turbulence : filter_linear, repeat_enable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D opaque : hint_screen_texture, filter_linear, repeat_disable;
uniform float quality=2.;
uniform float heat_gain=1.;

varying flat vec3 up;
varying flat vec3 eye;
varying flat vec4 cue;
// Vapor, fire and broad grille are independent of the heat channel.
varying flat vec3 wash;
varying flat float base;
varying flat vec2 bounds;
varying vec3 local;

void vertex(){
    float span=length(MODEL_MATRIX[1].xyz);
    base=length(MODEL_MATRIX[0].xyz)/span;
    // Unitless plume coordinates. Use the origin as the mouth, even
    // for an outward-facing exhaust on a tilted deck.
    vec3 source=MODEL_MATRIX[3].xyz;
    mat3 local_basis=transpose(mat3(normalize(MODEL_MATRIX[0].xyz),
        normalize(MODEL_MATRIX[1].xyz),normalize(MODEL_MATRIX[2].xyz)));
    eye=local_basis*(CAMERA_POSITION_WORLD-source)/span;
    up=local_basis*vec3(.105,1.,.034);
    cue=INSTANCE_CUSTOM;
    wash=COLOR.rgb;
    bounds=vec2(.754+base,span);
    local=vec3(VERTEX.x*2.*bounds.x,VERTEX.y*1.16+.503,VERTEX.z*2.*bounds.x);
    VERTEX=local*vec3(1./base,1.,1./base);
}

float range_at(vec2 uv,mat4 proj){
    float z=textureLod(scene_depth,uv,.0).r;
    vec4 p=proj*vec4(2.*uv-1.,z,1.);
    return length(p.xyz)/max(p.w,.000001);
}

void fragment(){
    vec3 lo=vec3(-bounds.x,-.077,-bounds.x);
    vec3 hi=vec3(bounds.x,1.083,bounds.x);
    vec3 dir=normalize(local-eye);
    vec3 inv=1./mix(dir,vec3(.000001),lessThan(abs(dir),vec3(.000001)));
    vec3 a=(lo-eye)*inv, b=(hi-eye)*inv;
    vec3 front=min(a,b), back=max(a,b);
    float start=max(.0,max(front.x,max(front.y,front.z)));
    float stop=min(range_at(SCREEN_UV,INV_PROJECTION_MATRIX)/bounds.y,min(back.x,min(back.y,back.z)));
    if(start>=stop) discard;

    // Constrain the interval to the actual tapered core before taking
    // samples. A narrow cap remains connected to a moving source.
    float radial=dot(dir.xz,dir.xz);
    float along=clamp(-dot(eye.xz,dir.xz)/max(.001,radial),start,stop);
    float estimate=clamp(eye.y+dir.y*along,.0,1.);
    float reach=(base*(1.+.791*wash.b)+.061+.61*estimate)/max(.58,sqrt(radial));
    start=max(start,along-reach);
    stop=min(stop,along+reach);
    if(stop<=start) discard;
    int count=(quality>1.5 ? 24 : (quality>.5 ? 14 : 8));
    float dt=(stop-start)/float(count);
    float total=.0;
    float lit=.0;
    float gas=.0;
    float flame=.0;
    vec2 distortion=vec2(.0);
    float depth=.0;
    for(int j=0;j<24;j++){
        if(j>=count)break;
        float t=start+(float(j)+.5)*dt;
        vec3 p=eye+dir*t;
        float u=clamp(p.y,.0,1.);
        float radius=base+(.169+.079*cue.z)*u+.055*u*u;
        vec2 axis=p.xz-up.xz*u*u*(.281+.037*cue.z);
        // The grille begins as a broad, shallow wake. Roll the
        // lower half up as the column spreads away from the opening.
        float wide=wash.b*(1.-smoothstep(.18,.83,u));
        axis.x/=1.+.77*wide;
        axis.y*=1.+.251*wide;
        if(dot(axis,axis)>3.61*radius*radius)continue;
        vec3 c=vec3(axis.x,p.y,axis.y)*vec3(1.627,.924,1.627);
        c+=vec3(cue.x*.023,-cue.x*.749,cue.x*.054);
        vec4 warp=textureLod(turbulence,c,.0)*2.-1.;
        vec4 fine=textureLod(turbulence,c*2.073+.142*warp.yzx+vec3(.0,-cue.x*.426,.0),.0)*2.-1.;
        axis+=u*(warp.xz*.104+fine.yx*.043);
        float d=length(axis)/radius;
        float fold=.942-d+.417*warp.w+.272*fine.w;
        float ramp=smoothstep(-.024,.022,p.y)*(1.-smoothstep(.329,1.,p.y));
        float amount=smoothstep(-.29,.764,fold)*ramp*(.79+.332*fine.x+.43*warp.y)*dt/(.019+radius);
        // The cool, opaque part of the stream blooms downstream.
        // Leave a clear path through the first hot column.
        float white=mix(1.,.087+1.43*smoothstep(.068,.431,u),wash.r);
        float fire=wash.g*smoothstep(.143,.97,fold+.27*fine.x-.31*d)
            *(1.-smoothstep(.17,.684,u+.281*warp.x));
        flame+=amount*fire*(1.42+.917*fine.w);
        gas+=amount*white;
        total+=amount;
        lit+=amount*clamp(.524+.298*d+.361*fine.y+.358*dot(up,p),.0,1.);
        distortion+=amount*(warp.xy+.552*fine.zw)*(.763+.769*u);
        if(quality>.5 && wash.b>.0){
            vec4 ripple=textureLod(turbulence,c*5.341+.139*fine.xyz-cue.x*vec3(.0,.96,.21),.0)*2.-1.;
            distortion+=amount*ripple.xz*.427;
        }
        depth+=amount*t;
    }
    if(total<.004) discard;
    float shade=lit/total;
    float flash=pow(max(dot(ridge_sun.xyz,normalize((INV_VIEW_MATRIX*vec4(VERTEX,.0)).xyz)),.0),4.);
    vec3 sunlight=ridge_key.rgb*ridge_sun.w*(.098+.201*shade+.092*flash);
    vec3 sky=ridge_fill.rgb*(.477+.576*shade);
    vec3 pigment=mix(vec3(.045,.043,.04),vec3(.73,.76,.781),cue.z*cue.z);
    vec3 light=pigment*(sunlight+sky);
    float reach_m=depth/total*bounds.y;
    light=mix(light,ridge_air.rgb,1.-exp(-ridge_air.w*reach_m));
    float opacity=1.-exp(-cue.y*gas);
    if(flame>.001){
        float power=min(flame,1.47);
        vec3 burn=mix(vec3(1.,.143,.016),vec3(1.,.707,.291),smoothstep(.21,.982,power));
        light+=burn*power*power*4.93;
        opacity=max(opacity,1.-exp(-flame*1.82));
    }
    // Refraction precedes alpha effects. Reject displaced samples from
    // foreground silhouettes and keep Fast mode free of screen reads.
    float hot=min(.994,(quality>.5 ? cue.w : .0)*heat_gain)*smoothstep(.053,.715,total);
    if(hot>.01){
        vec2 dv=distortion/total*vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.)*.00684;
        vec2 uv=SCREEN_UV+dv*min(1.,hot*1.28);
        // Reject the shifted ray on a foreground hull edge. A second
        // test halfway to the bent sample protects thin vertical rails.
        if(all(greaterThan(uv,vec2(.0))) && all(lessThan(uv,vec2(1.))) &&
            range_at(uv,INV_PROJECTION_MATRIX)>reach_m-.021 &&
            range_at(mix(uv,SCREEN_UV,.5),INV_PROJECTION_MATRIX)>reach_m-.021){
            float heat=.722*hot*(1.-opacity);
            light=(light*opacity+textureLod(opaque,uv,.0).rgb*heat)/max(.00001,opacity+heat);
            opacity+=heat;
        }
    }
    ALBEDO=light;
    ALPHA=opacity;
}
