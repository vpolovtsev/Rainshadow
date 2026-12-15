extends RefCounted
# [FICTIONAL] Game environment and presentation model. Values are artistic approximations.

# Forward+ has already integrated the sky, cascaded shadows and the specular
# lobe. Trace the *change* in diffuse irradiance from replacing a piece of sky
# with a nearby surface. No colour history, jitter, or lower-resolution view.
const HEADER = """#version 460
#extension GL_EXT_ray_query : require
#extension GL_EXT_buffer_reference2 : require
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0) uniform sampler2D depth_map;
layout(set=0,binding=1) uniform sampler2D normal_map;
layout(push_constant,std430) uniform Camera {
    vec4 right;
    vec4 up;
    vec4 back;
    vec4 lens;  // tan half angles, near, near/far
    vec4 sun;   // world direction, angular radius (negative when disabled)
    vec4 beam;  // direct irradiance / pi, view fade
    vec4 sky;   // diffuse ambient estimate, samples per pixel
    vec4 finish; // landscape, rain, night, filter stride or coverage flag
} u;
float linear_z(float d) { return u.lens.z/(d*(1.-u.lens.w)+u.lens.w); }
vec3 unit_normal(vec3 rgb) { return normalize(rgb*2.-1.); }
"""

const WORLD = """
layout(set=0,binding=4) uniform accelerationStructureEXT valley;
layout(buffer_reference,std430,buffer_reference_align=4) readonly buffer Vertices { float v[]; };
layout(buffer_reference,std430,buffer_reference_align=4) readonly buffer Indices { uint i[]; };
struct Surface { Vertices positions; Indices triangles; vec4 reflectance; };
layout(std430,set=0,binding=5) readonly buffer Materials { Surface surface[]; };
const uint SOLID=1u, GROUND=2u, SOFT=4u;
const uint OPAQUE=gl_RayFlagsOpaqueEXT;

// Orthonormal frame, including the downward pole.
mat3 frame(vec3 n) {
    float s=n.z>=0.?1.:-1.;
    float a=-1./(s+n.z), b=n.x*n.y*a;
    return mat3(vec3(1.+s*n.x*n.x*a,s*b,-s*n.x),vec3(b,s+n.y*n.y*a,-n.y),n);
}
vec3 vertex(Vertices b, uint i) { return vec3(b.v[i*3],b.v[i*3+1],b.v[i*3+2]); }
vec3 hit_normal(Surface s, uint index, mat3 local, vec3 ray) {
    vec3 a=vertex(s.positions,s.triangles.i[index*3]);
    vec3 b=vertex(s.positions,s.triangles.i[index*3+1]);
    vec3 c=vertex(s.positions,s.triangles.i[index*3+2]);
    vec3 n=normalize(cross(b-a,c-a)*local);
    return dot(n,ray)>0.?-n:n;
}
float shade(vec3 p,vec3 ray,float bias) {
    rayQueryEXT q;
    // The raster cascades already cover hills, trees and the distant field.
    // The near query resolves thin geometry and contact between moving bodies.
    rayQueryInitializeEXT(q,valley,OPAQUE,SOLID|SOFT,p,bias,ray,40.);
    while(rayQueryProceedEXT(q)) {}
    if(rayQueryGetIntersectionTypeEXT(q,true)==gl_RayQueryCommittedIntersectionNoneEXT) return 0.;
    float d=rayQueryGetIntersectionTEXT(q,true);
    bool soft=surface[rayQueryGetIntersectionInstanceCustomIndexEXT(q,true)].reflectance.a>3.;
    if (!soft) return 1.-smoothstep(28.,40.,d);
    // A feathered limb proxy near its own skin cannot let sunlight
    // through a solid surface behind it.
    float limb=.62*smoothstep(.015,.22,d)*(1.-smoothstep(28.,40.,d));
    rayQueryInitializeEXT(q,valley,OPAQUE,SOLID,p,d,ray,40.);
    while(rayQueryProceedEXT(q)) {}
    if(rayQueryGetIntersectionTypeEXT(q,true)!=gl_RayQueryCommittedIntersectionNoneEXT)
        limb=max(limb,1.-smoothstep(28.,40.,rayQueryGetIntersectionTEXT(q,true)));
    return limb;
}
"""

