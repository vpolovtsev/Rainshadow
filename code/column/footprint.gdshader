shader_type spatial;
// [FICTIONAL] Presentation rig, movement and surface response use game values.
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_mix;

// The pressure field follows the opaque road itself. Apply after lighting, so a
// wet road's sky reflection is occluded along with the diffuse light beneath a cab.
#include "res://code/column/grade.gdshaderinc"
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 extent;
uniform vec4 stance; // half spacing, tread width, first and last ground contact
uniform vec4 stations; // centre, half length, two interior axles or outer contacts
uniform bool tracked;
instance uniform vec4 left_ride : instance_index(2);
instance uniform vec4 right_ride : instance_index(3);
instance uniform vec3 left_inset : instance_index(5);
instance uniform vec3 right_inset : instance_index(6);
varying flat vec3 centre;
varying flat vec3 across_axis;
varying flat vec3 up_axis;
varying flat vec3 along_axis;
varying flat float fade;

void vertex() {
    VERTEX = sign(VERTEX)*extent;
    across_axis = MODELVIEW_MATRIX[0].xyz;
    up_axis = MODELVIEW_MATRIX[1].xyz;
    along_axis = MODELVIEW_MATRIX[2].xyz;
    centre = MODELVIEW_MATRIX[3].xyz;
    fade = 1.-smoothstep(82.,163.,length(centre));
}

void fragment() {
    float depth = textureLod(scene_depth, SCREEN_UV, 0.).r;
    vec4 eye = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
    vec3 offset = eye.xyz/eye.w-centre;
    vec3 p = vec3(dot(offset,across_axis),dot(offset,up_axis),dot(offset,along_axis));
    if (any(greaterThan(abs(p),extent))) { discard; }

    // Use the very same seven sample curve as the wheels. A flat projection on a
    // ditch would either miss the road or shade the sides of the body instead.
    float side = clamp(.5+.5*p.x/stance.x,0.,1.);
    vec4 ride = mix(left_ride,right_ride,side);
    vec3 inset = mix(left_inset,right_inset,side);
    float road = running_height(p.z,ride,inset);
    float y = p.y-road;
    float receiver = 1.-smoothstep(.057,.188,max(y,-y*.48));

    // Keep the contact on the road, below the bulging sidewall.
    if (!tracked) {
        vec3 face=cross(dFdx(offset),dFdy(offset));
        float up=abs(dot(face,up_axis))/max(.000001,length(face));
        receiver*=mix(.118,1.,smoothstep(.22,.61,up));
    }

    float across = abs(p.x)-stance.x;
    float beyond = max(max(stance.z-p.z,p.z-stance.w),0.);
    float along = tracked ? beyond : min(min(abs(p.z-stations.z),abs(p.z-stations.w)),min(abs(p.z-stance.z),abs(p.z-stance.w)));
    // Broad penumbra from the body, a second lobe around each wheel, then
    // the very narrow, dark core where rubber interrupts almost all skylight.
    float body = (tracked ? .62 : .51)*(1.-smoothstep(-.54,.85,across));
    body *= 1.-smoothstep(0.,1.83,beyond);
    vec2 radius = vec2(.48*stance.y,tracked ? .08 : .115);
    vec2 edge = max(vec2(abs(across),along)-radius,vec2(0.));
    float halo = exp(-dot(edge*vec2(3.4,2.56),edge*vec2(3.4,2.56)));
    float touch = exp(-dot(edge*vec2(11.,7.2),edge*vec2(11.,7.2)));
    float visibility = (1.-body)*(1.-.57*halo)*(1.-.82*touch);
    ALBEDO = vec3(.0016,.0018,.0021);
    ALPHA = (1.-visibility)*receiver*fade;
}
