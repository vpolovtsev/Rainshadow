shader_type spatial;
// [FICTIONAL] Empty cabins admit real light through the opposite pane.
// Each side ages independently and breaks in its own local window chart.
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;
#include "res://code/hamlet/fold.gdshaderinc"
#include "res://code/hamlet/glass.gdshaderinc"
#include "res://code/hamlet/rain.gdshaderinc"

void vertex() {
    local=VERTEX;
    group=UV2.x;
    porch=squeeze.x>.0 ? shade_origin : MODEL_MATRIX[3].xz;
    address=glass_address(porch)+int(37.*group);
    sash=vec4(1.,.0,1.,1.);
    vec3 damage;
    VERTEX=fold_car(VERTEX,UV2,damage);
    wear=damage;
}

void fragment() {
    vec3 n=normalize(NORMAL);
    if(dot(n,VIEW)<.0) n=-n;
    float pixel=max(length(dFdx(VERTEX)),length(dFdy(VERTEX)));
    float q=fract(float(address)*.0961);
    float stress=wear.x*(.79+.49*wear.y+.18*q);
    if(squeeze.x>.0) stress=min(1.46,stress*1.49);
    vec4 rect=sash_chart(sash);
    vec2 chart=mix(rect.xy,rect.zw,UV);
    vec2 sheet=chart*vec2(.25,.5);
    vec4 loss=broken_glass(chart,dFdx(sheet),dFdy(sheet),stress,sash,address);
    vec4 rain=rain_window(chart,sash,address,loss.x,wetness,field_time,pixel);
    vec4 water=texture(finishes,vec3(UV+vec2(q,.28*q),2.));
    vec2 bend=(water.rg-.5)*(.039+wetness*.15)+loss.w*vec2(.169,-.177)+rain.xy;
    n=normalize(n+vec3(bend,0.));
    vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
    float grazing=pow(1.-clamp(dot(VIEW,n),.0,1.),3.);
    vec2 edge=min(UV,1.-UV);
    float rim=1.-smoothstep(.008,.051,min(edge.x,edge.y));
    float film=clamp(.37*water.b+rim*.61+wetness*water.a,.0,1.);
    float soot=wear.x*(.53+.4*wear.y);
    ALBEDO=vec3(.011,.023,.032)*(1.-soot)*(1.-.833*loss.y)+vec3(.019*film);
    NORMAL=n;
    SPECULAR=.256;
    ROUGHNESS=.138+.149*film+soot*.43;
    EMISSION=kerb_sky(r)*(.314+.473*grazing)*(1.-.66*film)*(1.-.73*rain.z)*(1.-soot);
    EMISSION+=vec3(.705,.84,.961)*(.723*loss.z+.648*rain.w)*(1.-dusk*.883);
    float opacity=.572+grazing*.58+.32*film+loss.z*.36+rain.z*.237;
    ALPHA=clamp(opacity,.0,1.)*(1.-loss.x)*(1.-.58*smoothstep(.7,1.31,stress));
}
