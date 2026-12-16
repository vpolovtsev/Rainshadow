shader_type spatial;
// [FICTIONAL] A surveyed mantle shares the phase and rigid transform
// of its supporting roof. The thin drip edge and ice have real depth.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float field_time;
global uniform vec4 ridge_sun;
global uniform vec4 ridge_fill;
global uniform vec4 ridge_key;
global uniform float wetness;
uniform sampler2DArray photos : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D movement : filter_linear, repeat_disable;
uniform float fall=1.;
uniform bool physical=false;
uniform bool pinned=false;
uniform sampler2D pins : filter_nearest, repeat_disable;
instance uniform vec4 release_clock=vec4(1.e7,1.e7,.0,1.);
varying flat float frost_kind;
varying vec3 surface;
varying vec3 film;
varying vec3 across;
varying vec3 along;

vec3 swivel(vec4 q,vec3 v){
    return v+2.*cross(q.xyz,cross(q.xyz,v)+q.w*v);
}

void vertex(){
    bool front=UV2.x>.5;
    bool gone=release_clock.w+.002<COLOR.a;
    if(pinned) gone=gone || texelFetch(pins,ivec2(int(CUSTOM2.x+.5),0),0).r<.001;
    float released=front?release_clock.x:release_clock.y;
    float age=field_time-released;
    frost_kind=UV2.y;
    vec3 mounting=VERTEX-CUSTOM1.xyz;
    vec3 place=(MODEL_MATRIX*vec4(mounting,1.)).xyz;
    float seed=fract(dot(MODEL_MATRIX[3].xz,vec2(.3177,.7381)))*6.283185;
    float stripe=dot(place.xz,vec2(-.304,.953));
    float swirl=sin(1.19*stripe+2.31*seed)+.52*cos(1.63*mounting.x+.217*stripe+seed);
    float wind=dot(mounting.xz,vec2(MODEL_MATRIX[0].x,MODEL_MATRIX[2].x));
    float bank=1.026+.137*sin(seed)+.093*swirl+.239*tanh(.247*wind);
    float packing=clamp(fall*bank,.38,1.44);
    float thin=smoothstep(-.37,.97,swirl*.78-.27*wind+cos(3.27*seed));
    vec3 offset=CUSTOM1.xyz*packing;
    // A fixed subtraction over a shallow patch exposes an entire row
    // of slate. Remove a fraction of actual cover on a frozen roof.
    // Only thaw can strip it right back to the surface.
    float thaw=1.-smoothstep(.43,.68,fall);
    float dry=max(.0,offset.y)*(.081+.396*thin*thin);
    float melt=.044+.117*thin+.021*swirl;
    float scour=CUSTOM1.w*mix(dry,melt,thaw);
    vec3 right=vec3(1.,0.,0.);
    vec3 back=vec3(0.,0.,1.);
    // Ice uses the same mounting point as the rolled edge. A thin
    // metal roof can shed in patches while the lip remains attached.
    if(frost_kind>1.5){
        // Cull whole strands together even at a threshold mid-orbit.
        vec3 pivot=(MODEL_MATRIX*vec4(CUSTOM0.xyz,1.)).xyz;
        float far_ice=1.-smoothstep(52.,84.,distance(pivot,CAMERA_POSITION_WORLD));
        if(far_ice<.002) gone=true;
        // Extend the ends below the drip rail without shifting a root.
        offset.y-=UV.x*(.037+.107*COLOR.r)*smoothstep(.37,.812,fall);
        offset.y*=far_ice;
    }
    VERTEX=mounting+offset;
    VERTEX.y-=scour;
    surface=VERTEX+vec3(seed,0.,seed*1.26);
    film=vec3(packing,scour,0.);
    if(age>=.0 && !gone){
        float columns=float(textureSize(movement,0).x);
        float t=min(age,(columns-1.)*.02);
        float row=CUSTOM0.w;
        float rows=float(textureSize(movement,0).y);
        row=physical ? CUSTOM2.x : (floor(row/32.)*32.+mod(row+release_clock.z,32.));
        vec2 base=vec2((50.*t+.5)/columns,(2.*row+.5)/rows);
        vec4 q=textureLod(movement,base,0.);
        q=dot(q,q)>.001 ? normalize(q) : vec4(0.,0.,0.,1.);
        vec4 travel=textureLod(movement,base+vec2(0.,1./rows),0.);
        // Thin the plate as it tilts. The detached crust travels
        // independently. Dark slate and wood come back through the gaps.
        float crumble=smoothstep(.105,1.07,age);
        float channel=.5+.5*sin(2.3*mounting.x+4.1*mounting.z+1.61*swirl);
        float loss=crumble*(.28+.26*channel);
        VERTEX-=loss*offset;
        VERTEX.y-=crumble*(.008+.021*thin);
        vec3 piece=swivel(q,VERTEX-CUSTOM0.xyz);
        if(physical) piece.y=piece.y*max(.43,travel.w)-.63*(1.-travel.w);
        VERTEX=CUSTOM0.xyz+travel.xyz+piece;
        NORMAL=swivel(q,NORMAL);
        right=swivel(q,right);
        back=swivel(q,back);
        film.z=crumble;
        if(travel.w<=.001 || age>(columns-1.)*.02) gone=true;
    }
    across=normalize(mat3(MODELVIEW_MATRIX)*right);
    along=normalize(mat3(MODELVIEW_MATRIX)*back);
    if(gone) VERTEX=vec3(0.);
}

