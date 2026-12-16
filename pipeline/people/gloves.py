"""[FICTIONAL] Dress the four field actors. Offline soft edits in the costume
frame leave the original skin, sleeve seam, animation and LOD topology intact.
"""
from pathlib import Path
import struct
import numpy as np
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation

ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'.work'/'wardrobe'
OUT=ROOT/'assets'/'fieldwork'


def rig(i):
    with (WORK/('rig%d.bin'%i)).open('rb') as f:
        n,m=np.fromfile(f,'<u4',2)
        def read(c):
            return np.fromfile(f,'<f4',int(n)*c).reshape(n,c)
        v,no,grid=read(3),read(3),read(4)
        tri=np.fromfile(f,'<i4',m).reshape(-1,3)
        hands=[(read(1)[:,0], np.fromfile(f,'<f4',12).reshape(4,3)) for _ in range(2)]
        assert f.read()==b''
    return v,no,grid,tri,hands


def costume(i,out=OUT):
    with (out/('carry%d.bin'%i)).open('rb') as f:
        n,m=np.fromfile(f,'<u4',2)
        p=np.fromfile(f,'<f4',int(n)*14)
        xyz=p[:3*n].reshape(n,3)
        uv=p[6*n:8*n].reshape(n,2)
        tri=np.fromfile(f,'<u4',m).reshape(-1,3)
        assert f.read(4)==b'LOD1'
        lod=np.fromfile(f,'<u4',np.fromfile(f,'<u4',1)[0]).reshape(-1,3)
    return xyz,tri[uv[tri[:,0],0]!=6],lod[uv[lod[:,0],0]!=6]


def cloud(xyz,tri,seed=57):
    # Fixed-seed area sampling for visual QA. Exact checks use the
    # rendered index and vertex buffers in tests/carriage.gd.
    rnd=np.random.default_rng(seed)
    a,b,c=xyz[tri].transpose(1,0,2)
    area=np.linalg.norm(np.cross(b-a,c-a),axis=1)
    k=rnd.choice(len(a),260000,p=area.astype(float)/sum(map(float,area)))
    s,t=np.sort(rnd.random((2,len(k),1)),axis=0)
    return cKDTree(np.vstack([xyz[np.unique(tri)],a[k]*s+b[k]*(t-s)+c[k]*(1-t)]))

# Artist controls in millimetres, local to the costume chart.
OFFSET=np.array([[[22,27,5],[5,8,-4]],
                 [[81,42,6],[11,19,-2]],
                 [[22,19,4],[10,12,1]],
                 [[19,30,5],[17,9,-3]]],dtype=float)


def smooth(a,b,x):
    u=np.clip((x-a)/(b-a),0.,1.)
    return u*u*(3.-2.*u)


def drape(i,side,chart,q):
    fan,length,pad=chart.T
    x,y,z=q.T
    offset=OFFSET[i,side]
    thumb=smooth(8,34,pad)*smooth(14,57,fan)
    end=smooth(114,194,length)
    bend=smooth(62,142,length)
    near=smooth(7,90,length)
    if not side:
        # Cushion of the left palm, then the curl of the fingers.
        u=x+(-243.-x)*.178*near
        a= [34.,36.,28.,25.][i]
        v=y+(-65.-y)*.417*near
        v+=bend*8.+end*6.
        curl=[9.,8.,13.,6.][i]
        w=z+(-a-11.-offset[2]-z)*bend*.27
        w+=bend*(56.-a-11.-offset[2])*.73
        w+=end*curl
        v+=end*[6.,4.,14.,6.][i]
        # Press the underside without flattening the outer cushion.
        v+=np.exp(-((z+4.)/23.)**2)*near*4.
        # Keep thumb on the opposing side of the fabric.
        twist=thumb*1.19
        centre=np.array([-268.,-51.,16.])
        turn=Rotation.from_rotvec(twist[:,None]*[1.,.048,.0]).apply(q-centre)+centre
        u+=turn[:,0]-x
        v+=turn[:,1]-y+thumb*4.
        w+=turn[:,2]-z+thumb*[1.,1.,-5.,-9.][i]
    else:
        # On the other side the four fingers fold around the near edge.
        u=x+(114.-x)*near*.029+end*11.
        v=y+(-98.-y)*.19*near
        w=z+([7.,9.,6.,8.][i]*near*(1.-thumb)-7.*near*thumb)*(1.-.466*end)
        w+=bend*end*3.
    return np.stack([u,v,w],axis=1)+offset

