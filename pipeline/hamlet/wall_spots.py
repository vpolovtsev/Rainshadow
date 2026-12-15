"""[FICTIONAL] Find unobstructed parts of real game meshes for decorative chips.
Run facade_survey.gd first. Work from the shipped UV tags and triangles.
Distances below are model-space artistic choices for this particular kit.
"""
from pathlib import Path
import numpy as np
import json,struct
root=Path('.work/walls51')
def model(name,cut=False):
 raw=(root/'survey'/(('open-' if cut else '')+name+'.bin')).read_bytes()
 n,t=struct.unpack_from('<II',raw)
 vv=np.frombuffer(raw,'<f4',count=n*14,offset=8)
 p,axis,uv,tag,col=np.split(vv,np.cumsum([3,3,2,2])*n)
 v=np.column_stack([x.reshape(n,-1) for x in (p,axis,uv,tag,col)])
 assert len(raw)==8+4*(n*14+t)
 return v,np.frombuffer(raw,'<i',offset=8+n*56).reshape(-1,3)
names=[p.stem for p in sorted((root/'survey').glob('*.bin')) if not p.stem.startswith('open-')]
def walls(name,cut=False):
 v,t=model(name,cut);s=v[t[:,0]]
 mask=(s[:,9]>=32)&(s[:,9]<64)
 return v,t[mask]

import cv2
from collections import Counter
cv2.setNumThreads(1)
H=688
W=1584
M=88
# side as seen from the outside, followed by outward
SIDES=np.array([[[-1,0,0],[0,0,-1]],[[0,0,-1],[1,0,0]],[[1,0,0],[0,0,1]],[[0,0,1],[-1,0,0]]])
def plane(v,t,side):
    x,n=SIDES[side]
    return np.c_[v[:,:3]@x,v[:,1],v[:,:3]@n],v[:,3:6]@n
def raster(p,t):
    out=np.zeros((H,W),'uint8')
    a=np.rint(p[:,:2]*M+[W/2,0]).astype('int32')
    for m in a[t]:cv2.fillConvexPoly(out,m,1)
    return out
def chart(v,t,center,side,surface):
    # Read coordinates and vertex tint from a real source triangle.
    # At rest all the little faces share this one affine projection.
    u,n=SIDES[side]
    s=v[t[:,0]]
    same=(s[:,9]>=32)&(s[:,9]<64)&((s[:,8]%16)==surface)
    same&=(s[:,3:6]@n>.965)&(abs((s[:,:3]-center)@n)<.002)
    ids=t[same]
    p=v[ids,:3]-center
    xy=np.dstack([p@u,p[:,:,1]])
    a=xy[:,:,0]*np.roll(xy[:,:,1],-1,1)-xy[:,:,1]*np.roll(xy[:,:,0],-1,1)
    keep=(a.min(1)>=-1e-6)|(a.max(1)<=1e-6)
    assert keep.any()
    j=keep.argmax()
    tri=ids[j]
    basis=np.column_stack((xy[j],np.ones(3)))
    uv=np.linalg.solve(basis,v[tri,6:8])
    assert abs(uv[0,1])+abs(uv[1,0])<.00001
    assert uv[0,0]>.0 and uv[1,1]<.0
    tone=np.linalg.solve(basis,v[tri,10:13])[2]
    return [*uv[2],uv[0,0],uv[1,1],*tone]


def candidates(name):
    full=model(name)
    cut=model(name,True)
    out=[]
    for side,(u,n) in enumerate(SIDES):
        v,t=full
        coord,ns=plane(v,t,side)
        tag=np.rint(v[t[:,0],9]).astype(int)
        outside=(tag>=32)&(tag<64)&(ns[t].min(1)>.975)&(coord[t,2].min(1)>1.)
        facades=sorted(set((int(round(v[j,8]))%16,round(float(coord[j,2]),4)) for j in t[outside,0]))
        for surface,depth in facades:
            def support(pair):
                a,b=pair
                p,s=plane(a,b,side)
                group=a[b[:,0],9]
                same=(group>=32)&(group<64)&(np.rint(a[b[:,0],8]).astype(int)%16==surface)
                same&=(s[b].min(1)>.975)&(abs(p[b,2]-depth).max(1)<.0026)
                return raster(p,b[same])
            whole=support(full)
            if whole.sum()<M*M*.25:continue
            left=support(cut)
            # Keep hardware, signs and windows out of the footprint. Use
            # actual triangle silhouettes. Ignore temporary scaffold.
            front=coord[t,2].max(1)
            rear=coord[t,2].min(1)
            block=(front>depth+.005)&(rear<depth+.253)&(tag!=7)
            whole[raster(coord,t[block])>0]=0
            y,x=np.mgrid[:H,:W]
            xx=(x-W/2)/M
            z=xx*u[2]+depth*n[2]
            # Each cut must lie on one side of the removable half only.
            whole[((z>.0)&(left==0))|(abs(z)<.13)]=0
            whole[0]=0
            whole[-1]=0
            dist=cv2.distanceTransform(whole,cv2.DIST_L2,5)/M
            if dist.max()<.224:continue
            keep=np.minimum(.838,.953*dist-.036)
            score=keep*(.856+.187*np.exp(-((y/M-1.67)/.951)**2)+.053*np.cos(xx*3.42+y*.035))
            score[(y/M<.715)|(y/M>4.6)|(keep<.206)]=0.
            # Keep several alternatives along each elevation.
            for _ in range(8):
                j,i=np.unravel_index(np.argmax(score),score.shape)
                if score[j,i]<.202:break
                radius=float(keep[j,i])
                center=np.round(xx[j,i]*u+j/M*np.array([0,1,0])+depth*n,5)
                out.append([*center.tolist(),round(radius,4),side,surface,*chart(v,t,center,side,surface)])
                score[((x-i)**2+(y-j)**2)<(M*(radius+.814))**2]=0.
    return out

def main():
    data={k:candidates(k) for k in names}
    for name,d in data.items():
        front=[q for q in d if q[2]<0]
        back=[q for q in d if q[2]>0]
        print('%10s   %2d / %2d'%(name,len(front),len(back)),[(int(i),sum(p[4]==i for p in d),round(max([p[3] for p in d if p[4]==i]+[0]),2)) for i in range(4)])
    print('count',sum(map(len,data.values())),'materials',Counter(q[5] for d in data.values() for q in d))
    (root/'sockets.json').write_text(json.dumps(data))
if __name__=='__main__':main()
