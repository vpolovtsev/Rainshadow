shader_type spatial;
// [FICTIONAL] All charges from one launcher share a path integral,
// including the light absorbed by the rolls between them.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://code/atmos/screen_light.gdshaderinc"
uniform sampler3D turbulence : filter_linear, repeat_enable;
instance uniform vec4 detail : instance_index(2);
varying vec3 rear;
varying flat vec3 eye;

void vertex(){
    rear=VERTEX+.5;
    VERTEX*=region.xyz;
    eye=(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)/region.xyz+.5;
}

void fragment(){
    vec3 ray=normalize((rear-eye)*region.xyz);
    vec3 axis=ray/region.xyz;
    vec2 span=interval(eye,axis);
    float z=textureLod(scene_depth,SCREEN_UV,.0).r;
    vec4 back=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,z,1.);
    float end=min(span.y,length(back.xyz)/max(.000001,back.w));
    if(end<=span.x)discard;
    float cells=length(axis*lattice.xyz)*(span.y-span.x);
    float steps=clamp(cells*.897,6.,lattice.w);
    float stride=(span.y-span.x)/steps;
    float phase=dot(ray,ridge_sun.xyz);
    float forward=pow(max(.0,phase),5.);
    vec3 sun=ridge_key.rgb*ridge_sun.w*(.226+.298*forward+.052*phase*phase);
    vec3 sky=ridge_fill.rgb;
    // The sub-cell folds travel with the air in world space. No
    // screen-space dither, new grain, or view-dependent noise seed.
    float quality=smoothstep(21.,43.,lattice.w);
    vec3 scale=region.xyz*detail.w;
    float pass=1.;
    vec3 light=vec3(0.);
    for(int i=0;i<87;i++){
        float t=span.x+float(i)*stride;
        if(t>=end || pass<.006)break;
        float step_size=min(stride,end-t);
        vec3 p=eye+axis*(t+.5*step_size);
        vec4 sample_light=optics(p);
        if(sample_light.r<.00034)continue;
        vec3 q=detail.xyz+(p-.5)*scale;
        vec4 twist=textureLod(turbulence,q*.724,.0)*2.-1.;
        vec4 fine=textureLod(turbulence,q*1.973+.134*twist.xyz,.0)*2.-1.;
        float erosion=.551*twist.w+.641*fine.w;
        if(lattice.w>48.){
            vec4 filaments=textureLod(turbulence,q*4.961+.137*fine.yzx,.0)*2.-1.;
            erosion+=.328*filaments.w;
        }
        float raw=sample_light.r*(1.+quality*clamp(erosion,-.927,1.14));
        float opacity=1.-exp(-raw*step_size);
        if(opacity<.0001)continue;
        float edge_fold=.234*(fine.w-twist.w)+.126*dot(fine.xyz,ridge_sun.xyz);
        float direct=clamp(sample_light.g*(1.+edge_fold*quality),.0,1.);
        float high=sample_light.b;
        float edge=1.-smoothstep(.043,2.36,sample_light.r);
        float top=smoothstep(.16,.774,p.y);
        // A cooler sky contribution remains under the curling lip.
        // A second, wider lobe returns a little light to the core.
        vec3 fill=sky*(.657+.369*high+.218*top+.087*edge);
        vec3 key=sun*(.078+.108*top+.678*direct+.122*sqrt(max(direct,.0)));
        vec3 cloud=mix(vec3(.554,.525,.481),vec3(.762,.79,.816),.361*edge+.539*top+.099*high);
        vec3 local=cloud*(fill+key)*(1.+quality*edge_fold*.289)
            +vec3(1.,.417,.115)*sample_light.a;
        light+=local*(pass*opacity);
        pass*=1.-opacity;
    }
    float alpha=1.-pass;
    if(alpha<.002)discard;
    ALBEDO=mix(light/alpha,ridge_air.rgb,1.-exp(-ridge_air.w*span.x));
    ALPHA=1.-pass*smoothstep(.006,.021,pass);
}
