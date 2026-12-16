"""[FICTIONAL] Make a contact graph from each existing cut-up shell.

Run after pieces.py. No destructive processing of the source meshes.
Positions use the game's art coordinates. Wall strength, glue, weight
and the support tests are artistic approximations in abstract units.
"""
from pathlib import Path
import struct
import math
import numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

ROOT=Path(__file__).resolve().parents[2]
SOURCE=ROOT/'.work/cards/loose'
DEST=ROOT/'assets/structures/bonds'
HEADER=b'RSB3'
STRIDE=16


def read(name):
    with (SOURCE/(name+'.panel')).open('rb') as f:
        n,k,count=struct.unpack('<III',f.read(12))
        def stream(stride):
            return np.fromfile(f,'<f4',n*stride).reshape(n,stride)
        xyz,no,uv,tags,col,motion=[stream(j) for j in [3,3,2,2,4,4]]
        tri=np.fromfile(f,'<u4',k).reshape(-1,3)
        assert not f.read()
    # The unique centre is shared by the draw, snow surface and light blocker.
    center,owner=np.unique(motion[:,:3],axis=0,return_inverse=True)
    owner=owner.ravel()
    assert len(center)==count
    face=owner[tri[:,0]]
    assert np.all(owner[tri]==face[:,None])
    return xyz,tri,center,owner,face,tags,col


def properties(name):
    xyz,tri,center,owner,face,tags,col=read(name)
    n=len(center)
    half=np.zeros_like(center)
    np.maximum.at(half,owner,np.abs(xyz-center[owner]))
    a,b,c=xyz[tri].transpose((1,0,2))
    area=np.linalg.norm(np.cross(b-a,c-a),axis=1)*.5
    total=np.bincount(face,area,minlength=n)
    def average(values):
        return np.bincount(face,values*area,minlength=n)/np.maximum(.000001,total)
    kind=tags[tri[:,0],1].round().astype(int)
    core=np.isin(kind,[7,12,26])
    stage=np.ones(n)
    np.minimum.at(stage,owner,col[:,3])
    roof=average(np.isin(kind,[2,8,18,19,20]))
    skin=average(core)
    side=average(tags[tri[:,0],0]>=16.)
    pigment=np.column_stack([average(x) for x in col[tri[:,0],:3].T])
    glass=average(np.isin(kind,[1,6,10,15,16]))
    values=np.column_stack([center,total,half,stage,pigment,side,roof,skin,glass,np.zeros(n)])
    assert values.shape==(n,STRIDE)
    return values,xyz,owner

def joins(values,xyz,owner):
    n=len(values)
    center=values[:,:3]
    extent=values[:,4:7]
    # Join actual cut edges, including UV seams. A wide common face
    # resists more than a corner held by a single coincident vertex.
    _,weld=np.unique(np.rint(xyz*240).astype(np.int16),axis=0,return_inverse=True)
    v=weld.ravel()
    inc=coo_matrix((np.ones(len(v)),(v,owner)),shape=(v.max()+1,n)).tocsr()
    inc.data[:]=1.
    shared=inc.T@inc
    pairs=cKDTree(center).query_pairs(4.5,output_type='ndarray')
    a,b=pairs.T
    delta=np.abs(center[a]-center[b])
    ov=extent[a]+extent[b]-delta
    free=np.linalg.norm(np.minimum(ov,0.),axis=1)
    # Fit the close trim and the separate inner and outer faces as well.
    # Thin disconnected sheets should travel with the panel beside them.
    faces=np.minimum(np.minimum(extent[a]*2,extent[b]*2),np.maximum(0.,ov))
    face=np.prod(np.sort(faces,axis=1)[:,1:],axis=1)
    contact=np.asarray(shared[a,b]).ravel()
    strength=np.clip(.13+.45*np.tanh(contact*.184)+.39*np.tanh(2.8*face),.06,1.)
    has=(contact>=1)|((free<.066)&(face>.023))
    weights=np.where(has,strength,0.)
    roots=(center[:,1]-extent[:,1]<.268)&(values[:,3]>.01)
    # A sign or wire can be a separate island. Give only orphaned
    # components one weak link to the closest neighbouring surface.
    for step in range(n):
        graph=coo_matrix((weights[has],(a[has],b[has])),shape=(n,n))
        count,comp=connected_components(graph,directed=False)
        fixed=np.flatnonzero(np.bincount(comp,weights=roots,minlength=count)>0)
        missing=~np.isin(comp,fixed)
        if not missing.any(): break
        admissible=(comp[a]!=comp[b])&(missing[a]|missing[b])
        score=free+np.linalg.norm(delta,axis=1)*.083
        j=np.argmin(np.where(admissible,score,np.inf))
        assert admissible[j],(n,comp[missing])
        has[j]=True
        weights[j]=.093
    values[:,15]=roots.astype(int)
    join=np.column_stack((a[has],b[has],np.rint(weights[has]*1000))).astype('<u2')
    assert join.max()<65535
    return join


def bake(name):
    values,xyz,owner=properties(name)
    contacts=joins(values,xyz,owner)
    assert np.isfinite(values).all() and (values[:,15]>0.).any()
    with (DEST/(name+'.bin')).open('wb') as f:
        f.write(struct.pack('<4sII',HEADER,len(values),len(contacts)))
        f.write(values.astype('<f4').tobytes())
        f.write(contacts.tobytes())
    print(name,len(values),'cells',len(contacts),'bonds',int(sum(values[:,15])),'grounded',flush=True)


if __name__=='__main__':
    DEST.mkdir(parents=True,exist_ok=True)
    files=sorted(SOURCE.glob('*.panel'))
    assert len(files)==23,'Bake pieces.py first'
    for path in files: bake(path.stem)
