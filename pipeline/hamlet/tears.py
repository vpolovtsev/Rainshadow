"""[FICTIONAL] Exposed cores across shared edges of the real cut mesh.

Run after pieces.py. The two owners turn a hidden edge on only if the
neighbour is missing. Material depths and chip spacing are game values.
"""
from pathlib import Path
import struct
import zlib
import numpy as np
from bonds import read, SOURCE

ROOT=Path(__file__).resolve().parents[2]
DEST=ROOT/'assets/structures/seams'


def lines(name):
    v,f,c,g,m,t,col=read(name)
    # Clockwise faces. Weld across material boundaries too.
    _,tag=np.unique(np.rint(v*132).astype(np.int32),axis=0,return_inverse=True)
    tag=tag.ravel()
    a,b,d=v[f].transpose(1,0,2)
    nn=np.cross(d-a,b-a)
    normal=nn/np.maximum(.000001,np.linalg.norm(nn,axis=1))[:,None]
    links=np.vstack((f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]))
    owner=np.tile(np.arange(len(f)),3)
    primary=np.sort(tag[links],axis=1)
    _,idx,count=np.unique(primary,axis=0,return_inverse=True,return_counts=True)
    ordered=np.argsort(idx.ravel(),kind='stable')
    jump=np.cumsum(count)-count
    edge=ordered[jump[count==2]]
    other=ordered[jump[count==2]+1]
    first=owner[edge]
    second=owner[other]
    A=m[first]
    B=m[second]
    start,end=v[links[edge]].transpose(1,0,2)
    n=normal[first]
    length=np.linalg.norm(end-start,axis=1)
    kind=t[f[first,0],1].round().astype(int)
    layer=(t[f[first,0],0]%16).round().astype(int)
    # Only structural skins and the substantial plaster and boarded faces
    # of an interior. Exclude trim, room furnishings, windows and cut cards.
    outer=kind>=32
    floor=np.isin(kind,[0,22,27,31])&(abs(n[:,1])>.79)
    slab=floor&np.isin(layer,[1,4,6,11,13])&(length>.33)
    wall=(kind==0)&np.isin(layer,[0,1,4,6])&(length>.41)
    usable=(length>.106)&(A!=B)&(outer|slab|wall)&(np.sum(n*normal[second],axis=1)>.925)
    usable&=(np.linalg.norm(n,axis=1)>.97)&(np.maximum(start[:,1],end[:,1])>.11)
    # Nearby courses often have stacked interior and exterior finishes.
    # Prefer the outer silhouette for duplicate segments.
    selected=np.flatnonzero(usable)
    p=(start+end)*.5
    label=np.c_[np.rint(p*5).astype(int),np.minimum(A,B),np.maximum(A,B)]
    order=selected[np.argsort(-length[selected]-outer[selected]*3)]
    _,kept=np.unique(label[order],axis=0,return_index=True)
    j=order[kept]
    rng=np.random.default_rng(101771+sum((i+7)*ord(ch) for i,ch in enumerate(name)))
    # In owner A the cross vector points inwards. Owner B uses its opposite.
    x=end[j]-start[j]
    depth=np.where(outer,.259,.144)
    depth=np.where(kind>=64,.173,depth)
    depth=np.where(layer==6,.119,depth)
    depth=np.where((kind==22)&(layer==4),.197,depth)
    depth=depth[j]*rng.uniform(.773,1.18,len(j))
    y=n[j]*depth[:,None]
    z=np.cross(x,y)/length[j,None]
    frame=np.stack((x,y,z,start[j]),axis=2)
    assert (np.linalg.det(frame[:,:,:3])>0.).all()
    style=np.select([layer==6,layer==0,kind>=64],[1,2,3],default=0)
    data=np.column_stack([frame.reshape(len(j),12),A[j],B[j],style[j],rng.random(len(j))])
    assert np.isfinite(data).all()
    return data.astype('<f4'),len(c)


def bake(name):
    table,n=lines(name)
    with (DEST/(name+'.bin')).open('wb') as f:
        f.write(struct.pack('<4sII',b'RSS1',len(table),n))
        f.write(zlib.compress(table.tobytes(),9))
    print(name,len(table),'fracture edges')


if __name__=='__main__':
    DEST.mkdir(parents=True,exist_ok=True)
    paths=sorted(SOURCE.glob('*.panel'))
    assert len(paths)==23,'Run pieces.py first'
    for path in paths: bake(path.stem)
