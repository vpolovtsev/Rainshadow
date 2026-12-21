"""[FICTIONAL] Folded skin, bulkheads, flange strips and loose cable ends.

Build a cross section from the cut contour of each individual part. The
wing, little brackets, tanks and pipes must close independently. Joining
all their endpoints into one hull would fill the air between the parts.
"""
import numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from saw import unit, joint


def loops(edges):
    vertices=edges[:,:,:3].reshape(-1,3)
    pairs=cKDTree(vertices).query_pairs(.0021,output_type='ndarray')
    links=np.vstack([np.arange(len(vertices)).reshape(-1,2),pairs])
    graph=coo_matrix((np.ones(len(links)),tuple(links.T)),(len(vertices),)*2)
    count,ids=connected_components(graph,directed=False)
    labels=ids[::2]
    for i in range(count):
        group=edges[labels==i]
        yield group[:,:,:3]


def plank(a,b,c,colour):
    # Arbitrary triangle batch. The material takes its light and dark
    # variation from the vertex colour and world-space burn pattern.
    xyz=np.stack(np.broadcast_arrays(a,b,c),axis=-2).reshape(-1,3,3)
    norm=unit(np.cross(xyz[:,1]-xyz[:,0],xyz[:,2]-xyz[:,0]))
    n=np.broadcast_to(norm[:,None,:],xyz.shape)
    tint=np.broadcast_to(np.array(colour).reshape(-1,1,3),xyz.shape)
    return np.concatenate([xyz,n,xyz[:,:,:2],tint],axis=-1)


def sides(a,b,c,d,colour):
    return [plank(a,b,c,colour),plank(c,d,a,colour)]


def wire(points,r,tint):
    p=np.array(points)
    pole=unit(np.diff(p,axis=0))
    axis=unit(np.vstack([pole[:1],.5*(pole[1:]+pole[:-1]),pole[-1:]]))
    seed=np.eye(3)[np.argmin(np.abs(axis[0]))]
    spread=unit(np.cross(axis,seed))
    up=np.cross(axis,spread)
    phase=np.arange(6)*np.pi/3.
    tube=p[:,None,:]+r*(spread[:,None,:]*np.cos(phase)[None,:,None]+up[:,None,:]*np.sin(phase)[None,:,None])
    next_ring=np.roll(tube,-1,axis=1)
    return sides(tube[:-1],tube[1:],next_ring[1:],next_ring[:-1],tint)


def flange(name,key,edges,inner):
    orient,_,scale=joint(name,key)
    out=unit(orient)*(1 if inner else -1)
    faces=[]
    rng=np.random.default_rng(190917+key*73+len(edges)*13+int(inner))
    for edge in edges.values():
        for loop in loops(edge):
            if len(loop)<2:
                continue
            cloud=loop.reshape(-1,3)
            centre=np.mean(cloud,axis=0)
            length=np.linalg.norm(cloud-centre,axis=1).max()
            depth=min(scale,length*.48)
            a,b=loop[:,0],loop[:,1]
            dull=np.array([.037,.031,.024])
            bright=np.array([.33,.286,.202])
            def ring(f,d):
                pts=centre+(loop-centre)*f-d*depth*out
                return pts[:,0],pts[:,1]
            p,q=ring(.972,.168)
            r,s=ring(.80,.781)
            x,y=ring(.837,1.283)
            faces+=sides(a,b,q,p,bright*rng.uniform(.27,1.1,(len(a),1)))
            faces+=sides(p,q,s,r,dull*1.86)
            faces+=sides(r,s,y,x,bright*.275)
            faces.append(plank(x,y,centre-out*depth*2.08,dull*rng.uniform(.22,.98,(len(a),1))))
            if len(loop)<6 or length<.29:
                continue
            # Flanges and cross-bracing below the torn skin. Build no
            # broad convex closure between unrelated loops.
            for i in rng.choice(len(a),min(9,len(a)//3),replace=False):
                vec=unit(a[i]-centre)
                wide=unit(np.cross(vec,out))
                corner=a[i]-depth*out*.19
                anchor=r[i]+wide*min(.024,length*.041)
                faces+=sides(r[i],corner,corner+wide*depth*.28,anchor,bright*rng.uniform(.33,.86))
            if length<.447:
                continue
            drop=np.array([0.,-1.,0.])
            for i in range(2 if key==3 else 1):
                at=centre+(.26*rng.uniform(-1.,1.))*(cloud[rng.integers(len(cloud))]-centre)
                start=at-out*depth*1.37
                side=unit(np.cross(out,drop))
                dist=min(.47,.69*length)*rng.uniform(.6,1.257)
                arc=out*dist
                drape=drop*rng.uniform(.31,1.014)*dist
                elbow=side*rng.uniform(-.327,.327)*dist
                points=[start,start+arc*.44+elbow*.18,start+arc*.88+elbow+drape*.17,
                        start+arc*1.06+elbow+drape*.638,start+arc*.843+elbow*.64+drape]
                faces+=wire(points,rng.uniform(.008,.019),[.011,.012,.009])
                faces+=wire([points[-1],points[-1]+.022*unit(points[-1]-points[-2])],.008,[.353,.173,.078])
    if not faces:
        raise RuntimeError((name,key,'no closed cross section'))
    return np.concatenate(faces).astype('f')
