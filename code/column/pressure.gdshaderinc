// [FICTIONAL] Match the last loaded contact on the first frame of
// separated rubber. The dish has no active puncture channel.
vec3 pressure_shape(vec3 point, vec2 up, float deflated, float deflection, float phase,
                    out float contact, out float bruise){
    bruise=0.;
    float drop = -dot(point.yz,up);
    float limit = mix(.953,.822,deflated)-.227*deflection;
    if(deflection>.0) {
        float phi=phase*6.28318530718;
        float reach=length(point.yz);
        vec2 azimuth=point.yz/max(.001,reach);
        float focus=dot(azimuth,vec2(cos(phi),sin(phi)));
        float arc=smoothstep(.909,.996,focus)*smoothstep(.556,.713,reach);
        float cut=sin(point.x*32.+point.z*6.81)+sin(point.y*41.+point.x*13.);
        bruise=clamp(arc*deflection*1.64*(.94+.34*cut),0.,1.);
        point.x+=arc*deflection*(.041+.033*cut);
        point.yz-=azimuth*arc*deflection*(.097+.034*cut);
        drop=-dot(point.yz,up);
    }
    contact = smoothstep(.66,limit,drop);
    float rubber = smoothstep(.62,.88,length(point.yz));
    vec2 shear = vec2(-up.y,up.x);
    float slide = dot(point.yz,shear);
    point.yz += up*max(drop-limit,0.);
    point.yz += shear*slide*(.24*contact*max(deflated,deflection)*rubber);
    point.x *= 1.+(.067+.31*max(deflated,deflection)*rubber)*contact;
    return point;
}
