extends RefCounted
# [FICTIONAL] One light field for all charges fired by one unit at
# once. Do the expensive part once per sample of air, then let the
# visible rays and the contact pass read the same result.
const BLOCK = """#version 450
layout(local_size_x=8,local_size_y=4,local_size_z=4) in;
layout(push_constant,std430) uniform Setup {
    vec4 cells;
    vec4 sun;
} frame;
layout(set=0,binding=0,std430) readonly buffer Patches {vec4 row[];} patch_data;
layout(set=0,binding=1) uniform sampler3D source;
const int STRIDE=20;

// Four high-detail grids. Eight smaller groups share one more slab.
// Tile edges coincide with workgroup boundaries in all three axes.
bool address(out ivec3 pixel,out int slot,out vec3 at,out vec4 tile){
    pixel=ivec3(gl_GlobalInvocationID);
    ivec3 resolution=ivec3(frame.cells.xyz);
    int full=int(frame.sun.w);
    slot=pixel.z/resolution.z;
    ivec3 local=pixel-ivec3(0,0,resolution.z*slot);
    if(slot<full){
        tile=vec4(.0,.0,float(slot),1.);
    }else{
        resolution/=2;
        ivec3 corner=local/resolution;
        slot=full+corner.x+2*corner.y+4*corner.z;
        local-=corner*resolution;
        tile=vec4(vec3(corner)*.5+vec3(.0,.0,float(full)),.5);
    }
    if(slot>=int(frame.cells.w))return false;
    at=(vec3(local)+.5)/vec3(resolution);
    return true;
}
"""

const FORM = """
layout(set=0,binding=2,r16f) uniform restrict writeonly image3D output_density;

vec4 noise_at(vec3 p){return textureLod(source,p,0.)*2.-1.;}

float mass(vec3 point,int i){
    vec4 offset=patch_data.row[i];
    if(offset.w<=.001)return .0;
    vec4 clock=patch_data.row[i+1];
    vec4 slope=patch_data.row[i+2];
    vec3 p=(point-offset.xyz)/offset.w;
    p.y-=dot(slope.xy,p.xz);
    if(p.y<-.377 || p.y>1.97 || dot(p.xz,p.xz)>3.95)return .0;
    float age=clock.x;
    float residual=clock.w;
    vec2 outlet=slope.zw;
    float feed=patch_data.row[i+3].x;
    vec3 wind=vec3(1.,0.,.32);
    float shear=.083*(1.-exp(-age*.37))+.022*sin(age*.961+clock.y);
    float height=smoothstep(-.06,1.34,p.y);
    vec3 drift=vec3(.0,age*.058,.0)+wind*(age*.044+shear*height);
    vec3 parcel=p*.329+clock.y*vec3(.542,.819,.226)-drift;
    vec4 roll=noise_at(parcel*.546+age*vec3(.0081,.0,-.021));
    vec3 spin=parcel+.113*roll.xyz;
    vec4 w=noise_at(spin);
    vec4 scallop=noise_at(spin*2.57+.109*w.xyz+age*vec3(.0,-.083,.042));
    vec4 loose=noise_at(spin*5.06+scallop.xyz*.172-age*vec3(.073,.074,.028));
    // Preserve broad heads. Pull a lip over the face of each roll,
    // then peel wisps out of the layer along the ground.
    vec3 q=p+roll.xyz*.197+w.yzx*.132+scallop.zxy*.063;
    q.xz-=wind.xz*.296*max(q.y,.0);
    vec2 d=q.xz-outlet*.483;
    float curl=.072*sin(q.y*8.3-age*.61+clock.y+roll.z);
    float roll_a=.854-length(vec3(q.x*.913,(q.y-.277)*1.124,q.z));
    float roll_b=.69-length(vec3((d.x+curl)*1.09,(q.y-.722)*.923,d.y*1.24));
    float fountain=(.218+.127*max(q.y,.0))*feed-length(d+.053*w.zx);
    float cap=1.26-q.y+.236*roll.w;
    float broad=max(roll_a,roll_b*.882);
    // Narrow early core above the valve, tilted into a higher head.
    float neck=1.-smoothstep(.17,1.46,age);
    float rise=smoothstep(.06,1.177,q.y);
    float valve=(.244+.306*rise)-length(d-wind.xz*rise*.097);
    broad=mix(broad,min(valve,cap)*1.43,neck);
    broad=max(broad,min(fountain*1.48,cap));
    float base=1.-smoothstep(-.02,.84,q.y);
    float skirt=(1.128-length(q.xz))*.736-(1.-base)*.769-.387*neck;
    skirt-=.183*(1.-rise)*(.561+.761*roll.x);
    float edge=max(broad,skirt);
    float erosion=residual*(.692-.418*w.z-.478*roll.x);
    edge+=.286*w.w+.235*roll.w+(.149+.104*residual)*scallop.w+.083*loose.w-erosion;
    float floor_edge=smoothstep(-.362,.015,p.y);
    float airy=1.-smoothstep(1.49,1.947,p.y);
    float rim=1.-smoothstep(1.52,1.94,length(p.xz));
    float frost=smoothstep(-.258,.161,edge);
    float density=frost*(.452+1.86*max(.0,edge))*(.873+.228*loose.y);
    density*=1.+neck*.611;
    return density*floor_edge*airy*rim*clock.z*(1.598+1.247*feed);
}

// Reverse the displacement to recover a parcel's old mass. The
// outward roll takes time to cross the bank. This is a local visual
// response to an observed event, never a new field visibility test.
float wave(inout vec3 site,int i){
    vec4 head=patch_data.row[i];
    if(head.w<.01)return 1.;
    vec4 pulse=patch_data.row[i+1];
    vec3 v=site-head.xyz;
    float r=length(v);
    float age=pulse.x-r*.013;
    if(age<=.0 || r>=head.w)return 1.;
    float band=(1.-exp(-age*8.38))*(1.-smoothstep(.29,2.31,age));
    float part=r/head.w;
    float edge=smoothstep(.056,.653,part)*(1.-smoothstep(.677,.994,part));
    vec3 axis=vec3(pulse.z,0.,pulse.w);
    vec3 normal=v/max(r,.011);
    vec3 flow=normal+axis*.311+vec3(.0,.254,.0);
    float arc=sin(age*4.12+part*5.58);
    flow.xz+=vec2(-normal.z,normal.x)*(.218*arc);
    float strength=band*pulse.y*(.76+.27*dot(axis,normal));
    site-=flow*min(.626*r,strength*(1.-smoothstep(.04,.912,part)));
    return max(.306,1.+strength*(.177*edge-.273*(1.-smoothstep(.0,.583,part))));
}

void main(){
    ivec3 pixel;
    int slot;
    vec3 at;
    vec4 tile;
    if(!address(pixel,slot,at,tile))return;
    int id=slot*STRIDE;
    vec3 point=(at-.5)*patch_data.row[id+1].xyz;
    float compression=wave(point,id+15);
    compression*=wave(point,id+17);
    float sum=mass(point,id+2)+mass(point,id+6)+mass(point,id+10);
    imageStore(output_density,pixel,vec4(min(sum*compression,12.),.0,.0,1.));
}
"""