def soften(old,goal,patch,chart):
    # Local/global as-rigid-as-possible fit. Weld split vertices, hold
    # the sewn hem and allow the skin near the thumb to stretch gradually.
    from scipy.sparse import coo_matrix,diags
    from scipy.sparse.linalg import splu
    _,source,order=np.unique(np.round(old,5),axis=0,return_index=True,return_inverse=True)
    order=order.ravel()
    edges=np.vstack([patch[:,[0,1]],patch[:,[1,2]],patch[:,[2,0]]])
    edges=np.unique(np.sort(order[edges],axis=1),axis=0)
    a,b=edges[edges[:,0]!=edges[:,1]].T
    n=len(source)
    I=coo_matrix((np.tile([1.,-1.],len(a)),(np.repeat(np.arange(len(a)),2),np.c_[a,b].ravel())),shape=(len(a),n)).tocsr()
    x=old[source]
    edge=I@x
    weight=np.clip(7./np.maximum(.5,np.linalg.norm(edge,axis=1)),.18,9.)
    pin=goal[source]
    fan,length,pad=chart[source].T
    stay=np.full(n,.95)
    joint=smooth(8.,49.,fan)*(1.-smooth(99,132,length))
    stay=stay*(1.-.969*joint)
    stay+=smooth(66,93,fan)*.46
    stay[length<15]=120.
    D=diags(stay)
    link=I.T@diags(weight)
    factor=splu((link@I+D).tocsc())
    gather=abs(link)
    y=x.copy()
    for tick in range(22):
        cov=(gather@(((I@y)[:,:,None]*edge[:,None,:]).reshape(len(a),9))).reshape(n,3,3)
        u,_,vt=np.linalg.svd(cov)
        u[:, :, 2]*=np.linalg.det(u@vt)[:,None]
        rot=u@vt
        target=np.einsum('ijk,ik->ij',.5*(rot[a]+rot[b]),edge)
        y=factor.solve(link@target+D@(x+(pin-x)*min(1.,(tick+1)*.12)))
    return y[order]

def unit(a):
    return a/np.maximum(np.linalg.norm(a,axis=1,keepdims=True),1.e-14)


def refit(i,out=OUT):
    v,no,c,t,hands=rig(i)
    p,tri,lod=costume(i,out)
    v0=v.copy()
    saved=[]
    for side,(w,r) in enumerate(hands):
        k=(w>.58)&(c[:,3]==5)&(c[:,1]>.004)
        ids=np.flatnonzero(k)
        x=(v0[k].astype(float)@r[:3]+r[3])*1000
        placed=drape(i,side,c[k,:3]*1000,x)
        # Feather the wrist seam to zero for vertices shared with sleeves.
        delta=placed-x-OFFSET[i,side]
        delta*=smooth(.58,.93,w[k])[:,None]*smooth(.004,.037,c[k,1])[:,None]
        sub=t[k[t].all(axis=1)]
        local=np.searchsorted(ids,sub)
        delta=soften(x,x+delta,local,c[k,:3]*1000)-x
        v[k]+=delta*.001@np.linalg.inv(r[:3])
        saved.append((ids,w,r))

    def smooth_normals(x):
        # Transport the original split normals by the local surface turn.
        a,b,d=x[t].astype(float).transpose(1,0,2)
        face=np.cross(d-a,b-a)
        normal=np.zeros_like(x,dtype=float)
        for j in range(3):
            np.add.at(normal,t[:,j],face)
        return unit(normal)

    k=(v!=v0).any(1)
    a,b=smooth_normals(v0)[k],smooth_normals(v)[k]
    turn=np.cross(a,b)
    theta=np.arctan2(np.linalg.norm(turn,axis=1),np.einsum('ij,ij->i',a,b))
    no[k]=Rotation.from_rotvec(unit(turn)*theta[:,None]).apply(no[k])
    assert np.isfinite(v).all() and np.isfinite(no).all()
    print('Gloves',i,k.sum(),'moved vertices',int(np.rad2deg(np.quantile(theta,.99))),'deg at p99')
    for obj in [tri,lod]:
        tree=cloud(p,obj)
        for side,(ids,w,r) in enumerate(saved):
            q=(v@r[:3]+r[3])
            j=ids[w[ids]>.77]
            d=tree.query(q[j]+OFFSET[i,side]*.001)[0]
            assert (d<.005).sum()>84,(i,side)
    with (WORK/('glove%d.bin'%i)).open('wb') as f:
        f.write(struct.pack('<I',len(v)))
        f.write(v.tobytes())
        f.write(no.tobytes())
        f.write((OFFSET[i]*.001).astype('<f4').tobytes())


if __name__=='__main__':
    for i in range(4):
        refit(i)
