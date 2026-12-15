// [FICTIONAL] Each light collects its own rain, even on an unoccupied
// building. Mask the putty, the central bars and any missing glass.
#include "res://code/atmos/runoff.gdshaderinc"

vec4 rain_window(vec2 q, vec4 tag, int house, float missing, float wet, float t, float pixel) {
    if(wet<=.57 || tag.x<.5 || missing>=.999 || pixel>=.014) return vec4(.0);
    int seed;
    vec4 chart=pane_space(q,tag,house,seed);
    vec2 size=chart.zw*(tag.w>=16. ? vec2(2.97,1.28) : vec2(1.24,1.47));
    vec2 rim=min(chart.xy,1.-chart.xy)*size;
    float open_area=smoothstep(.01,.037,min(rim.x,rim.y));
    return rain_glass(chart.xy*size,size.y,t,float(seed),vec3(.0),pixel)*(open_area*wet*(1.-missing));
}
