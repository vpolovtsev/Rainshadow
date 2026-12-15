"""[FICTIONAL] Bake animated, relightable clouds for the Rainshadow renderer.

All distances, densities and motion are in paint and grid units. This is a
graphics effect, including the fire tint. It models no physical material.
Run with --bank 0 .. 3 for separate jobs and --pack after reviewing the frames.
"""
from pathlib import Path
import sys, zlib, time, argparse
import numpy as np
from scipy import ndimage as ndi, fft
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'.work/plumes38/bake'
OUT=ROOT/'assets/sky/billows.bin'
N=80
SIZE=192
SLICES=80
STEPS=24
F=np.float32


def gaussian(a,sigma):
    return ndi.gaussian_filter(a,sigma,mode='wrap')


def noise(rng,scale):
    f=gaussian(rng.standard_normal((N,N,N),dtype=F),scale)
    return f/max(1.e-5,f.std())


def curl(field):
    return np.array([np.gradient(field[j],axis=i)-np.gradient(field[i],axis=j)
                     for i,j in ((1,2),(2,0),(0,1))])


def sample(a,at):
    return ndi.map_coordinates(a,at,order=1,prefilter=False,mode='grid-wrap')


def sphere(pos,center,radius):
    q=(pos-np.array(center,F)[:,None,None,None])/np.array(radius,F)[:,None,None,None]
    return np.maximum(0.,1.-np.sum(q*q,axis=0))


def project(u,k):
    # Remove compression in one periodic grid. Fade velocity near the
    # edges before transport, since left and right must not touch on film.
    a=fft.rfftn(u,axes=(-3,-2,-1),workers=1)
    a-=k*np.sum(a*k,axis=0)
    return fft.irfftn(a,axes=(-3,-2,-1),workers=1)


class Cloud:
    def __init__(self,bank):
        self.bank=bank
        self.fire=bank==3
        rng=np.random.default_rng(29019+193*bank)
        self.pos=np.indices((N,N,N),dtype=F)
        coords=self.pos-F((N-1)*.5)
        self.edge=np.clip((.445*N-np.max(abs(coords),axis=0))/(.11*N),0.,1.)
        freq=fft.fftfreq(N).astype(F)
        self.k=np.asarray(np.meshgrid(freq,freq,fft.rfftfreq(N).astype(F),indexing='ij'))
        self.k/=np.maximum(1.e-6,np.linalg.norm(self.k,axis=0))
        self.density=np.zeros((N,N,N),F)
        self.billow=rng.uniform(-.09,.09,3).astype(F)[:,None,None,None]
        self.billow[1]=.0
        field=np.array([3.4*noise(rng,4.)+.81*noise(rng,2.) for _ in range(3)])
        self.speed=.48*curl(field)
        # Stagger several lobes of different sizes. The pale banks roll
        # outwards. The dark one and the tongues have a taller leading curl.
        size=[[21.,11.,19.],[16.,12.,21.],[15.,15.,13.],[9.,16.,8.]][bank]
        pivot=np.array([0.,[-9.,-8.,-11.,-11.][bank],0.],F)
        self.lift=sphere(coords,pivot,size)
        self.density=.64*self.lift
        for i in range(29):
            t=rng.normal(size=3)
            center=pivot+size*t/(np.linalg.norm(t)+1.e-5)*rng.uniform(.21,1.1)
            width=np.array(size)*rng.uniform(.31,.64,3)
            a=sphere(coords,center,width)
            self.density+=a*rng.uniform(.26,1.)
        self.density*=np.maximum(.03,.81+.36*noise(rng,1.6)+.26*noise(rng,3.8))
        self.density=np.tanh(self.density)*self.edge
        self.speed[1]+=self.lift*[3.6,3.1,4.3,5.8][bank]
        self.speed[2]+=self.lift*[1.2,-1.4,.8,1.3][bank]
        self.velocity=project(self.speed,self.k)
        self.source=self.density.copy()
        self.pressure=[.045,.053,.078,.132][bank]
        self.strength=[.117,.126,.14,.18][bank]
        self.step=0
        self.tex=np.array([noise(rng,1.15) for i in range(3)])
        self.fray=noise(rng,.58)
        self.clock=time.monotonic()

    def tick(self):
        self.step+=1
        # Semi-Lagrangian transport. A limited reverse step holds small
        # tufts together as their silhouettes turn over.
        v=self.velocity*self.edge
        shift=self.pos-v
        r=sample(self.density,shift)
        back=sample(r,self.pos+v)
        diff=np.clip(self.density-back,-.32,.32)
        r+=.39*sample(diff,shift)
        self.density=np.clip(r,0.,1.)*self.edge
        v=np.array([sample(a,shift) for a in v])
        spin=curl(v)
        g=np.array(np.gradient(np.linalg.norm(spin,axis=0)))
        g/=.001+np.linalg.norm(g,axis=0)
        v+=self.strength*np.cross(g,spin,axis=0)
        v[1]+=self.density*self.pressure
        if self.fire:
            s=np.clip((31.-self.step)*.094,.0,1.)
            self.density=np.maximum(self.density,self.source*s)
            self.density*=.943
            v[1]+=self.lift*(.38*s)
            v[2]+=self.lift*F(.32*np.cos(self.step*.32))
        self.velocity=project(v,self.k)*.985

    def detail(self):
        # Advancing eddies in the fluid supply the broad roll. Sub-cell
        # wisps drift up the cloud at two different speeds.
        pos=np.mgrid[.5:N-.5:complex(SLICES),.5:N-.5:complex(SIZE),.5:N-.5:complex(SIZE)].astype(F)
        drift=self.billow*self.step
        drift[1]=self.step*(.76 if self.fire else .39)
        q=(pos-drift)*.81
        vec=np.array([sample(f,q) for f in self.tex])
        q*=2.14
        q[1]+=self.step*.24
        for i in range(3):
            vec[i]+=.49*sample(self.tex[(i+2)%3],q)
        mist=sample(self.fray,q*1.24)
        coord=pos+vec*(.92 if self.fire else 1.27)
        value=sample(self.density,coord)
        cloud=value*np.clip(.86+mist*.55,.0,1.68)
        return np.maximum(cloud-.036,0.)*sample(self.edge,pos)

    def render(self):
        d=self.detail()
        # Beer-style integration in arbitrary paint units. Store a normal
        # from four opposing light integrals and a cavity weight so live
        # cast shadows, weather and time of day can still light each puff.
        d=ndi.gaussian_filter(d,(.32,.42,.42))*(.26 if self.fire else .137)
        col=d.sum(axis=0)
        alpha=-np.expm1(-col)
        fwd=np.cumsum(d[::-1],axis=0)[::-1]-.5*d
        weights=d*np.exp(-fwd)
        weights/=.00001+weights.sum(axis=0)
        def opposing(axis):
            line=d*(SLICES/SIZE)
            near=np.cumsum(line,axis=axis)-.5*line
            far=np.maximum(0.,line.sum(axis=axis,keepdims=True)-near)
            a=(weights*np.exp(-near)).sum(axis=0)
            b=(weights*np.exp(-far)).sum(axis=0)
            return b-a,b+a
        sx,tx=opposing(2)
        sy,ty=opposing(1)
        fill=np.clip(.21*(tx+ty)+.34*(weights*np.exp(-fwd)).sum(axis=0),0.,1.)
        if self.fire:
            h=np.linspace(1.,0.,SIZE,dtype=F)[:,None]
            fill=np.clip(.12*h+.92*(weights*np.minimum(d*7.,1.)).sum(axis=0),0.,1.)
        channels=np.stack([alpha,.5+.49*sx,.5+.49*sy,fill],axis=-1)[::-1]
        return np.rint(255*channels).astype('u1')

