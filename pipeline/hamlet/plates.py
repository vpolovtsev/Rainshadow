"""[FICTIONAL] Support shelves and click ranges for a broken shell.

Use the same triangle order as the cut draw. Sample broad floors at
0.375 art units, keeping each level and its owning fragment separately.
"""
from pathlib import Path
import struct
import zlib
import numpy as np
from bonds import read, SOURCE

ROOT=Path(__file__).resolve().parents[2]
DEST=ROOT/'assets/structures/plates'
SIDE=64
PITCH=.375


def ranges(faces,kind,count):
    # Contiguous runs within a fragment. The original index order is
    # preserved in the mesh, including the UV/tint seams of the intact art.
    ids=np.where(np.isin(kind,[7,26]),-1,faces)
    starts=np.r_[0,np.flatnonzero(np.diff(ids))+1,len(ids)]
    first=starts[:-1]
    owners=ids[first]
    runs=np.column_stack((first*3,starts[1:]*3))
    used=np.argsort(owners,kind='stable')
    table=runs[used[owners[used]>=0]]
    ends=np.bincount(owners[owners>=0],minlength=count)
    return np.r_[np.r_[0,ends.cumsum()]*2+count+1,table.ravel()].astype('<i4')


def levels(a,b,d,faces,kind):
    # Reject vertical trim, ornament and narrow rails. In each of the
    # main storeys use the horizontal slabs, including their cut edges.
    nn=np.cross(d-a,b-a)
    area=np.linalg.norm(nn,axis=1)*.5
    broad=(np.abs(nn[:,1])>area*1.89)&(area>.0001)&(a[:,1]>.54)
    broad&=np.isin(kind,[0,22,31])|(kind>=64)
    band=np.rint(np.maximum(.0,a[:,1])*4.).astype(int)
    totals=np.bincount(band,weights=np.where(broad,area,0))
    use=np.flatnonzero(broad&(totals[band]>6.))
    cells=[set() for _ in range(SIDE*SIDE)]
    if len(use):
        xy=np.stack([a,b,d],axis=1)[use][:,:,[0,2]]/PITCH+(SIDE-1)*.5
        lo=np.maximum(np.ceil(xy.min(axis=1)).astype(int),0)
        hi=np.minimum(np.floor(xy.max(axis=1)).astype(int)+1,SIDE)
        for k,i in enumerate(use):
            origin=xy[k,0]
            u,w=xy[k,1:]-origin
            det=u[0]*w[1]-u[1]*w[0]
            if abs(det)<1.e-8: continue
            dx=b[i,1]-a[i,1]
            dy=d[i,1]-a[i,1]
            for z in range(lo[k,1],hi[k,1]):
                for x in range(lo[k,0],hi[k,0]):
                    q=x-origin[0]
                    r=z-origin[1]
                    s=(q*w[1]-r*w[0])/det
                    t=(r*u[0]-q*u[1])/det
                    if min(s,t,1.-s-t)<-.00003: continue
                    y=round(float(a[i,1]+dx*s+dy*t)*1024)
                    assert 0<y<32768
                    cells[z*SIDE+x].add((y<<16)|int(faces[i]))
    ends=np.cumsum([len(row) for row in cells])
    table=[j for c in cells for j in sorted(c,reverse=True)]
    return np.r_[np.r_[0,ends]+SIDE*SIDE+1,table].astype('<i4')


def bake(name):
    v,f,c,_,m,t,_=read(name)
    kind=t[f[:,0],1].round().astype(int)
    lookup=ranges(m,kind,len(c))
    floors=levels(*v[f].transpose(1,0,2),m,kind)
    stream=floors.tobytes()+lookup.tobytes()
    with (DEST/(name+'.bin')).open('wb') as out:
        out.write(struct.pack('<4sIII',b'RSP1',len(c),len(floors),len(lookup)))
        out.write(zlib.compress(stream,9))
    print(name,len(floors)-4097,'tiles',len(lookup),'ray bounds')


if __name__=='__main__':
    DEST.mkdir(parents=True,exist_ok=True)
    paths=sorted(SOURCE.glob('*.panel'))
    assert len(paths)==23,'Run pieces.py first'
    for path in paths: bake(path.stem)
