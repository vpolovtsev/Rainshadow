shader_type spatial;
// [FICTIONAL] A hot point, a narrow core, then a soft displaced roll.
// All segments share the charge clock, including the light at the exit.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
global uniform vec4 ridge_sun;
global uniform vec4 ridge_key;
global uniform vec4 ridge_fill;
global uniform vec4 ridge_air;
uniform sampler3D turbulence : filter_linear, repeat_enable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform bool fine=false;
varying vec3 rear;
varying flat vec4 state;
varying flat vec3 eye;
varying flat vec3 span;
varying flat vec3 toward;

void vertex(){
    state=INSTANCE_CUSTOM;
    span=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
    mat3 axis=transpose(mat3(MODEL_MATRIX[0].xyz/span.x,MODEL_MATRIX[1].xyz/span.y,MODEL_MATRIX[2].xyz/span.z));
    toward=axis*ridge_sun.xyz;
    eye=axis*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)/span;
    rear=VERTEX*2.;
    VERTEX=rear;
}

void fragment(){
    vec3 ray=normalize(rear-eye);
    float mid=-dot(eye,ray);
    vec3 closest=eye+mid*ray;
    float chord=1.-dot(closest,closest);
    if(chord<=.0)discard;
    float a=max(.0,mid-sqrt(chord));
    float b=mid+sqrt(chord);
    float z=textureLod(scene_depth,SCREEN_UV,.0).r;
    vec4 scene=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,z,1.);
    float meters=length(span*ray);
    b=min(b,length(scene.xyz)/max(.000001,scene.w)/meters);
    if(b<=a)discard;
    int count=fine?11:6;
    float stride=(b-a)/float(count);
    vec3 seed=vec3(.143,.889,.371)*state.x*8.371+state.y*vec3(-.128,-.19,.287);
    float pass=1.;
    vec3 color=vec3(.0);
    for(int i=0;i<count;i++){
        vec3 p=eye+ray*(a+(float(i)+.5)*stride);
        vec3 q=seed+p*vec3(.227,.218,.323);
        vec4 w=textureLod(turbulence,q,.0)*2.-1.;
        vec4 f=textureLod(turbulence,q*2.69+w.xyz*.096,.0)*2.-1.;
        float dist=length(p+.216*w.zxy+.127*f.xyz);
        float rag=.263*w.w+.121*f.w;
        float weight=(1.-smoothstep(.12,.924,dist-rag))*(1.-smoothstep(.73,1.,length(p)));
        float opacity=1.-exp(-1.861*weight*state.z*stride);
        float beam=smoothstep(-.75,.523,dot(p,toward)+.43*w.z+.221*f.x);
        vec3 light=ridge_fill.rgb*(.697+.362*beam)+ridge_key.rgb*ridge_sun.w*(.051+.182*beam);
        vec3 flare=vec3(1.,.409,.131)*state.w*(1.+1.38*weight);
        color+=(light*vec3(.789,.819,.858)+flare)*opacity*pass;
        pass*=1.-opacity;
    }
    float alpha=1.-pass;
    if(alpha<.003)discard;
    ALBEDO=mix(color/alpha,ridge_air.rgb,1.-exp(-ridge_air.w*a*meters));
    ALPHA=alpha;
}
