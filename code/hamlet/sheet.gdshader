shader_type spatial;
// [FICTIONAL] An occupied light keeps the original sash, pane boundaries,
// contact grime and fracture masks. Clear areas reveal the moving room.
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;

#include "res://code/hamlet/glass.gdshaderinc"
#include "res://code/hamlet/rain.gdshaderinc"
global uniform float field_time;
global uniform float wetness;
uniform sampler2DArray courtyard : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray finishes : filter_linear_mipmap, repeat_enable;
instance uniform vec4 frame_tag=vec4(1.);
instance uniform vec2 room_time=vec2(0.);
instance uniform int building_id=0;
varying vec3 along;
varying vec3 down;

void vertex() {
    sash=frame_tag;
    address=building_id;
    along=normalize(mat3(MODELVIEW_MATRIX)*vec3(-1.,0.,0.));
    down=normalize(mat3(MODELVIEW_MATRIX)*vec3(0.,-1.,0.));
}

void fragment() {
    vec4 rect=sash_chart(sash);
    vec2 q=mix(rect.xy,rect.zw,UV);
    vec2 sheet=q*vec2(.25,.5);
    vec4 loss=broken_glass(q,dFdx(sheet),dFdy(sheet),room_time.y,sash,address);
    float dusk=room_time.x;
    float soot=1.-.75*smoothstep(.23,.78,room_time.y);
    vec2 edge=min(q,1.-q);
    float reveal=smoothstep(.011,.118,min(edge.x,edge.y));
    vec4 water=texture(finishes,vec3(q+fract(float(address)*vec2(.273,.413)),2.));
    vec2 bend=.021*(q-.5)+wetness*(water.rg-.5)*.27+loss.w*vec2(.16,-.11);
    float footprint=max(length(dFdx(VERTEX)),length(dFdy(VERTEX)));
    vec4 drops=rain_window(q,sash,address,loss.x,wetness,field_time,footprint);
    bend+=drops.xy;
    NORMAL=normalize(NORMAL+along*bend.x+down*bend.y);
    vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    vec2 horizon=vec2(atan(r.x,r.z)/TAU+.51,clamp(.748-r.y*1.15,.018,.978));
    vec3 street=texture(finishes,vec3(horizon,3.)).rgb;
    vec3 canopy=texture(courtyard,vec3(.52+.39*r.x+.057*r.z,clamp(.796-.68*r.y,.03,.976),2.)).rgb;
    vec3 reflection=mix(canopy,street*street,smoothstep(-.48,-.08,r.y)*.85);
    float grazing=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
    float film=clamp(water.b*.5+.53*(1.-reveal)+water.a*wetness,0.,1.);
    ALBEDO=(vec3(.014,.029,.042)+.035*film)*soot*(1.-.84*loss.y);
    ROUGHNESS=.113+.164*film;
    SPECULAR=.387;
    EMISSION=reflection*(.297+.47*grazing)*(1.-.77*film)*(1.-.951*dusk)*soot;
    ALBEDO*=1.-.69*drops.z;
    EMISSION=EMISSION*(1.-.75*drops.z)+vec3(.736,.856,.973)*drops.w*(.56-.49*dusk)*soot;
    EMISSION+=vec3(.75,.894,1.)*loss.z*(.684+.94*grazing)*(.12+.88*soot)*(1.-.89*dusk);
    float opacity=mix(.316,.164,dusk)+film*.31+.65*grazing+.54*loss.y+.512*loss.z;
    opacity+=.372*drops.z+.19*drops.w;
    ALPHA=clamp(opacity,0.,1.)*(1.-loss.x);
}
