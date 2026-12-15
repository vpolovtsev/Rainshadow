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
} u;
float linear_z(float d) { return u.lens.z/(d*(1.-u.lens.w)+u.lens.w); }
vec3 unit_normal(vec3 rgb) { return normalize(rgb*2.-1.); }
"""

const TRACE = HEADER + """
layout(rgba16f,set=0,binding=2) uniform readonly image2D scene;
layout(rgba16f,set=0,binding=3) uniform writeonly image2D light;
layout(set=0,binding=4) uniform accelerationStructureEXT valley;
layout(buffer_reference,std430,buffer_reference_align=4) readonly buffer Vertices { float v[]; };
layout(buffer_reference,std430,buffer_reference_align=4) readonly buffer Indices { uint i[]; };
struct Surface { Vertices positions; Indices triangles; vec4 reflectance; };
layout(std430,set=0,binding=5) readonly buffer Materials { Surface surface[]; };
layout(set=0,binding=6) uniform sampler2D directions;
vec3 hemisphere(ivec2 p) {
    vec3 h=texelFetch(directions,p&ivec2(127),0).rgb;
    return normalize(vec3(h.xy*2.-1.,h.z));
}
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

const RESOLVE = HEADER + """
layout(rgba16f,set=0,binding=2) uniform image2D scene;
layout(rgba16f,set=0,binding=3) uniform readonly image2D light;
void main() {
    ivec2 p=ivec2(gl_GlobalInvocationID.xy), size=imageSize(scene);
    if(any(greaterThanEqual(p,size))) return;
    float d=texelFetch(depth_map,p,0).r, z=linear_z(d);
    if(z>=145.) return;
    vec4 material=texelFetch(normal_map,p,0);
    vec3 n=unit_normal(material.rgb);
    float rough=min(material.a,1.-material.a)*(255./127.);
    // Cross-bilateral integration of incident light only. Never blur surface
    // colour, specular highlights, silhouettes or any previous frame.
    vec4 sum=imageLoad(light,p);
    float weight=1.;
    for(int y=-2;y<=2;y++) for(int x=-2;x<=2;x++) {
        int r2=x*x+y*y;
        if(r2==0 || r2>5) continue;
        ivec2 k=clamp(p+ivec2(x,y),ivec2(0),size-1);
        float dz=abs(d-texelFetch(depth_map,k,0).r)/d;
        float alignment=dot(n,unit_normal(texelFetch(normal_map,k,0).rgb));
        float w=max(0.,1.-dz*95.)*clamp(2.8*alignment-1.77,0.,1.)*(1.-.082*float(r2));
        sum+=w*imageLoad(light,k);
        weight+=w;
    }
    vec4 change=sum/weight;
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
    color.rgb*=vec3(1.)-sun_loss+diffuse*clamp(indirect*.77,vec3(-.36),vec3(.54));
    imageStore(scene,p,color);
}
"""
