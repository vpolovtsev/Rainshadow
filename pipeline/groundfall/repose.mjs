// [FICTIONAL] Author two skinned distance levels from the imported game's
// actual uniforms and packs. A seam may be removed but never weld a face to
// a helmet, nor a free strap to the sleeve next to it.
import {readFileSync,writeFileSync} from 'node:fs';
import {MeshoptSimplifier as mesh} from '../../reference/flight/meshoptimizer/meshopt_simplifier.mjs';
await mesh.ready;
const path=process.argv[2], input=readFileSync(path);
const count=input.readUInt32LE(0), pieces=input.readUInt32LE(4);
let pos=input.byteOffset+8;
function section(k) {
    const row=new Float32Array(input.buffer,pos,count*k);
    pos+=4*row.length;
    return row;
}
const xyz=section(3),normal=section(3),uv=section(2),uv2=section(2),detail=section(4);
const original=new Uint32Array(input.buffer,pos,(input.length+input.byteOffset-pos)/4);
const attrs=new Float32Array(count*8);
for (let i=0;i<count;++i) {
    attrs.set(normal.subarray(i*3,i*3+3),i*8);
    attrs.set(uv.subarray(i*2,i*2+2),i*8+3);
    attrs.set(uv2.subarray(i*2,i*2+2),i*8+5);
    attrs[i*8+7]=Math.min(30,Math.max(0,Math.round(detail[i*4+3])));
}
const weights=[.009,.009,.009,.063,.063,.017,.017,.003];
for (const [lod,goal] of (pieces?[[1,1540],[2,302]]:[[1,9050],[2,2240]])) {
    const [ids]=mesh.simplifyWithAttributes(original,xyz,3,attrs,8,weights,null,3*goal,
        lod===1?.016:.033,['Permissive','Prune']);
    if (ids.length<90 || ids.length>=original.length) throw Error("distance mesh outside budget");
    writeFileSync(path+lod,new Uint8Array(ids.buffer,ids.byteOffset,ids.byteLength));
}
