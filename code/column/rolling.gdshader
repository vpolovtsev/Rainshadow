shader_type spatial;
// [FICTIONAL] Presentation rig, movement and surface response use game values.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://code/column/grade.gdshaderinc"
#include "res://code/column/pressure.gdshaderinc"
#include "res://code/column/soil.gdshaderinc"
global uniform float wetness;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D contour : filter_linear, repeat_enable;
const bool loose_rubber=false;
uniform bool belt = false;
uniform bool pneumatic = false;
uniform vec3 enamel : source_color;
uniform vec3 scale_pad;
instance uniform vec2 scroll : instance_index(1);
instance uniform vec4 left_ride : instance_index(2);
instance uniform vec4 right_ride : instance_index(3);
instance uniform vec3 axle_up : instance_index(4) = vec3(0.0,1.0,0.0);
instance uniform vec3 left_inset : instance_index(5);
instance uniform vec3 right_inset : instance_index(6);
instance uniform float burnout : instance_index(7) = 0.;
instance uniform vec4 chip0 : instance_index(8) = vec4(0.);
instance uniform vec4 chip1 : instance_index(9) = vec4(0.);
instance uniform vec4 chip2 : instance_index(10) = vec4(0.);
instance uniform vec4 chip3 : instance_index(11) = vec4(0.);
instance uniform vec4 chip4 : instance_index(12) = vec4(0.);
instance uniform vec4 chip5 : instance_index(13) = vec4(0.);
instance uniform bool stripped : instance_index(15) = false;
varying flat vec4 scar;
varying vec3 texel;
varying float weather;
varying float loading;

varying float contact;
varying float bruise;
varying vec3 tooth_u;
varying vec3 tooth_v;
void vertex() {
    texel = VERTEX;
    scar=vec4(0.);
    weather = INSTANCE_CUSTOM.z;
    loading = INSTANCE_CUSTOM.y>.5 ? pickup.y : pickup.x;
    contact = 0.;
    bruise = 0.;
    tooth_u=vec3(0.);
    tooth_v=vec3(0.);
    if (!pneumatic && INSTANCE_CUSTOM.w>.046 && INSTANCE_CUSTOM.w<.651) {
        int slot=int(INSTANCE_CUSTOM.w*10.+.5);
        scar=slot<=3?(slot==1?chip0:(slot==2?chip1:chip2)):
                     (slot==4?chip3:(slot==5?chip4:chip5));
    }
    if (belt && scar.w>.0) scar.y+=weather;
    if (belt && stripped) {
        // The CPU owns the pose. Preserve the shoe coordinates used by
        // the contour so a scratch stays with the very same link.
        VERTEX*=vec3(scale_pad.x,1.,scale_pad.y);
        NORMAL=normalize(NORMAL/vec3(scale_pad.x,1.,scale_pad.y));
        texel=VERTEX+vec3(.0,weather,.0);
        tooth_u=mat3(MODELVIEW_MATRIX)[0];
        tooth_v=mat3(MODELVIEW_MATRIX)[1];
    } else if (belt) {
        bool right = INSTANCE_CUSTOM.y > .5;
        float u = INSTANCE_CUSTOM.x + (right ? scroll.y : scroll.x);
        // RG: profile centre in longitudinal/vertical coordinates. BA: unit tangent.
        vec4 road = textureLod(contour,vec2(u,.5),0.0);
        vec2 t = normalize(road.ba);
        mat2 frame = mat2(t,vec2(-t.y,t.x));
        vec3 local = VERTEX*vec3(scale_pad.x,1.0,scale_pad.y);
        vec2 p = road.rg + frame*local.zy;
        vec4 ride = right ? right_ride : left_ride;
        vec3 inset = right ? right_inset : left_inset;
        float lift = running_height(p.x,ride,inset);
        VERTEX = vec3(local.x, p.y + lift*(1.0-smoothstep(.42,1.05,p.y)), p.x);
        NORMAL = normalize(NORMAL/vec3(scale_pad.x,1.,scale_pad.y));
        NORMAL.zy = frame*NORMAL.zy;
        tooth_u=mat3(MODELVIEW_MATRIX)[0];
        tooth_v=mat3(MODELVIEW_MATRIX)*vec3(.0,t.x,-t.y);
        texel = local + vec3(0.,weather,0.0);
        if (INSTANCE_CUSTOM.w<.042) VERTEX=vec3(.0);
    } else if (pneumatic) {
        // Flatten the tread in road space, never in rotating tyre space. The bead
        // stays circular while the sidewall bulges a little just ahead of the patch.
        scar=INSTANCE_ID<3?(INSTANCE_ID==0?chip0:(INSTANCE_ID==1?chip1:chip2)):
                           (INSTANCE_ID==3?chip3:(INSTANCE_ID==4?chip4:chip5));
        // Wheel transforms already carry the local terrain height.
        if (INSTANCE_ID>=6) scar=INSTANCE_ID==6?left_ride:right_ride;
        if (stripped) texel*=vec3(.83,.72,.72);
        vec2 radial=texel.yz/max(length(texel.yz),.001);
        tooth_u=mat3(MODELVIEW_MATRIX)*vec3(0.,radial.y,-radial.x);
        tooth_v=mat3(MODELVIEW_MATRIX)*vec3(0.,-radial);
        tooth_u/=max(.001,length(tooth_u));
        tooth_v/=max(.001,length(tooth_v));
        vec2 up = normalize((transpose(mat3(MODEL_MATRIX))*axle_up).yz);
        float deflated=smoothstep(.79,.995,burnout);
        VERTEX=pressure_shape(VERTEX,up,deflated,clamp(1.-INSTANCE_CUSTOM.w,0.,1.),INSTANCE_CUSTOM.x,contact,bruise);
    }
}

#include "res://code/column/tyre.gdshaderinc"