def review(a,b):
    f=a.astype(F)/255.
    alpha=f[...,0,None]
    x,y=(f[...,1]-.5)*2.,(f[...,2]-.5)*2.
    lighting=np.clip(.086+f[...,3]*.67+.41*(y-x),.08,1.1)
    tint=np.array([[.91,.82,.71],[.9,.88,.84],[.14,.138,.146],[1.,.33,.033]])[b]
    tone=lighting[...,None]*tint
    if b==3:
        heat=alpha*f[...,3,None]
        tone=np.minimum(1.,(alpha+2.5*heat)*tint+.74*heat*heat)
    rgb=alpha*tone+(1.-alpha)*np.array([.14,.25,.39])
    return np.rint(255.*np.clip(rgb,0.,1.)**.455).astype('u1')


def bake(b):
    WORK.mkdir(exist_ok=True,parents=True)
    s=Cloud(b)
    for i in range(STEPS):
        for _ in range(2): s.tick()
        a=s.render()
        print('bank',b,'frame',i,'coverage %.3f'%(a[...,0].mean()/255),'edge',
              max(a[:,[0,-1],0].max(),a[[0,-1],:,0].max()),round(time.monotonic()-s.clock,2),flush=True)
        p=WORK/f'{b}-{i:02}'
        np.save(p,a)
        Image.fromarray(review(a,b)).save(p.with_suffix('.png'))


def pack():
    blocks=[]
    for b in range(4):
        for i in range(STEPS):
            a=np.load(WORK/f'{b}-{i:02}.npy')
            assert a.shape==(SIZE,SIZE,4) and a.dtype==np.uint8
            assert np.percentile(a[...,0],99)>15 and np.mean(a[...,0])>1.
            assert max(a[:,[0,-1],0].max(),a[[0,-1],:,0].max())==0
            blocks.append(a.tobytes())
    raw=b''.join(blocks)
    out=zlib.compress(raw,9)
    print('Billows',len(raw),'bytes ->',len(out))
    OUT.write_bytes(out)


if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--bank',type=int,nargs='+',choices=range(4))
    p.add_argument('--pack',action='store_true')
    args=p.parse_args()
    for b in args.bank or ([] if args.pack else range(4)): bake(b)
    if args.pack or not args.bank: pack()

