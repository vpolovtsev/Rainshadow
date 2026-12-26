shader_type spatial;
// [FICTIONAL] A shutter interval, held in world space. Rotate the ribbon
// for a moving lens even on pause. The opaque depth test hides it behind cover.
render_mode blend_add, depth_draw_never, unshaded, cull_disabled, shadows_disabled;
instance uniform vec4 pigment : instance_index(0);
instance uniform vec4 exposure : instance_index(1);
varying vec2 mark;
varying float transmission;
varying float extent;

void vertex() {
    vec3 head=MODEL_MATRIX[3].xyz;
    vec3 heading=-MODEL_MATRIX[2].xyz;
    vec3 to_eye=CAMERA_POSITION_WORLD-head;
    float depth=length(to_eye);
    vec3 transverse=cross(heading,to_eye);
    float clear=length(transverse)/max(.001,depth);
    vec3 right=clear>.0001?normalize(transverse):INV_VIEW_MATRIX[0].xyz;
    vec3 vertical=normalize(cross(normalize(to_eye+vec3(.000001)),right));
    float pixel=2.*depth/(PROJECTION_MATRIX[1].y*VIEWPORT_SIZE.y);
    // Integrate the thin core over the pixel footprint. Otherwise
    // a one-pixel flash vanishes into temporal antialiasing.
    float thick=smoothstep(.013,.042,exposure.x);
    float width=max(exposure.x,pixel*mix(1.17,1.92,thick));
    float x=VERTEX.x+.5;
    float end_on=1.-smoothstep(.0,.16,clear);
    float length_m=exposure.y;
    extent=max(.1,length_m/width);
    vec3 pos=head+heading*((x-1.)*length_m);
    pos+=right*VERTEX.y*width*5.4;
    pos+=mix(heading,vertical,end_on)*width*(2.*x-1.)*2.;
    mark=vec2(mix(-length_m/width-2.,2.,x),VERTEX.y*5.4);
    transmission=exposure.z*mix(.69,1.,smoothstep(.0,.67,exposure.x/width))*mix(1.,.58,end_on);
    POSITION=PROJECTION_MATRIX*(VIEW_MATRIX*vec4(pos,1.));
}

void fragment(){
    float tail=smoothstep(-extent-1.,.1,mark.x);
    float r=length(vec2(max(mark.x,.0),mark.y));
    float tip=exp(-1.64*dot(mark,mark));
    float core=exp(-5.16*r*r);
    float skirt=exp(-.91*r*r);
    vec3 incandescent=mix(pigment.rgb,vec3(1.,.94,.711),.68*core*tail);
    vec3 radiance=incandescent*(.106*skirt+core*.89)*tail*tail;
    radiance+=pigment.rgb*(.236*tip);
    ALBEDO=radiance*pigment.a*1.36;
    ALPHA=transmission;
}
