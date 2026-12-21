"""[FICTIONAL] Offline check for visually disconnected pieces of flight art.

Sample both sides of the rendered triangles using longest-edge bisection.
Connect occupied cells including a tolerance for a hairline contact seam.
A hidden interior fastener or loose control may be intentional. Report its
centroid and nearest distance for manual inspection, never auto-weld it.
"""
import argparse
import numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from airframes import LIBRARY, FLEET, merged, ROOT
from hangar import fit


def sample(p,pitch):
    scale=pitch*pitch
    pts=p.position
    faces=p.faces
    all_points=[pts]
    while len(faces):
        tri=pts[faces]
        delta=tri[:,[1,2,0]]-tri
        squares=(delta*delta).sum(2)
        pick=np.where(squares.max(1)>scale)[0]
        if not len(pick):
            break
        longest=np.argmax(squares[pick],axis=1)
        a,b,c=[tri[pick,(longest+j)%3] for j in range(3)]
        mid=(a+b)*.5
        all_points.append(mid)
        pts=np.concatenate([a,b,c,mid])
        n=len(pick)
        v=np.arange(n)
        faces=np.vstack([np.stack([v,v+3*n,v+2*n],axis=1),
                         np.stack([v+n,v+3*n,v+2*n],axis=1)])
    return np.concatenate(all_points)


def components(m,spacing=.021):
    p=merged(m.geometry())
    size=spacing*.443
    samples=sample(p,spacing*.807)
    loc=np.rint(samples/size).astype('i')
    cells,back=np.unique(loc,axis=0,return_inverse=True)
    back=back.ravel()[:len(p.position)]
    cloud=cKDTree(cells)
    pairs=cloud.query_pairs(2.31,output_type="ndarray")
    adj=coo_matrix((np.ones(len(pairs),'B'),pairs.T),shape=(len(cells),)*2)
    n,group=connected_components(adj,directed=False)
    largest=np.argmax(np.bincount(group))
    labels=group[back]
    base=cKDTree(cells[group==largest]*size)
    count=[]
    for k in range(n):
        if k==largest:
            continue
        points=p.position[labels==k]
        if not len(points):
            continue
        lo,hi=points.min(0),points.max(0)
        centre=(lo+hi)*.5
        spread=hi-lo
        gap=base.query(points)[0].min()
        count.append((len(points),gap,centre,spread))
    return sorted(count, key=lambda row:-row[0])


def report(name,library,spacing,limit):
    m=fit(name,library)
    parts=components(m,spacing)
    print(name,'islands',len(parts),flush=True)
    for n,d,c,b in parts[:limit]:
        print('%5d %3d'%(n,d*1000),np.round(c,3),np.round(b,2))


if __name__=='__main__':
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument('--library',type=type(ROOT),default=LIBRARY)
    args.add_argument('--pitch',type=float,default=.032)
    args.add_argument('--limit',type=int,default=16)
    args.add_argument('subjects',nargs='*')
    opt=args.parse_args()
    for name in opt.subjects or FLEET:
        report(name,opt.library,opt.pitch,opt.limit)
