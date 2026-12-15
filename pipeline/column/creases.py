"""[FICTIONAL] Author deformed sheet, rolled edges and flaking paint for vehicles.
Coordinates are in an artistic patch, shared by vertex and fragment lookup.
No simulation input, measured material property or source photograph is embedded.
Run with python -B pipeline/column/creases.py, then run panels.gd -- pack.
"""
from pathlib import Path
import cv2 as cv
import numpy as np

WORK=Path(__file__).resolve().parents[2]/'.work/panels42'
SIZE=512
Y,X=(np.indices((SIZE,SIZE),dtype='f')+.5)/SIZE-.5

def ease(lo,hi,x):
    v=np.clip((x-lo)/(hi-lo),0,1)
    return v*v*(3.-2.*v)

def bell(q):
    return np.exp(-q*q)

def paint(k):
    rng=np.random.default_rng(221387+k*631)
    def noise(n,w=1.):
        return cv.resize(rng.standard_normal((n,int(n*w)),dtype='f'),
                         (SIZE,SIZE),interpolation=cv.INTER_CUBIC)
    def field():
        return noise(7)*.49+noise(15)*.24+noise(32)*.16+noise(70)*.095+noise(158)*.056+noise(370)*.04
    def point(a,b):
        return rng.uniform(a,b)
    # The main fold arcs over one shoulder. Shorter pinches branch from it.
    # Project on a rotated chart. Outside the chart both displacement and its
    # derivative are zero, so neither the silhouette nor the BRDF has a decal rim.
    th=point(-1.27,1.27)
    sx=point(.27,.367)
    sy=point(.163,.292)
    u=X*np.cos(th)+Y*np.sin(th)
    v=Y*np.cos(th)-X*np.sin(th)
    if k in (4,9,11,15):
        sx*=1.09
        sy*=.78
    shear=point(-.31,.31)
    bend=point(-.78,.78)
    d=u/sx
    r=v/sy+shear*d*d+v*noise(8)*.13
    broad=noise(8)
    crease=d+bend*r*r*.14
    seal=(1.-ease(.36,.489,np.maximum(abs(X),abs(Y))))
    rim=1.-ease(.27,.506,np.hypot(X,Y))
    footprint=np.hypot(crease,r)+.033*broad
    trough=bell(footprint*1.29)
    h=-point(.101,.156)*trough
    h+=point(.012,.027)*bell((footprint-1.04)/.255)*(.72+.5*np.tanh(.42*broad+d-r))
    h-=point(.008,.019)*bell(d*2.48-r*.6)*bell(r*.9)
    # A pressed ridge is sharp on one face and falls away over a wider area
    # on the other. Each branch has a different runout and a rounded tip.
    strain=np.zeros_like(X)
    for j in range(rng.integers(4,8)):
        phi=th+(point(-.13,.13) if j==0 else point(-1.7,1.7))
        start,end=point(-.066,.066),point(-.11,.11)
        a=X*np.cos(phi)+Y*np.sin(phi)-start
        b=Y*np.cos(phi)-X*np.sin(phi)-end
        if j==0: b+=end*.76
        w=point(.023,.064)
        arc=b+point(-1.4,1.4)*a*a+.006*noise(12)*np.abs(a)
        length=point(.108,.275) if j else .293
        cover=bell((a/length)**2)
        fold=arc/w
        sharp=bell(np.sqrt(fold*fold+.004)*1.08)
        lip=bell((fold-point(.81,1.73))/1.3)
        amp=point(.010,.028) if j else point(.019,.037)
        h+=amp*(.57*lip-sharp)*cover
        strain+=amp*34*(bell(fold*2.5)+.47*lip)*cover
    if k>7:
        # A glancing wrinkle can shear the skin and expose parallel fine
        # scrapes on the high shoulder while the bottom stays painted.
        t=(v+.42*u*u+.022*np.sin(7*d))/.049
        tail=bell((d*.82)**2)
        h+=tail*(.024*bell(t+1.1)-.029*bell((t-.28)*1.34))
        strain+=.63*tail*bell((t+.94)*1.42)
    h+=.0018*noise(14)*ease(.18,.86,footprint)*bell(footprint*.78)
    h*=rim*seal
    h*=min(1.,.165/max(.001,-h.min()))
    # Fine, interconnected islands peel back to a lighter undercoat. Expose
    # a second finish only at their centres. Keep narrow paint bridges.
    texture=field()
    fine=noise(151)*.17+noise(401)*.095
    stain=.52*trough+.22*bell(footprint-1.13)+.31*np.minimum(1.3,strain)
    stain+=.088*texture+.108*noise(13)+.073*noise(39)+.075*fine
    stain+=.038*noise(86)+.015*noise(212)+.012*noise(450)
    stain+=.09*ease(-.22,.11,v)*bell(d*1.47)*bell(r*1.13)
    if k in (1,4,8,10,12,15):
        stain-=.238*trough+.11
        stain+=.26*bell((r-.42)*2.61)*bell(d*.86)
        stain+=.137*bell((r+.38)*3.31)*bell(d*1.21)
    if k in (3,7,9,14):
        stain+=.107*noise(26)-.074
    stain=stain*seal*rim
    # Scrapes follow interrupted paths. Their tips taper off rather than
    # ending in a line at constant opacity. Paint flecks detach along them.
    scoring=np.zeros_like(X)
    for _ in range(rng.integers(4,10)):
        length=point(.078,.255)
        dx=u-point(-.175,.175)
        line=v+dx*point(-.21,.21)+dx*dx*point(-.36,.36)-point(-.188,.185)
        wav=point(.00056,.0031)
        strength=point(.46,1.)*bell((dx/length)**2)*ease(-.48,.312,noise(16,.47)+.35)
        strokes=bell((line+.0038*texture)/wav)*strength*(.64+.36*ease(-.18,.22,noise(38)))
        scoring=np.maximum(scoring,strokes*seal*rim)
    border=ease(.655,.714,stain)
    bright=ease(.759,.854,stain+.063*noise(42)+.043*texture)
    pore=.76+.24*ease(-.36,.38,noise(29,.56)+fine)
    mask=(.20*ease(.45,.76,stain)+border*(.34+.46*bright))*pore
    paint=np.maximum(mask,scoring)
    # Derivatives of the smooth crush are combined with the curled edge of
    # the remaining paint. The curls are subpixel at normal play distance.
    lip=cv.GaussianBlur(border,(0,0),2.8)
    flake=.00108*bell((lip-.263)/.174)-.00068*border-.00074*scoring
    micro=cv.GaussianBlur(flake,(0,0),.8)
    micro+=.00012*noise(187)*border
    gy,gx=np.gradient(h+micro)
    gx*=SIZE
    gy*=SIZE
    # Neutral neighbours remain exactly 128 in the filtered texture. Store
    # derivatives in signed chart units, ready to be rotated into local space.
    result=np.dstack([128+744*h,128+72*gx,128+72*gy,255*paint])
    return np.clip(np.rint(result),0,255).astype('uint8')

def bake():
    cv.setNumThreads(1)
    WORK.mkdir(parents=True,exist_ok=True)
    for k in range(16):
        a=paint(k)
        assert cv.imwrite(str(WORK/f'fold{k:02d}.png'),a[:,:,[2,1,0,3]])
        print(k, a[:,:,0].min(),a[:,:,0].max(),round(np.mean(a[:,:,3]>.48*255),4),
              np.sum(a[:,:,1:3]==0),np.sum(a[:,:,1:3]==255))

if __name__=='__main__':
    bake()
