shader_type spatial;
// [FICTIONAL] Presentation rig, movement and surface response use game values.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://code/column/grade.gdshaderinc"
#include "res://code/column/soil.gdshaderinc"
global uniform float wetness;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D contour : filter_linear, repeat_enable;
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
varying vec3 texel;
varying float weather;
varying float loading;

varying float contact;
void vertex() {
    texel = VERTEX;
    weather = INSTANCE_CUSTOM.z;
    loading = INSTANCE_CUSTOM.y>.5 ? pickup.y : pickup.x;
    contact = 0.;
    if (belt) {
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
        texel = local + vec3(0.,weather,0.0);
    } else if (pneumatic) {
        // Flatten the tread in road space, never in rotating tyre space. The bead
        // stays circular while the sidewall bulges a little just ahead of the patch.
        vec2 up = normalize((transpose(mat3(MODEL_MATRIX))*axle_up).yz);
        float drop = -dot(VERTEX.yz,up);
        float deflated = smoothstep(.79,.995,burnout);
        float limit = mix(.953,.822,deflated);
        contact = smoothstep(.66,limit,drop);
        float rubber = smoothstep(.62,.88,length(VERTEX.yz));
        vec2 shear = vec2(-up.y,up.x);
        float slide = dot(VERTEX.yz,shear);
        VERTEX.yz += up*max(drop-limit,0.);
        VERTEX.yz += shear*slide*(.24*contact*deflated*rubber);
        VERTEX.x *= 1.+(.067+.31*deflated*rubber)*contact;
    }
}

void fragment() {
    vec2 plane = texel.zy + vec2(.51,-.79)*texel.x;
    vec4 grit = texture(grain,plane*.83);
    float rub = smoothstep(.56,.82,grit.b);
    float steel = smoothstep(.058,.131,COLOR.r);
    float grit_patch = smoothstep(.448,.756,grit.a+.079*weather);
    float outer = 0.;
    float burnish = 0.;
    float rub_strip = 0.;
    vec3 paint = COLOR.rgb;
    if (belt) {
        // The edge loops polish brighter than the recessed dark tread blocks.
        outer = smoothstep(.19,.252,abs(texel.x));
        burnish = outer*steel*(.41+.57*rub);
    } else {
        float radius = length(texel.yz);
        float bead = pneumatic ? .54 : .72;
        // A dark bead and a chalky scuff ring separate the tyre from the dish.
        // Narrow mould lines fade before they can crawl at tactical distance.
        float aa = max(fwidth(radius),.004);
        float border = 1.-smoothstep(.006,.02+aa,abs(radius-bead));
        float edge = 1.-smoothstep(.011,.028+aa,abs(radius-.887));
        float rings = 1.-smoothstep(.021,.075,aa);
        outer = smoothstep(bead,bead+.113,radius);
        rub_strip = smoothstep(.873,1.,radius);
        burnish = steel*(border*.69+.164*rub)*rings;
        paint = mix(COLOR.rgb,enamel*(COLOR.r*4.8),steel*.76);
        paint *= 1.+rings*(.41*edge-.314*border);
        paint *= .73+.27*smoothstep(.27,.486,texel.x);
    }
    float wet = wetness*clamp(.29+.84*grit.b+.19*outer,0.,1.);
    float dust = (.048+.073*weather+grit_patch*(.286+.215*outer))*(1.-.43*rub_strip);
    vec3 earth = mix(vec3(.071,.048,.035),vec3(.205,.147,.098),grit_patch);
    paint = mix(paint,vec3(.267,.235,.189),burnish);
    float occlusion = mix(.874,.49,contact);
    ALBEDO = mix(paint,earth,dust)*(.615+.712*grit.b)*occlusion*(1.-wet*(.21+.42*dust));
    float finish = mix(.837-.163*rub-.132*rub_strip,.592-.321*burnish,steel);
    ROUGHNESS = clamp(finish+.178*dust-.363*wet,.203,.956);
    METALLIC = (belt ? .33+.347*burnish : .093*steel+.677*burnish)*(1.-dust);
    CLEARCOAT = wet*(.31+.28*steel);
    CLEARCOAT_ROUGHNESS = .192+.22*dust;
    if (pickup.x+pickup.y>.002) {
        vec4 clay = texture(sediment,plane*(belt ? 1.53 : .69)+vec2(.37,.61)*weather);
        float bed = belt ? .83-.26*burnish : .29+.66*outer-.15*rub_strip;
        float mask = clamp(1.07*bed+1.67*(clay.b-.49)+.59*(grit.b-.44),.034,1.);
        clinging(clay,mask*loading,ALBEDO,ROUGHNESS,METALLIC,CLEARCOAT);
        grit.rg += (clay.rg-.5)*mask*loading;
    }
    vec3 burned = vec3(.016,.014,.012)*(.46+grit.b);
    burned = mix(burned,vec3(.103,.089,.074),steel*(.09+.57*grit_patch));
    if (pneumatic && burnout>.95) {
        float rust = smoothstep(.26,.73,grit.b+.28*weather-.16);
        burned = mix(vec3(.009,.008,.007),mix(vec3(.046,.039,.034),vec3(.112,.068,.037),rust),steel);
        burned *= .87+.42*grit.b;
    }
    ALBEDO = mix(ALBEDO,burned,burnout*.93);
    ROUGHNESS = mix(ROUGHNESS,.93,burnout);
    CLEARCOAT *= 1.-burnout;
    if (!FRONT_FACING) {
        NORMAL = -NORMAL;
    }
    vec2 slope = grit.rg-vec2(.502);
    vec3 wear = vec3(.51*slope.x-.79*slope.y,slope.y,slope.x);
    NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX*MODEL_MATRIX)*wear*(.49+.71*dust));
}
