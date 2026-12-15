"""[FICTIONAL] Compact shadow shapes for independently moving panels.
Read the same uncompressed panel files as the Godot packer. One transform
per cell can be sampled at the field clock without rebuilding meshes.
"""
from pathlib import Path
from struct import pack, unpack
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
STAGE = ROOT/'.work/cards/loose'
OUT = ROOT/'assets/structures/loose/shades.bin'


def panels(path):
    d = path.read_bytes()
    n, t, count = unpack('<III', d[:12])
    def read(offset, dim):
        return np.frombuffer(d, '<f4', count=n*dim, offset=12+n*offset).reshape(-1,dim).astype('d')
    points = read(0,3)
    tags = read(32,2)
    paint = read(40,4)
    keys = read(56,4)
    tris = np.frombuffer(d, '<i4', count=t, offset=12+n*72).reshape(-1,3)
    tri = tris[:,0]
    normal = np.cross(points[tris[:,1]]-points[tri], points[tris[:,2]]-points[tri])
    area = .5*np.linalg.norm(normal,axis=1)
    table, groups = np.unique(keys[tri],axis=0,return_inverse=True)
    groups = groups.ravel()
    assert len(table)<=count and np.all(groups>=0)
    order = np.argsort(groups)
    ends = np.cumsum(np.bincount(groups))
    out = []
    for pivot,faces in zip(table, np.split(order,ends[:-1])):
        # The pennant, lit window interiors and the temporary guardrail are
        # thin and two-sided. Avoid turning either face into an opaque slab.
        faces=faces[~np.isin(tags[tri[faces],1],[1,6,7,10,12,15,16])]
        size=area[faces].sum()
        if size<.13: continue
        dominant=faces[area[faces].argmax()]
        axes = np.eye(3)
        cloud = points[tris[faces].ravel()]-pivot[:3]
        up = normal[dominant]/(2.*area[dominant])
        right = np.cross(up, axes[np.abs(up).argmin()])
        right /= np.linalg.norm(right)
        face = np.array([right, up, np.cross(right,up)])
        # Minimise spurious occlusion of a thin sloping roof section.
        if np.prod(np.ptp(cloud@face.T,axis=0)+.03) < np.prod(np.ptp(cloud,axis=0)+.03):
            axes=face
        local=cloud@axes.T
        lo,hi=local.min(axis=0),local.max(axis=0)
        center=((hi+lo)*.5)@axes
        front=tags[tri[dominant],0]>=16.
        stage=paint[tri[dominant],3]
        assert np.all((tags[tri[faces],0]>=16.)==front)
        span=np.maximum(.034, (hi-lo)*[.89,.87,.89])
        scale=(axes*span[:,None]).ravel()
        row=np.r_[pivot, center, stage, scale, float(front), size, 0.]
        assert len(row)==20 and np.isfinite(row).all() and np.linalg.det(scale.reshape(3,3))>0.
        out.append(row)
    return np.array(sorted(out, key=lambda item: -item[18]),dtype='<f4')


def build():
    files=sorted(STAGE.glob('*.panel'))
    assert files
    payload=bytearray(pack('<II',1,len(files)))
    for p in files:
        name=p.stem.encode('ascii')
        a=panels(p)
        assert len(a)>5
        payload.extend(pack('<I',len(name))+name+pack('<I',len(a))+a.tobytes())
        print(p.stem,len(a),'moving shapes')
    OUT.write_bytes(payload)
    print('Wrote',len(files),'sets,',len(payload),'bytes')


if __name__=='__main__':
    build()
