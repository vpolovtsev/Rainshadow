// [FICTIONAL] Body-space folds, peeled coating and the edge of the primer.
// One atlas for every body. Detached parts remain rigid. No chart depends
// on a split mesh normal, the camera, elapsed time or simulation outcomes.
instance uniform vec3 cab_axis : instance_index(2) = vec3(0.);
uniform sampler2DArray creases : filter_linear_mipmap_anisotropic, repeat_disable;

int panel_tile(int j) {
    return (int(floor(fire_seed*17.+.125))+5*j)&15;
}

vec4 panel_mark(int j) {
    return j==0 ? strike0 : (j==1 ? strike1 : (j==2 ? strike2 : strike3));
}

mat3 panel_axes(vec3 centre) {
    vec3 side=normalize(vec3(centre.x<0. ? -1. : 1.,clamp((centre.y-1.25)*.56,-.23,.62),centre.z*.12));
    vec3 along=normalize(vec3(-side.z,0.,side.x));
    return mat3(along,cross(along,side),side);
}

// [FICTIONAL] The rail yields at two local creases. Keep a long unbroken
// section almost straight. The lower frame and the axles remain independent.
vec3 panel_sag(vec3 p) {
    if (loss<.999) return vec3(0.);
    float bias=sin(fire_seed*1.72);
    float skew=cos(fire_seed*3.36);
    float high=smoothstep(.18,2.43,p.y);
    float edge=smoothstep(.54,1.15,abs(p.x));
    float seam=p.z-strike0.z+.18*(p.y-1.4)+.18*skew*p.x;
    float other=p.z-strike3.z-.25*(p.y-1.4)-.28*bias*p.x;
    float fold=max(0.,1.-abs(seam)*1.47);
    float tuck=max(0.,1.-abs(other)*2.14);
    float bend=fold*(.131+.029*bias)+.082*tuck;
    float settle=.071+.021*p.x*bias+.036*clamp(p.z*.44,-1.,1.)*skew;
    return vec3((.028*skew-.56*sign(p.x)*edge*bend)*high,-high*(settle+bend),.036*high*bias*edge);
}

// [FICTIONAL] A crease crosses the actual cab. The frame, glass return
// and interior carry one shared reference, independent of vehicle length.
vec3 press_sheet(vec3 p) {
    float top=smoothstep(cab_axis.y-.71,cab_axis.y+.35,p.y);
    float bias=sin(fire_seed*2.05);
    float side=smoothstep(.32,.91,abs(p.x));
    float local=p.z-cab_axis.z;
    float crease=abs(local+.268*p.x+.29*bias);
    float pinch=1.-smoothstep(.014,.243,crease);
    float crush=top*(1.-smoothstep(.045,1.24,crease));
    float pull=top*(1.-smoothstep(1.1,1.85,abs(local)));
    return vec3(-sign(p.x)*side*(.084*crush+.059*pinch*top),
                -.165*crush-.065*pinch*top+.018*side*pull*bias,
                .063*pull*(.46*sign(p.x)+.54*bias));
}

// [FICTIONAL] Every level uses the same low-pass height, so shared vertices
// move by the same amount on either side of a mesh or material transition.
vec3 fold_body(vec3 point) {
    if (loss<=0.) return point;
    vec3 bend=vec3(0.);
    for (int j=0;j<4;j++) {
        vec4 mark=panel_mark(j);
        if (mark.w<=0.) continue;
        float span=1.29*mark.w;
        vec3 delta=point-mark.xyz;
        if (dot(delta,delta)>.5*span*span) continue;
        mat3 frame=panel_axes(mark.xyz);
        vec3 coord=transpose(frame)*delta/span;
        float proximity=1.-smoothstep(.149,.47,abs(coord.z));
        if (proximity<=0. || dot(coord.xy,coord.xy)>.25) continue;
        vec3 lookup=vec3(coord.xy+.5,float(panel_tile(j)));
        float height=(textureLod(creases,lookup,2.).r*255.-128.)/744.;
        bend+=frame[2]*(height*proximity*span);
    }
    point+=bend*inversesqrt(1.+dot(bend,bend)*6.);
    return point;
}