const LIGHT = """
layout(set=0,binding=2,rgba16f) uniform restrict writeonly image3D output_light;

// Trilinear interpolation across layers is only meaningful inside a
// single bank. Use half a cell of padding on both sides of each slab.
float fetch(vec3 p,vec4 tile){
    vec3 edge=(.5/tile.w)/frame.cells.xyz;
    if(any(lessThan(p,edge)) || any(greaterThan(p,1.-edge)))return .0;
    p=tile.xyz+p*tile.w;
    p.z/=1.+frame.sun.w;
    return textureLod(source,p,.0).r;
}

float towards(vec3 p,vec4 tile,vec3 heading,vec3 dims,float stride){
    vec3 d=heading/dims;
    float sum=.0;
    float r=.28*stride;
    for(int j=0;j<11;j++){
        float dx=stride*(.57+.347*float(j));
        vec3 test_point=p+d*(r+.5*dx);
        if(any(lessThan(test_point,vec3(.0))) || any(greaterThan(test_point,vec3(1.))))break;
        sum+=fetch(test_point,tile)*dx;
        if(sum>=9.)break;
        r+=dx;
    }
    return sum;
}

void main(){
    ivec3 pixel;
    int slot;
    vec3 at;
    vec4 tile;
    if(!address(pixel,slot,at,tile))return;
    float amount=texelFetch(source,pixel,0).r;
    if(amount<=.0){
        imageStore(output_light,pixel,vec4(.0,1.,1.,.0));
        return;
    }
    int id=slot*STRIDE;
    vec3 extent=patch_data.row[id+1].xyz;
    float step_m=length(extent/frame.cells.xyz)*1.31/tile.w;
    float depth=towards(at,tile,frame.sun.xyz,extent,step_m)+.28*amount*step_m;
    float skylight=towards(at,tile,vec3(0.,1.,0.),extent,step_m*1.33);
    float direct=exp(-.719*depth);
    float indirect=exp(-.327*skylight);
    vec4 flare=patch_data.row[id+14];
    float glow=0.;
    if(flare.w>.0){
        vec3 delta=flare.xyz-(at-.5)*extent;
        float range=length(delta);
        float falloff=flare.w/(1.+range*range*.239);
        float d=.0;
        for(int k=0;k<5;k++){
            d+=fetch(at+delta/extent*((float(k)+.5)*.2),tile);
        }
        glow=falloff*(.112*exp(-.0061*range*d)+.888*exp(-.027*range*d));
    }
    imageStore(output_light,pixel,vec4(amount,direct,indirect,glow));
}
"""