// Fixed local coordinates keep a hole still when a moving panel turns.
float fracture(vec2 p){
    vec2 cell=floor(p);
    vec2 f=fract(p);
    f=f*f*(3.-2.*f);
    vec4 n=dot(cell,vec2(1.,137.))+vec4(0.,1.,137.,138.);
    vec4 h=fract(vec4(.1031)*n);
    h*=h+33.33;
    h=fract(h*(h+h));
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

void fragment(){
    vec3 geo=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
    if(dot(geo,VIEW)<.0) geo=-geo;
    vec3 n=normalize(NORMAL);
    if(dot(n,geo)<.0) n=-n;
    vec3 key=mat3(VIEW_MATRIX)*ridge_sun.xyz;
    if(frost_kind>1.5){
        // Irregular transverse ridges catch narrow reflections. The
        // shadowed side carries a little of the sky and sunlit face.
        float phase=surface.y*189.7+14.9*surface.z+COLOR.r*4.58;
        float rings=sin(phase+.58*sin(.46*phase))*(1.-smoothstep(.85,3.41,fwidth(phase)));
        n=normalize(.84*n+.16*geo+mat3(VIEW_MATRIX)*vec3(.0,.22*rings,.0));
        float rim=1.-clamp(dot(VIEW,n),0.,1.);
        float through=pow(max(.0,dot(-VIEW,key)),5.)*ridge_sun.w;
        ALBEDO=mix(vec3(.22,.29,.353),vec3(.454,.571,.646),UV.x)*UV.y;
        ALBEDO*=.84+.126*COLOR.g+.14*rings;
        vec3 mirror=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
        float sky=smoothstep(-.16,.27,mirror.y);
        EMISSION=ridge_fill.rgb*(.064+.319*rim*rim+.188*sky)+ridge_key.rgb*.022*through;
        ALBEDO*=.62+.29*sky+.13*rim;
        ROUGHNESS=.083+.106*abs(rings);
        METALLIC=.083;
        SPECULAR=.63;
        NORMAL=n;
    }else{
        float near_view=1.-smoothstep(29.,79.,length(VERTEX));
        vec2 p=(surface.xz+surface.y*vec2(.182,-.236))*.339;
        // A fixed patch of crust erodes in place instead of dissolving
        // every panel to the same rectangle. It never affects an intact roof.
        float fringe_loss=.0;
        if(film.z>.001){
            vec2 r=p*2.92;
            vec2 crack=textureLod(detail,vec3(r*.74,4.),1.).rg-.5;
            r+=.37*crack;
            float wind=fracture(r*.872)*.47+fracture(r*2.471)*.31+fracture(r*6.93)*.19;
            wind+=.195*(textureLod(detail,vec3(r.yx*.57,4.),1.).w-.5)+crack.y*.18;
            float intact=clamp(wind,.048,.995)-film.z*1.116;
            if(intact<.0) discard;
            fringe_loss=1.-smoothstep(.0,.096,intact);
        }
        vec4 tone=texture(photos,vec3(p,4.));
        vec4 granules=texture(detail,vec3(p,4.));
        vec2 relief=granules.xy*2.-1.;
        float glint=.0;
        if(near_view>.001){
            vec4 small=texture(detail,vec3(p.yx*4.83,4.));
            relief+=(small.yx*2.-1.)*.391*near_view;
            glint=smoothstep(.76,.96,small.w)*near_view;
        }
        vec3 roll=across*relief.x+along*relief.y;
        roll-=n*dot(roll,n);
        n=normalize(mix(n,geo,.38)+roll*(.274+.377*near_view));
        float lee=clamp(.36+.64*dot(n,VIEW_MATRIX[1].xyz),.0,1.);
        float fringe=UV.x*(1.-UV.y);
        vec3 white=mix(vec3(.492,.556,.628),vec3(.821,.855,.886),granules.w);
        white=mix(white,tone.rgb*(.94+.06*tone.a),.326*near_view);
        vec3 albedo=white*mix(vec3(1.),vec3(.69,.794,.903),fringe);
        albedo*=mix(.79,1.,UV.y)*(.88+.124*COLOR.g)*(.92+.062*film.x);
        albedo*=1.-.657*film.y-.18*wetness;
        // Blue fill settles under each rounded lip and behind bumps.
        float exposed=smoothstep(.18,.834,lee);
        albedo*=mix(vec3(.737,.831,.90),vec3(.956,.974,.99),exposed);
        ALBEDO=albedo*(1.-.216*film.z-.227*fringe_loss);
        float scatter=pow(max(dot(-VIEW,key),0.),3.)*ridge_sun.w;
        EMISSION=ridge_fill.rgb*vec3(.018,.023,.03)*lee+ridge_key.rgb*scatter*fringe*.013;
        AO=clamp((.64+.36*tone.a)*UV.y+.049,.3,1.);
        ROUGHNESS=clamp(.527+.371*granules.z-.258*wetness-.271*glint,.28,.94);
        METALLIC=0.;
        SPECULAR=.276+.177*glint;
        NORMAL=n;
    }
}
