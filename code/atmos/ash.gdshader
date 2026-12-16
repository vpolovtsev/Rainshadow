shader_type spatial;
// [FICTIONAL] Each small curl is an opaque, folded piece of geometry.
// Its instance transform is the surveyed landing plane.
render_mode skip_vertex_transform, cull_disabled, diffuse_burley;
global uniform float wetness;
instance uniform vec4 origin_age : instance_index(0);
instance uniform float opacity : instance_index(1);
varying flat float shade;
varying flat float fire;
varying flat float seam;

mat2 spin(float a){
    float c=cos(a);
    float s=sin(a);
    return mat2(vec2(c,s),vec2(-s,c));
}

void vertex(){
    float age=origin_age.w-INSTANCE_CUSTOM.x;
    float duration=INSTANCE_CUSTOM.y;
    float r=INSTANCE_CUSTOM.z;
    float seed=INSTANCE_CUSTOM.w;
    float angle=seed*6.283185;
    float t=clamp(age/duration,.0,1.);
    float flutter=1.-smoothstep(.881,.999,t);
    float u=1.-t;
    vec3 local=VERTEX;
    vec3 normal=NORMAL;
    // A common fold is creased and stretched differently for each curl.
    vec3 skew=vec3(.64+.46*fract(seed*8.1),.46+.78*fract(seed*43.1),.58+.54*seed);
    local*=skew;
    normal/=skew;
    vec3 spot=MODEL_MATRIX[3].xyz;
    if (t<1.){
        float time=t*duration;
        float arc=4.*t*u;
        float swing=sin(5.6*time+angle);
        float twist=cos(3.9*time+angle);
        vec2 ring=vec2(cos(angle),sin(angle));
        float height=duration*(.51+.54*fract(seed*13.79));
        vec3 launch=origin_age.xyz+vec3(ring.x*.69,-.31+.43*seed,ring.y*.64);
        spot=mix(launch,spot,t*(1.32-.32*t));
        spot.y+=height*arc*(1.43-.84*t)+arc*(.1*twist+.13*swing);
        spot.xz+=arc*vec2(.58*twist+.19*swing,.48*swing-.18*twist);
        // A short skip carries the trailing edge down into its rest pose.
        float skip=sin(3.14159*smoothstep(.916,1.,t));
        spot.y+=.084*skip;
        mat2 fold=spin(flutter*(time*(5.2+6.5*seed)+.9*swing)+skip);
        mat2 flip=spin(flutter*(time*(2.3+7.2*fract(seed*17.18))+.77*twist));
        local.xy=fold*local.xy;
        normal.xy=fold*normal.xy;
        local.yz=flip*local.yz;
        normal.yz=flip*normal.yz;
    }
    mat2 turn=spin(angle);
    local.xz=turn*local.xz;
    normal.xz=turn*normal.xz;
    float fade=opacity*smoothstep(.0,.085,age)*smoothstep(.216,.61,distance(spot,CAMERA_POSITION_WORLD));
    // Blend in the surface normal during the final turn.
    mat3 ground=mat3(MODEL_MATRIX);
    normal=normalize(mix(ground*normal,normal,flutter));
    local=mix(ground*local,local,flutter);
    NORMAL=mat3(VIEW_MATRIX)*normal;
    VERTEX=fade<.001 ? vec3(.0,.0,1.) : (VIEW_MATRIX*vec4(spot+local*r*fade,1.)).xyz;
    shade=fract(8.19*seed);
    fire=(1.-smoothstep(.19,.91+1.23*shade,age))*step(.65,fract(5.68*seed));
    seam=fract(17.24*seed);
}

void fragment(){
    float edge=abs(UV.x-.5)+.7*abs(UV.y-.5);
    float fibre=sin(47.*UV.x+seam*6.5)*sin(66.*UV.y+UV.x*8.1);
    float wrinkle=.29*fibre+.56*seam+.26*edge;
    float grey=.014+.38*smoothstep(.32,1.06,shade*.81+wrinkle*.49);
    grey*=FRONT_FACING ? .97 : .54;
    ALBEDO=vec3(1.,.962,.912)*grey*(1.-.31*wetness);
    EMISSION=vec3(2.71,.241,.019)*fire*smoothstep(.29,.61,edge+.16*fibre);
    ROUGHNESS=.92-.31*wetness;
    SPECULAR=.16;
}
