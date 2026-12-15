"""[FICTIONAL] Pack pitted steel, exposed paint, fine relief and broken glass.
The two CC0 materials and credits are under reference/column. Surface noise
is sampled on the undeformed mesh. The glass pattern is original artwork.
"""
from pathlib import Path
import hashlib
import numpy as np
import cv2

ROOT=Path(__file__).resolve().parents[2]
SRC=ROOT/'reference/column/wear'
OUT=ROOT/'assets/units/column'
TEMP=ROOT/'.work/wreck31'
SIDE=1024
cv2.setNumThreads(1)


def read(stem,md5):
    p=SRC/(stem+'_2k.png')
    assert hashlib.md5(p.read_bytes()).hexdigest()==md5,p
    src=cv2.imread(str(p),cv2.IMREAD_UNCHANGED)
    assert src.dtype==np.uint16 and src.shape[:2]==(2048,2048)
    return cv2.resize(src,(SIDE,SIDE),interpolation=cv2.INTER_AREA).astype('f')/65535.


def normalize(v):
    a,b=np.percentile(v,(1.,99.))
    return np.clip((v-a)/(b-a),0.,1.).astype('f')


def smooth(v,scale):
    # Build seamless neighbourhoods for the fine layers.
    n=2*int(np.ceil(scale*3))+1
    s=n//2
    return cv2.GaussianBlur(np.pad(v,((s,s),(s,s)),mode='wrap'),(n,n),scale)[s:-s,s:-s]


def cracked():
    rng=np.random.default_rng(19963)
    image=np.zeros((SIDE*2,SIDE*2),np.uint8)
    center=np.array([.5,.5])*SIDE
    def direction(a):
        return np.array([np.cos(a),np.sin(a)])
    def path(points,value,w=1):
        line=np.rint(np.array(points)*2).astype(np.int32)
        cv2.polylines(image,[line],False,int(value),w,cv2.LINE_AA)
    spokes=[]
    for a in np.arange(22)*2.*np.pi/22.+rng.uniform(-.1,.1,22):
        radius=rng.uniform(156.,484.)
        angle=a
        points=[center]
        for j in range(36):
            angle=a+.64*(angle-a)+rng.normal(0,.148)
            points.append(points[-1]+direction(angle)*radius/36*rng.uniform(.5,1.5))
            if j>3 and rng.random()<.085:
                twig=[points[-1]]
                turn=angle+rng.choice([-1,1])*rng.uniform(.24,1.13)
                for k in range(rng.integers(3,12)):
                    twig.append(twig[-1]+direction(turn+rng.normal(0,.21))*rng.uniform(3.,12.))
                path(twig,rng.uniform(112,213),1)
        path(points,rng.uniform(197,254),rng.integers(2,5).item())
        spokes.append(np.array(points))
    # Discontinuous bridges between the long cracks. Keep the steps uneven
    # so the innermost pieces are much finer than the ones near the seal.
    for a,b in zip(spokes,spokes[1:]+spokes[:1]):
        for r in [8,15,25,39,58,88,139,241]:
            if rng.random()<r/300.: continue
            u=rng.uniform(.77,1.32)*r
            if min(np.linalg.norm(a[-1]-center),np.linalg.norm(b[-1]-center))<u: continue
            start=a[np.abs(np.linalg.norm(a-center,axis=1)-u).argmin()]
            end=b[np.abs(np.linalg.norm(b-center,axis=1)-u*rng.uniform(.81,1.14)).argmin()]
            mid=(start+end)*.5+rng.normal(0.,.049*r,2)
            path([start,mid,end],rng.uniform(103,234),rng.integers(1,4).item())
    for _ in range(245):
        p=center+rng.normal(0.,12.,2)
        path([p,p+rng.normal(0,3.,2)],rng.uniform(126,255),rng.integers(1,4).item())
    cracks=cv2.resize(image,(SIDE,SIDE),interpolation=cv2.INTER_AREA).astype('f')/255.
    border=np.minimum(np.arange(SIDE),np.arange(SIDE)[::-1])
    edge=np.clip((border-5.)/41.,0.,1.)
    return np.clip((cracks+.48*smooth(cracks,1.3))*edge[:,None]*edge[None,:],0.,1.)


def build():
    rough=read('rust_coarse_01_rough','153d3c923bb12f4d0c1f0d0f67b480a9')[:,:,0]
    detail=read('rusty_metal_04_disp','777787f21544949b7b61068b6b9bca97')
    b,g,r,_=cv2.split(read('rusty_metal_04_diff','fd94b4a30767d01fbf3593703f1df888'))
    oxide=normalize(rough-.19*smooth(rough,11.))
    paint=normalize(.52*b+.38*g-.22*r+.28*detail)
    pits=normalize(.42*(detail-smooth(detail,4.))+.018*(g-smooth(g,1.4)))
    fields=np.stack([oxide,paint,pits,cracked()],axis=2)
    data=np.uint8(np.rint(fields*255.))
    assert data.shape==(1024,1024,4) and np.min(data.std(axis=(0,1)))>9.
    return data


if __name__=='__main__':
    maps=build()
    TEMP.mkdir(exist_ok=True,parents=True)
    path=OUT/'wear.bin'
    maps.tofile(path)
    proof=np.vstack([np.hstack([maps[:,:,0],maps[:,:,1]]),np.hstack([maps[:,:,2],maps[:,:,3]])])
    cv2.imwrite(str(TEMP/'masks.png'),proof)
    print(path,hashlib.sha256(path.read_bytes()).hexdigest(),maps.mean(axis=(0,1)),maps.std(axis=(0,1)))