const TRACE = HEADER + WORLD + """
layout(rgba16f,set=0,binding=2) uniform readonly image2D scene;
layout(rgba16f,set=0,binding=3) uniform writeonly image2D light;
layout(set=0,binding=6) uniform sampler2D directions;
vec3 hemisphere(ivec2 p) {
    vec3 h=texelFetch(directions,p&ivec2(127),0).rgb;
    return normalize(vec3(h.xy*2.-1.,h.z));
}
vec3 bounce(vec3 origin,vec3 ray,vec3 eye,mat3 axes,float bias) {
    rayQueryEXT q;
    rayQueryInitializeEXT(q,valley,OPAQUE,SOLID|GROUND|SOFT,origin,bias,ray,12.);
    while(rayQueryProceedEXT(q)) {}
    if(rayQueryGetIntersectionTypeEXT(q,true)==gl_RayQueryCommittedIntersectionNoneEXT) return vec3(0.);
    float t=rayQueryGetIntersectionTEXT(q,true);
    vec3 position=origin+t*ray;
    Surface mat=surface[rayQueryGetIntersectionInstanceCustomIndexEXT(q,true)];
    vec3 n=hit_normal(mat,rayQueryGetIntersectionPrimitiveIndexEXT(q,true),
        mat3(rayQueryGetIntersectionWorldToObjectEXT(q,true)),ray);
    // Visible hits carry the actual linear-HDR outgoing light, including
    // glowing rooms, coloured paint and clouded sky. Require matching depth;
    // an occluding camera foreground must never supply a secondary sample.
    vec3 v=transpose(axes)*(position-eye);
    vec2 uv=.5-.5*v.xy/(min(-.001,v.z)*u.lens.xy);
    ivec2 size=imageSize(scene);
    ivec2 k=ivec2(uv*size);
    vec3 radiance;
    if (v.z<0. && all(greaterThanEqual(k,ivec2(0))) && all(lessThan(k,size)) &&
            abs(linear_z(texelFetch(depth_map,k,0).r)+v.z)<.026-.0015*v.z && dot(n,eye-position)>0.) {
        radiance=min(imageLoad(scene,k).rgb,1.15*u.beam.rgb+u.sky.rgb);
    } else {
        // Even if the reflector left the screen, evaluate its Lambertian
        // response under the same sun, with a visibility ray at the hit.
        float facing=max(0.,dot(n,u.sun.xyz));
        if(facing>.01) facing*=1.-shade(position+n*.012,u.sun.xyz,.009);
        radiance=mat.reflectance.rgb*(u.sky.rgb*(.64+.36*n.y)+facing*u.beam.rgb);
    }
    // The sky map already contains a dark lower hemisphere. Downward rays
    // exchange it for real ground colour instead of incorrectly removing sky.
    vec3 replaced=u.sky.rgb*mix(.14,1.,smoothstep(-.55,.42,ray.y));
    float proximity=(1.-smoothstep(5.,12.,t))*(mat.reflectance.a>3.?.55:1.);
    return (radiance-replaced)*proximity;
}
void main() {
    ivec2 p=ivec2(gl_GlobalInvocationID.xy), size=imageSize(scene);
    if(any(greaterThanEqual(p,size))) return;
    float z=linear_z(texelFetch(depth_map,p,0).r);
    if(z>=145.) { imageStore(light,p,vec4(0.)); return; }
    vec2 xy=((vec2(p)+.5)/vec2(size)*2.-1.)*u.lens.xy;
    vec3 eye=vec3(u.right.w,u.up.w,u.back.w);
    mat3 axes=mat3(u.right.xyz,u.up.xyz,u.back.xyz);
    vec3 sight=axes*vec3(xy,-1.);
    vec3 n=axes*unit_normal(texelFetch(normal_map,p,0).rgb);
    float bias=.0055+z*.00032;
    vec3 origin=eye+z*sight+bias*(n-.6*sight);
    // Pre-integrated, stationary cosine directions. XY is uniform on the
    // disc; decorrelate the sun position from the first diffuse sample.
    float shadow=0.;
    if(u.sun.w>0. && dot(n,u.sun.xyz)>.01) {
        vec2 disk=hemisphere(p.yx+ivec2(19,51)).xy*u.sun.w;
        vec3 dir=frame(u.sun.xyz)*vec3(disk,1.);
        shadow=shade(origin,dir,bias);
    }
    vec3 incoming=vec3(0.);
    mat3 basis=frame(n);
    int samples=int(u.sky.w);
    for(int i=0;i<samples;i++) {
        vec3 ray=basis*hemisphere(p+i*ivec2(47,71));
        incoming+=bounce(origin,ray,eye,axes,bias);
    }
    float coverage=u.beam.w*(1.-smoothstep(92.,145.,z));
    imageStore(light,p,coverage*vec4(incoming/max(1.,u.sky.w),shadow));
}
"""

