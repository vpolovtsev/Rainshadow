shader_type spatial;
// [FICTIONAL] World-space curls and lit condensation. Shorter paths
// at a distance still integrate the same mass up to the first surface.
render_mode cull_front, unshaded, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://code/atmos/exhaust_flow.gdshaderinc"
uniform int samples=13;
varying vec3 rear;
varying flat vec3 eye;
varying flat vec3 light_dir;

void vertex(){
    stream=INSTANCE_CUSTOM;
    style=COLOR.rgb;
    extent=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
    mat3 axes=transpose(mat3(MODEL_MATRIX[0].xyz/extent.x,MODEL_MATRIX[1].xyz/extent.y,MODEL_MATRIX[2].xyz/extent.z));
    eye=axes*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)/extent;
    sunward=axes*ridge_sun.xyz;
    light_dir=normalize(sunward/extent);
    roof=axes[1];
    rear=VERTEX*2.;
    VERTEX=rear;
}

void fragment(){
    vec3 ray=normalize(rear-eye);
    vec2 span=outer(eye,ray);
    float z=textureLod(scene_depth,SCREEN_UV,.0).r;
    vec4 back=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,z,1.);
    float metric=length(ray*extent);
    float stop=min(span.y,length(back.xyz)/max(back.w,.000001)/metric);
    if(stop<=span.x)discard;
    float dt=(stop-span.x)/float(samples);
    float pass=1.;
    vec3 light=vec3(.0);
    float pale=clamp(stream.a,.0,1.);
    float warm=style.y;
    float white=style.z;
    float age=stream.y;
    float f=pow(max(.0,dot(ray,light_dir)),5.);
    vec3 direct=ridge_key.rgb*ridge_sun.w*(.207+.271*f);
    vec3 sky=ridge_fill.rgb;
    vec3 soot=mix(vec3(.061,.058,.055),vec3(.143,.198,.254),smoothstep(.07,.49,pale));
    vec3 pigment=mix(soot,vec3(.743,.768,.775),smoothstep(.33,.988,pale));
    vec3 ash=mix(vec3(.179,.141,.115),vec3(.409,.391,.364),smoothstep(.36,1.,age));
    pigment=mix(pigment,ash,.411*warm);
    for(int j=0;j<samples;j++){
        vec3 p=eye+ray*(span.x+(float(j)+.5)*dt);
        vec4 dust=roll(p,samples>6);
        if(dust.x<.001)continue;
        float exposed=dot(p,light_dir);
        float rim=smoothstep(-.707,.78,exposed+.438*dust.z);
        float absorb=dust.x*max(.0,.731-exposed);
        if(samples>6){
            absorb=roll(p+light_dir*.342,false).x+.368*dust.x;
            if(samples>14)absorb+=.529*roll(p+light_dir*.627,false).x;
        }
        float sun=exp(-absorb*(1.214+.57*warm))*(.371+.867*rim);
        float lifted=smoothstep(.0,.78,dust.x-absorb*.68);
        float scatter=(.092+.251*warm)*sun*(.326+.697*lifted)*rim;
        float high=smoothstep(-.74,.731,dot(roof,p)+dust.w*.283);
        float cut=1.-exp(-dust.x*dt*stream.b*(1.597+.801*white));
        vec3 tint=pigment*max(.134,1.+.311*dust.z+.261*dust.w);
        vec3 local=tint*(sky*(.507+.417*high)+direct*(.072+.972*sun));
        local+=direct*scatter;
        float fade=warm*(1.-smoothstep(.01,.129,age));
        local+=vec3(1.,.28,.058)*fade*fade*smoothstep(.129,.617,dust.y+.143*dust.z)*1.282;
        light+=local*(pass*cut);
        pass*=1.-cut;
    }
    float opacity=1.-pass;
    if(opacity<.002)discard;
    ALBEDO=mix(light/opacity,ridge_air.rgb,1.-exp(-ridge_air.w*span.x*metric));
    ALPHA=opacity;
}
