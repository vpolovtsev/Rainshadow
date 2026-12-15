"""[FICTIONAL] Original right sole and the surrounding displaced ground.

Run from the project folder with python -B pipeline/terrain/soles.py. UV
maps to a 0.21 by 0.42 game space under the center in people/leg.gd.
R and G store pressure and curled edges. B and A encode surface slopes.
A second image stores the footprint prefiltered at the terrain page pitch.
"""
from pathlib import Path
from concurrent.futures import ProcessPoolExecutor
import sys,json
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/terrain/sole.bin'
PREVIEW=ROOT/'.work/prints39'
H,W=256,128
SCALE=.21/W


def soft(k):
    a=np.clip(k,0,1)
    return a*a*(3.-2.*a)


def main():
    z,x=np.mgrid[.5:H,.5:W]
    rng=np.random.default_rng(20487)
    def grit(s):
        a=gaussian_filter(rng.normal(size=(H,W)),s)
        return a/(a.std()+.00001)
    noise=.64*grit(3.1)+.36*grit(1.4)+.13*grit(.55)
    x=(x-W*.5)*SCALE
    z=(z-H*.5)*SCALE
    # Inside edge on the left, lateral edge on the right. Heel and toe
    # have different outlines and are joined only by a shallow outer strip.
    arch=np.exp(-((z-.038)/.032)**2)
    u=x+.006*np.exp(-((z+.11)/.058)**2)-.011*arch+.0015*noise
    v=z+.0014*grit(2.2)
    a=np.abs(u)
    front=(np.abs(u/.0625)**2.85+np.abs((v+.063)/.094)**2.85)**(1./2.85)
    rear=(np.abs((u-.001)/.052)**3.6+np.abs((v-.103)/.052)**3.6)**(1./3.6)
    bridge=np.hypot((u-.024)/.022,(v-.04)/.044)
    edge=np.minimum.reduce([(front-1.)*.067,(rear-1.)*.051,(bridge-1.)*.023])
    inside=soft(.5-edge/.011)
    # Interleaved edge blocks, broken chevrons and two recessed flex bands.
    line=v-.43*a+.004*np.sign(u)
    teeth=soft((np.cos(line*211.)+.28)*4.)
    outer=soft((a-.034)/.006)
    border=soft((np.cos((v+.16*a)*201.)+.45)*3.)
    strip=soft((abs(a-.024)-.0015)/.003)*soft((a-.002)/.003)
    bars=teeth*strip*(1.-outer)+border*outer
    bars*=1.-soft((.004-np.abs(v+.042))/.003)
    bars*=1.-soft((.004-np.abs(v-.119))/.003)
    depth=.84+.13*np.exp(-((v-.099)/.054)**2)-.39*arch
    rubbed=soft(.53-edge/.014)
    lug=gaussian_filter(bars,1.14)
    bed=inside*depth*(.61+.41*lug)*np.clip(1.+.046*noise,.6,1.21)
    pile=np.exp(-((edge-.011)/.009)**2)*np.clip(.54+.31*grit(3.6)+.14*noise,.04,1.)
    pile*=1.-rubbed
    pile*=.76+.24*soft((abs(v)-.07)*15.)
    dz,dx=np.gradient(gaussian_filter(.007*pile-.015*bed,.91),SCALE)
    tex=np.stack([bed,pile,.5-.48*np.tanh(dx),.5-.48*np.tanh(dz)],axis=-1)
    # Cell centers use an area filter, never the maximum height of a lug.
    avg=np.stack([gaussian_filter(bed,7.),gaussian_filter(pile,6.5)],axis=-1)
    avg[:2]=avg[-2:]=0.
    avg[:,:2]=avg[:,-2:]=0.
    def encode(a): return np.rint(255*np.clip(a,0,1)).astype('u1').tobytes()
    OUT.write_bytes(encode(tex)+encode(avg))
    assert OUT.stat().st_size==H*W*6
    light=np.clip(.78+.32*np.tanh(dx)+.29*np.tanh(dz)-.47*bed+.24*pile,0,1)
    PREVIEW.mkdir(parents=True,exist_ok=True)
    preview=np.hstack([light,light[:,::-1],.78-.61*avg[...,0]+.42*avg[...,1]])
    Image.fromarray(np.uint8(np.clip(preview,0,1)*255)).resize((W*6,H*2)).save(PREVIEW/'relief.png')
    print(OUT,OUT.stat().st_size)


def skin(name):
    sys.path.insert(0,str(ROOT/'pipeline/cards'))
    from prepare import object_data
    object_data(name)


def poses(water=False):
    folder='water' if water else 'soles'
    names=[folder+'/step%d-%03d'%(pace,k) for pace,count in enumerate((204,) if water else (204,144)) for k in range(count)]
    with ProcessPoolExecutor(max_workers=8) as pool:
        list(pool.map(skin,names))



def sheets(water=False):
    """Project the exact game sole into one nonoverlapping texture per pass.

    Red and green hold the embossed relief. Blue is the inverse arrival
    index. Blend only after the live rig reported contact on that foot.
    """
    from scipy.ndimage import map_coordinates
    folder=ROOT/'.work/cards'/('water' if water else 'soles')
    mask=np.fromfile(OUT,'u1',H*W*4).reshape(H,W,4)
    for pace in range(1 if water else 2):
        path=json.loads((folder/('step%d.json'%pace)).read_text())
        pitch=640
        sheet=np.zeros((pitch*2,pitch*14,3),'u1')
        a,b=path['axis']
        for i,(_,x,y,scale,sign,h,k,_,strength) in enumerate(path['steps']):
            u,v=a*x+b*y,b*x-a*y-path['offset']
            at=round((u+7.)*pitch)
            up=round((v+.625)*pitch)
            r=round(.25*pitch)
            assert r<=at<=sheet.shape[1]-r and r<=up<=sheet.shape[0]-r and i<20
            t,s=np.mgrid[up-r:up+r,at-r:at+r]
            s=(s+.5)/pitch-7.-u
            t=(t+.5)/pitch-.625-v
            dx,dz=a*s+b*t,b*s-a*t
            sx=(dx*h+dz*k)*sign/(scale*SCALE)+W*.5-.5
            sy=(dz*h-dx*k)/(scale*SCALE)+H*.5-.5
            patch=sheet[up-r:up+r,at-r:at+r]
            # The margin rectangles of shorter strides may overlap. Only
            # visible relief needs a unique arrival time in the sheet.
            relief=np.stack([map_coordinates(mask[:,:,c],[sy,sx],order=1) for c in range(2)],axis=2)
            keep=np.max(patch[:,:,:2],axis=2)>0
            assert not np.any(keep & (np.max(relief,axis=2)>0)),(pace,i)
            patch[~keep,:2]=relief[~keep]
            patch[~keep,2]=np.uint8(round((20-i)*255./20.))
        Image.fromarray(sheet[::-1]).save(folder/('relief%d.png'%pace))
        print('Projected',len(path['steps']),'contacts',sheet.shape)


if __name__=='__main__':
    if '--poses' in sys.argv: poses('--pool' in sys.argv)
    elif '--sheets' in sys.argv: sheets('--pool' in sys.argv)
    else: main()