# [FICTIONAL] A multi-scale, geometry-guided spatial estimate for the
# diffuse term. Input and output are linear lighting changes, never colour.
const NEIGHBOURS = """
layout(rgba16f,set=0,binding=3) uniform readonly image2D light;
vec4 field_filter(ivec2 p, ivec2 size, float z, vec3 n, int stride) {
    vec4 centre=imageLoad(light,p);
    vec2 angle=2.*u.lens.xy/vec2(size);
    vec2 xy=(vec2(p)+.5)*angle-u.lens.xy;
    // The depth derivative of a tilted surface is not a silhouette. Compare
    // the displacement relative to the receiver plane in camera space.
    float dot_view=dot(n,vec3(xy,-1.));
    float scale=1./(.00058+abs(angle.y)*(.91+.32*float(stride)));
    vec4 total=centre;
    float normalization=1.;
    for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){
        if(x==0 && y==0) continue;
        ivec2 k=clamp(p+ivec2(x,y)*stride,ivec2(0),size-1);
        float depth=linear_z(texelFetch(depth_map,k,0).r)/z;
        vec3 other=unit_normal(texelFetch(normal_map,k,0).rgb);
        float dz=abs((depth-1.)*dot_view+depth*dot(n.xy,angle*vec2(k-p)));
        float edge=max(0.,1.-dz*scale)*max(0.,1.-abs(depth-1.)*11.);
        float w=edge*clamp((dot(n,other)-.66)*3.34,0.,1.);
        w*=x*y==0 ? .927 : .853;
        total+=imageLoad(light,k)*w;
        normalization+=w;
    }
    vec4 change=total/normalization;
    // A diffuse patch can span a room. Contact shadows keep the tighter
    // footprint of the first pass to retain sill and chair silhouettes.
    if(stride>1) change.a=centre.a;
    return change;
}
"""

const FILTER = HEADER + NEIGHBOURS + """
layout(rgba16f,set=0,binding=9) uniform writeonly image2D filtered;
void main(){
    ivec2 p=ivec2(gl_GlobalInvocationID.xy), size=imageSize(light);
    if(any(greaterThanEqual(p,size))) return;
    float z=linear_z(texelFetch(depth_map,p,0).r);
    if(z>=145.) { imageStore(filtered,p,vec4(0.)); return; }
    vec3 n=unit_normal(texelFetch(normal_map,p,0).rgb);
    imageStore(filtered,p,field_filter(p,size,z,n,int(u.finish.w)));
}
"""

# [FICTIONAL] Suppress light belonging to a hidden surface when an
# intervening translucent layer has replaced the colour in this pixel.
const COVERAGE = """
layout(rgba16f,set=0,binding=10) uniform readonly image2D mask;
float transmission(ivec2 p) {
    return u.finish.w>0. ? imageLoad(mask,p).r : 1.;
}
"""