// [FICTIONAL] Use paint and gradients from the same tile as the vertex
// pass. Project the grain onto each face. At a corner the fold continues
// over the return but the painted chip narrows to avoid a stretched stripe.
void fold_finish(vec3 p, vec3 axis_hint, mat3 local_view, float variation,
                 vec3 geometric, vec3 to_eye,
                 inout vec3 normal, inout vec3 albedo, inout float roughness,
                 inout float metallic, inout float clearcoat) {
    vec3 dx=dFdx(p);
    vec3 dy=dFdy(p);
    vec3 slope=vec3(0.);
    vec3 surface_axis=axis_hint*inversesqrt(max(.000001,dot(axis_hint,axis_hint)));
    float coat_loss=0.;
    float shaped=0.;
    for (int j=0;j<4;j++) {
        vec4 mark=panel_mark(j);
        if (mark.w<=0.) continue;
        float span=1.29*mark.w;
        vec3 delta=p-mark.xyz;
        if (dot(delta,delta)>.5*span*span) continue;
        mat3 frame=panel_axes(mark.xyz);
        mat3 chart=transpose(frame)*(1./span);
        vec3 coord=chart*delta;
        float proximity=1.-smoothstep(.149,.47,abs(coord.z));
        if (proximity<=0. || dot(coord.xy,coord.xy)>.25) continue;
        float cosine=dot(surface_axis,frame[2]);
        vec3 lookup=vec3(coord.xy+.5,float(panel_tile(j)));
        vec4 layer=textureGrad(creases,lookup,(chart*dx).xy,(chart*dy).xy);
        float edge=proximity*(1.-smoothstep(.147,.25,dot(coord.xy,coord.xy)));
        vec2 change=(layer.gb*255.-128.)/72.;
        slope+=frame*vec3(change,0.)*(cosine*edge);
        coat_loss=max(coat_loss,layer.a*edge*smoothstep(.12,.54,abs(cosine)));
        shaped=max(shaped,edge*clamp((128.-255.*layer.r)/123.,0.,1.));
    }
    // Remove the normal component so newly angled faces keep their sign.
    slope-=surface_axis*dot(surface_axis,slope);
    float dull=smoothstep(.76,.998,loss);
    vec3 turned=normalize(normal-local_view*slope*(.94-.33*dull));
    // [FICTIONAL] On thin returns a folded face can turn past its smooth
    // normal. Limit the shading correction to those backlit triangles.
    float magnitude=dot(geometric,geometric);
    if (magnitude>1.e-20 && (shaped>.0001 || dot(slope,slope)>.0001)) {
        vec3 face=geometric*inversesqrt(magnitude);
        if (dot(face,to_eye)<0.) face=-face;
        float agreement=smoothstep(.047,.43,dot(turned,face))*smoothstep(.017,.136,dot(turned,to_eye));
        vec3 geometric_view=normalize(face+.08*to_eye);
        turned=normalize(mix(geometric_view,turned,agreement));
    }
    normal=turned;
    if (coat_loss>.012) {
        float bare=smoothstep(.46,.823,coat_loss);
        float worn=smoothstep(.038,.406,coat_loss);
        float heat=dull*smoothstep(.26,.83,variation+.31*shaped);
        vec3 primer=mix(vec3(.253,.219,.163),vec3(.419,.419,.391),variation);
        vec3 metal=mix(vec3(.148,.147,.137),vec3(.384,.387,.382),variation);
        vec3 finish=mix(primer,metal,bare);
        finish=mix(finish,vec3(.142,.061,.029),heat*.85);
        finish*=1.-.48*shaped;
        albedo=mix(albedo,finish,worn*(.93-.39*dull));
        roughness=mix(roughness,.74-.431*bare+.09*variation+.13*heat,worn);
        metallic=mix(metallic,.068+.86*bare*(1.-.78*heat),worn);
        clearcoat*=1.-worn;
    }
}
