// [FICTIONAL] Pressed lens relief shared by moving and parked vehicles.
// Vertical flutes in a clear glass bowl change width between stamped
// bands. A fine concentric lens spreads the light behind coloured glass.
vec3 ribs(vec2 p, float aspect, float close, float aa, bool clear) {
    vec2 coord=p*vec2(aspect,1.);
    if(!clear) {
        float r=length(coord);
        float tooth=fract(r*11.91);
        float phase=tooth*6.283185307;
        float groove=.5+.5*cos(phase+.514*sin(phase));
        vec2 radial=coord/max(r,.047);
        float edge=smoothstep(.18,.91,r);
        float fineness=1.-smoothstep(.013,.06,aa*max(1.,aspect));
        return vec3(radial*(.048-.277*groove),(.29-.47*groove)*(1.-.18*edge))*fineness;
    }
    vec2 grid=coord*vec2(6.32,2.91);
    grid.x*=mix(.842,1.12,step(.336,p.y));
    float k=smoothstep(.32,.375,abs(p.y-.043));
    float facet=fract(grid.x+.5)-.5;
    float rib=.5+.5*cos(6.2831853*facet);
    float seam=smoothstep(.395,.496,abs(facet));
    float horizontal=smoothstep(.45,.496,abs(fract(grid.y+.5)-.5));
    float fineness=1.-smoothstep(.026,.101,aa*max(1.,aspect));
    vec2 tilt=vec2(.198*facet-.174*seam,.038*sin(grid.y*6.2831853));
    vec3 panel=vec3(tilt,.137*rib-.174*seam-.104*horizontal);
    float ring=sin(length((coord-vec2(.0,.052))*vec2(.95,1.28))*78.41);
    return panel*(.78+.19*k)*fineness+vec3(.027*coord*ring,.085*ring)*close*(1.-k);
}