const RESOLVE = HEADER + NEIGHBOURS + COVERAGE + """
layout(rgba16f,set=0,binding=2) uniform image2D scene;
void main() {
    ivec2 p=ivec2(gl_GlobalInvocationID.xy), size=imageSize(scene);
    if(any(greaterThanEqual(p,size))) return;
    float d=texelFetch(depth_map,p,0).r, z=linear_z(d);
    if(z>=145.) return;
    float exposed=transmission(p);
    if(exposed<=.001) return;
    vec4 material=texelFetch(normal_map,p,0);
    vec3 n=unit_normal(material.rgb);
    float rough=min(material.a,1.-material.a)*(255./127.);
    vec4 change=field_filter(p,size,z,n,u.sky.w>0. ? 8 : 1);
    vec3 normal=mat3(u.right.xyz,u.up.xyz,u.back.xyz)*n;
    float cos_sun=clamp(dot(normal,u.sun.xyz),0.,1.);
    vec3 direct=cos_sun*u.beam.rgb;
    // Estimate diffuse reflectance from the forward pass. Keep the raster
    // umbra and contact detail complementary rather than fully shadowing twice.
    float diffuse=mix(.18,1.,smoothstep(.05,.53,rough));
    vec3 sky=max(vec3(.044),u.sky.rgb*(.76+.24*normal.y));
    vec3 key=direct/(sky+direct);
    vec3 sun_loss=change.a*key*mix(.31,.53,diffuse);
    vec3 indirect=change.rgb/(sky+direct*(1.-.82*change.a));
    vec4 color=imageLoad(scene,p);
    color.rgb*=vec3(1.)+exposed*(diffuse*clamp(indirect*.77,vec3(-.36),vec3(.54))-sun_loss);
    imageStore(scene,p,color);
}
"""


