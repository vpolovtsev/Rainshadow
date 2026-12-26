shader_type spatial;
// [FICTIONAL] Animated volume projections. All phase, color, cooling
// and density values are authored visual controls for the game.
render_mode skip_vertex_transform, depth_draw_never, cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2DArray rolls : filter_linear_mipmap, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
global uniform float wetness;
global uniform vec4 ridge_sun;
global uniform vec4 ridge_key;
#include "res://code/atmos/dust_light.gdshaderinc"
varying flat vec3 scatter;

varying flat vec2 turn;
varying flat vec3 phase;
varying flat vec3 pigment;
varying flat float flip;
varying flat float depth_band;
varying flat float strength;
varying flat float glow;
varying flat float wall;

void vertex(){
    vec3 eye=(VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz,1.)).xyz;
    vec2 span=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
    float first=floor(INSTANCE_CUSTOM.x);
    phase=vec3(first,first+1.,INSTANCE_CUSTOM.x-first);
    float angle=INSTANCE_CUSTOM.z;
    turn=vec2(cos(angle),sin(angle));
    flip=sign(INSTANCE_CUSTOM.w);
    strength=INSTANCE_CUSTOM.y*smoothstep(.12,.5+.23*span.x,-eye.z);
    depth_band=clamp(span.x*.195,.08,1.);
    mat2 spin=mat2(turn,vec2(-turn.y,turn.x));
    eye.xy+=spin*(VERTEX.xy*span);
    float variation=abs(INSTANCE_CUSTOM.w)-1.;
    float life=mod(INSTANCE_CUSTOM.x,24.)/23.;
    glow=0.;
    wall=step(2.,abs(INSTANCE_CUSTOM.w));
    if(first>=72.){
        glow=(3.4+2.9*variation)*(1.-smoothstep(.12,.94,life));
        pigment=vec3(.33,.099,.012);
    } else if(first>=48.){
        pigment=mix(vec3(.034,.031,.029),vec3(.205,.204,.209),smoothstep(.0,.9,life))*(.81+.41*variation);
    } else if(variation>=5.){
        // Low smoke from the motor, or light vapour at a valve.
        float pale=clamp(variation-5.+.084*life,.0,1.);
        wall=.0;
        pigment=mix(vec3(.044,.043,.04),vec3(.77,.788,.804),pale*pale);
    } else if(variation>3.){
        // [FICTIONAL] Cooler at the centre, warming as dust gets drawn in.
        wall=.0;
        pigment=mix(vec3(.403,.436,.461),vec3(.793,.797,.774),variation-3.);
        pigment=mix(pigment,vec3(.68,.62,.54),life*.76);
    } else if(variation>2.){
        // [FICTIONAL] Cold powder from the actual falling roof.
        pigment=mix(vec3(.561,.607,.67),vec3(.886,.924,.963),variation-2.);
        pigment*=.89+.138*life;
    } else if(wall>.5){
        // [FICTIONAL] Different dust on plaster, timber and earth.
        // Keep the darkest core low while the crest catches the sky.
        pigment=mix(vec3(.336,.228,.151),vec3(.459,.431,.392),variation-1.);
        pigment*=(1.-.28*wetness)*(.832+.227*life);
    } else {
        // Pale plaster dust and the warmer, heavier layer near the ground.
        pigment=mix(vec3(.64,.508,.395),vec3(.799,.754,.679),variation);
        pigment*=1.-.19*wetness;
    }
    scatter=vec3(.0);
    if(wall>.5 && first<48.){
        vec3 from_eye=MODEL_MATRIX[3].xyz-CAMERA_POSITION_WORLD;
        float facing=dot(from_eye,ridge_sun.xyz)/max(.001,length(from_eye));
        scatter=pigment*ridge_key.rgb*ridge_sun.w*dust_forward(facing);
    }
    VERTEX=eye;
}

void fragment(){
    vec2 uv=vec2(.5+(UV.x-.5)*flip,UV.y);
    vec4 a=texture(rolls,vec3(uv,phase.x));
    vec4 b=texture(rolls,vec3(uv,phase.y));
    vec4 s=mix(a,b,phase.z);
    if(s.r<.003) discard;
    if(wall>.5){
        // A smaller fold in the moving volume. Use the same local
        // coordinates and time on a held frame or a moving camera.
        vec2 roll=vec2(uv.y,1.-uv.x)*.826+vec2(.086,.093);
        vec4 fine=mix(texture(rolls,vec3(roll,phase.x)),texture(rolls,vec3(roll,phase.y)),phase.z);
        s.r*=.797+.449*fine.r;
        s.gb+=vec2(-1.,1.)*(fine.bg-.5)*.47;
        s.a=clamp(s.a+.424*(fine.a-.582),0.,1.);
    }
    float depth=textureLod(scene_depth,SCREEN_UV,0.).r;
    vec4 opaque=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
    float dz=VERTEX.z-opaque.z/max(.000001,opaque.w);
    float contact=smoothstep(.0,depth_band*(.52+.48*s.r),dz);
    // X and Y are the visibility differences between opposing lights in
    // the bake. Rotate them with the cloud, then add the sky-facing lobe.
    vec2 slope=mat2(turn,vec2(-turn.y,turn.x))*((s.gb*2.-1.)*vec2(flip,1.));
    NORMAL=normalize(vec3(1.86*slope,.55)+mat3(VIEW_MATRIX)*vec3(0.,.64,0.));
    float light=.4+.92*s.a;
    if(wall>.5){
        float height=dot(vec2(uv.x-.5,.5-uv.y),vec2(turn.y*flip,turn.x));
        float sky=smoothstep(-.32,.29,height);
        light=(.18+1.031*s.a)*(.517+.614*sky)*(1.-.291*s.r);
    }
    ALBEDO=pigment*light;
    float hot=s.r*(.35+.91*s.a);
    EMISSION=mix(vec3(1.,.083,.008),vec3(1.,.69,.237),smoothstep(.31,1.16,hot))*glow*hot;
    EMISSION+=scatter*(.58+.637*s.a)*(1.-.473*s.r);
    ALPHA=min(.984,strength*contact*s.r*(1.27-.27*s.r));
}
