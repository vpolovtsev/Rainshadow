// [FICTIONAL] Vehicle windows share the original fracture atlas with the
// buildings. The tag is constant across a pane, including either side of a
// UV seam. The first marks can affect different windows at different times.
// Match the range used by pipeline/column/panels.gd for this cab.
uniform float pane_span = 10.;
uniform sampler2DArray panes : filter_linear_mipmap_anisotropic, repeat_disable;

float window_tile(float id) {
    return float((int(id)*7+int(floor(fire_seed*13.+.25)))&15);
}

vec4 vehicle_glass(vec2 uv, vec2 dx, vec2 dy, vec4 tag) {
    float id=floor(255.*tag.a+.5);
    if (id<=0. || id>=254.) return vec4(0.);
    vec3 center=(tag.rgb-vec3(.5,0.,.5))*vec3(4.,4.,pane_span);
    float reach=1.-smoothstep(.14,1.73,closest_scar(center));
    float start=.075+.344*float((int(id)*53+int(fire_seed*23.))&127)/127.;
    float age=smoothstep(start,start+.58,max(reach,smoothstep(.37,.93,loss)));
    if (age<=0.) return vec4(0.);
    vec2 scale=vec2(center.x<0.?-1.13:1.13,1.12);
    vec2 cell=clamp((uv-.5)*scale+.5,vec2(0.),vec2(1.));
    vec4 data=textureGrad(panes,vec3(cell,window_tile(id)),dx*scale,dy*scale);
    float fine=1.-smoothstep(.03,.154,max(length(dx),length(dy)));
    float gap=smoothstep(data.r-.035,data.r+.035,age*.82)*(1.-smoothstep(.931,.989,data.r));
    gap=mix(.572*smoothstep(.36,1.,age),gap,fine);
    float crack=smoothstep(.0,.22,age)*(1.-.82*gap)*fine;
    return vec4(gap,data.gb*crack,(data.a-.5)*crack);
}