# Complete the screen-space pass where the hit is outside the camera or
# hidden behind its foreground. Read only this pixel's resolved HDR colour.
# No additional 4K surface or temporal history is required.
const GLOSS = HEADER + WORLD + COVERAGE + """
layout(set=0,binding=7) uniform sampler2DArray coats;
layout(set=0,binding=8) uniform sampler2DArray siding;
#define district_id int(u.finish.x)
// MATERIAL_PALETTE

vec2 read_pair(Vertices b,uint i) { return vec2(b.v[i],b.v[i+1]); }
// [FICTIONAL] Use the same UVs, authored paint and regional finish as the
// opaque pass. A rough secondary surface sees a progressively wider texel.
vec3 building(Surface s,uint tri,vec2 bary,vec2 centre,float dist,float rough) {
    uint count=uint(-s.reflectance.w);
    uint a=s.triangles.i[tri*3], b=s.triangles.i[tri*3+1], c=s.triangles.i[tri*3+2];
    Vertices src=s.positions;
    vec2 header=read_pair(src,count*9+a*2);
    float layer=mod(header.x,16.);
    int face=int(header.y+.5);
    // A second glass bounce would need another camera path. A dark
    // blue-grey pane preserves the frame and the warm/cold room rhythm.
    if(layer>=11.5) {
        if(layer<12.5 && (face==6 || face==16))
            return mix(vec3(.073,.093,.11),vec3(.89,.43,.164),u.finish.z);
        return vec3(.054,.071,.081);
    }
    uint uv_start=count*7;
    vec2 uv=read_pair(src,uv_start+a*2)*(1.-bary.x-bary.y)+read_pair(src,uv_start+b*2)*bary.x+read_pair(src,uv_start+c*2)*bary.y;
    uint paint_start=count*3+4*a;
    vec3 paint=vec3(read_pair(src,paint_start),src.v[paint_start+2]);
    paint*=paint;
    // Body mesh only. Rays through a window see seats or the far side.
    if(face>=120) {
        if(face==120) paint*=kerb_colour(centre,district_id);
        return paint*(.93-.11*u.finish.y);
    }
    vec2 phase=fract(centre*vec2(.3177,.7381));
    float age=fract(phase.x+phase.y*1.893);
    int slot=district_slot(face,layer,age);
    float lod=clamp(log2(1.+dist*(1.8+43.*rough*rough)),2.,9.);
    vec3 base;
    if(face>=27 && face<=31) {
        vec3 surface=textureLod(coats,vec3(uv,layer),lod).rgb;
        float footprint=exp2(lod)/float(textureSize(coats,0).x);
        return bay_finish(face,layer,uv,vec2(footprint),paint,surface)*.803;
    }
    if(slot>=0) {
        float reach=slot==1 ? 1.54 : (slot==6 ? 1.19 : .95);
        vec3 skin=textureLod(siding,vec3((uv+vec2(phase.x,0.))*reach,float(slot)),lod).rgb;
        base=skin*mix(vec3(1.),paint,.43);
        base*=face<64 ? district_tint(slot,age) : vec3(.75,.84,.91);
    } else {
        if(face>=32 || layer==2. || layer==9.) {
            uv.x+=phase.x;
            if(layer==0. || layer==2.) uv.x+=floor(uv.y)*.433;
        }
        base=textureLod(coats,vec3(uv,layer),lod).rgb*paint;
    }
    return base*(.92-.18*u.finish.y);
}
layout(rgba16f,set=0,binding=2) uniform image2D scene;
void main() {
    ivec2 p=ivec2(gl_GlobalInvocationID.xy), size=imageSize(scene);
    if(any(greaterThanEqual(p,size))) return;
    vec4 material=texelFetch(normal_map,p,0);
    float rough=min(material.a,1.-material.a)*(255./127.);
    float z=linear_z(texelFetch(depth_map,p,0).r);
    if(rough>=.44 || z>72.) return;
    float exposed=transmission(p);
    if(exposed<=.001) return;
    vec2 xy=((vec2(p)+.5)/vec2(size)*2.-1.)*u.lens.xy;
    vec3 eye=vec3(u.right.w,u.up.w,u.back.w);
    mat3 axes=mat3(u.right.xyz,u.up.xyz,u.back.xyz);
    vec3 sight=axes*vec3(xy,-1.);
    vec3 n=axes*unit_normal(material.rgb);
    vec3 incoming=normalize(sight);
    float facing=clamp(dot(n,-incoming),0.,1.);
    if(facing<=.012) return;
    vec3 ray=reflect(incoming,n);
    float bias=.012+.0005*z;
    vec3 origin=eye+z*sight+bias*(n-.42*incoming);
    rayQueryEXT q;
    rayQueryInitializeEXT(q,valley,OPAQUE,SOLID|GROUND|SOFT,origin,1.6*bias,ray,44.);
    while(rayQueryProceedEXT(q)) {}
    if(rayQueryGetIntersectionTypeEXT(q,true)==gl_RayQueryCommittedIntersectionNoneEXT) return;
    float t=rayQueryGetIntersectionTEXT(q,true);
    vec3 hit=origin+t*ray;
    vec3 v=transpose(axes)*(hit-eye);
    float weight=1.;
    if(v.z<-.01) {
        vec2 uv=.5-.5*v.xy/(v.z*u.lens.xy);
        vec2 edge=min(uv,1.-uv);
        if(min(edge.x,edge.y)>0.) {
            float d=linear_z(texelFetch(depth_map,min(ivec2(uv*size),size-1),0).r);
            float epsilon=.065-.004*v.z;
            float seen=1.-smoothstep(epsilon,3.*epsilon,abs(d+v.z));
            weight-=seen*smoothstep(.0,.085,min(edge.x,edge.y));
        }
    }
    if(weight<.003) return;
    Surface mat=surface[rayQueryGetIntersectionInstanceCustomIndexEXT(q,true)];
    vec3 normal=hit_normal(mat,rayQueryGetIntersectionPrimitiveIndexEXT(q,true),
        mat3(rayQueryGetIntersectionWorldToObjectEXT(q,true)),ray);
    float key=max(0.,dot(normal,u.sun.xyz));
    if(key>.01) key*=1.-shade(hit+normal*.015,u.sun.xyz,.012);
    vec3 albedo=mat.reflectance.rgb;
    if(mat.reflectance.a<0.) {
        albedo=building(mat,rayQueryGetIntersectionPrimitiveIndexEXT(q,true),
            rayQueryGetIntersectionBarycentricsEXT(q,true),
            rayQueryGetIntersectionObjectToWorldEXT(q,true)[3].xz,t,rough);
    }
    vec3 reflected=albedo*(u.sky.rgb*(.64+.36*normal.y)+u.beam.rgb*key);
    // Replace the sky contribution where a local surface blocks it. Bound
    // removal on material edges so the resolved surface keeps its body colour.
    vec3 sky=u.sky.rgb*mix(.15,1.32,smoothstep(-.42,.28,ray.y));
    float fresnel=.053+.73*pow(1.-facing,5.);
    float coverage=u.beam.w*(1.-smoothstep(40.,72.,z))*(1.-smoothstep(24.,44.,t));
    float clarity=1.-smoothstep(.12,.44,rough);
    float contact=smoothstep(1.6*bias,6.*bias,t);
    float amount=coverage*clarity*contact*fresnel*weight*(mat.reflectance.a>3.?.47:1.);
    vec4 color=imageLoad(scene,p);
    color.rgb+=exposed*max(-.53*color.rgb,amount*(reflected-sky));
    imageStore(scene,p,color);
}
"""
