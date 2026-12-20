"""[FICTIONAL] Fit free-standing CC BY models to the local exhibition rig.

Keep the artist's material layout and UV seams. Remove opaque glass and
display pieces in the bind pose so the animated driver can sit inside it.
"""
import struct
import subprocess

import numpy as np

from foundry import merged, unit
from source import ROOT, Panel


SIMPLIFY = """
const {MeshoptSimplifier:m} = await import(process.argv[1]);
const fs = await import('node:fs');
await m.ready;
const input=fs.readFileSync(0);
const count=input.readUInt32LE(0);
const cap=input.readUInt32LE(4);
const offset=input.byteOffset+8;
const xyz=new Float32Array(input.buffer,offset,3*count);
const attr=new Float32Array(input.buffer,offset+12*count,5*count);
const indices=new Uint32Array(input.buffer,offset+32*count,(input.length-8-32*count)/4);
const [ids]=m.simplifyWithAttributes(indices,xyz,3,attr,5,[.032,.032,.032,.39,.39],
                                      null,3*cap,.0045,['PreserveFolds']);
process.stdout.write(new Uint8Array(ids.buffer,ids.byteOffset,ids.byteLength));
"""


def simplify(p, limit):
    if len(p.faces) <= limit:
        return p
    tool = ROOT / 'reference/flight/meshoptimizer/meshopt_simplifier.mjs'
    header = struct.pack('<II',len(p.position),int(limit))
    payload = (header + p.position.astype('<f4').tobytes()
               + np.c_[p.normal,p.uv].astype('<f4').tobytes()
               + p.faces.astype('<u4').tobytes())
    job = subprocess.run(['node','--input-type=module','-e',SIMPLIFY,tool.as_uri()],
                         input=payload,stdout=subprocess.PIPE,check=True)
    faces = np.frombuffer(job.stdout,'<u4').reshape(-1,3)
    assert 0 < len(faces) <= len(p.faces)
    return Panel(p.position,p.normal,p.uv,faces,p.material).crop(slice(None))


def crop(p, bounds):
    """Cut an open rectangular window, preserving the whole corner record."""
    lo, hi = np.asarray(bounds)
    triangles = p.position[p.faces]
    keep = ((triangles.min(1) >= hi) | (triangles.max(1) <= lo)).any(1)
    erase = ((triangles.min(1) >= lo) & (triangles.max(1) <= hi)).all(1)
    boundary = p.faces[~(keep|erase)]
    source = np.c_[p.position,p.normal,p.uv]
    verts,indices = [],[]

    def emit(poly):
        if len(poly)<3:
            return
        start = len(verts)
        verts.extend(poly)
        indices.extend((start,start+i,start+i+1) for i in range(1,len(poly)-1))

    for face in boundary:
        poly = list(source[face])
        for axis in range(3):
            for limit,sign in [(lo[axis],1),(hi[axis],-1)]:
                remaining,outside = [],[]
                for i,b in enumerate(poly):
                    a = poly[i-1]
                    va = sign*(a[axis]-limit)
                    vb = sign*(b[axis]-limit)
                    if va*vb < 0.:
                        edge = a+(b-a)*(va/(va-vb))
                        remaining.append(edge)
                        outside.append(edge)
                    if vb <= 0.:
                        outside.append(b)
                    if vb >= 0.:
                        remaining.append(b)
                emit(outside)
                poly = remaining
    if not indices:
        return p.crop(keep)
    corners = np.asarray(verts)
    ix = np.asarray(indices)
    a,b,c = corners[ix.T,:3]
    ix = ix[np.linalg.norm(np.cross(b-a,c-a),axis=-1)>1.e-9]
    edges = Panel(corners[:,:3],unit(corners[:,3:6]),corners[:,6:],ix,p.material)
    q = merged([p.crop(keep),edges])
    q.material = p.material
    return q


def sheet(out, obj, parts, name, scale=(1.,1.,1.), rough=True):
    """Retain donor paint, normal and roughness. Art credits in reference/carriers."""
    k = parts[0].material
    assert all(p.material==k for p in parts)
    mat = obj.materials[k]
    pbr = mat['pbrMetallicRoughness']
    factor = np.asarray(pbr.get('baseColorFactor',(1.,1.,1.,1.))[:3])*scale
    c = np.tile(factor,(sum(len(p.position) for p in parts),1)).astype('f')
    normal = obj.texture(mat['normalTexture']) if 'normalTexture' in mat else None
    maps = pbr.get('metallicRoughnessTexture')
    orm = obj.texture(maps) if maps and rough else None
    out.surface(parts,name,c,obj.texture(pbr['baseColorTexture']),normal,orm,ao=False)
