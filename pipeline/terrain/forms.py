"""Bake the [FICTIONAL] field deformation atlas. Source elevations from
the CC0 USGS Cinder Lake set, credited in reference/terrain/SOURCES.txt.
Only broad landform shapes are borrowed. Scale, rim, surface response,
noise, stamp footprint and transitions are art choices.
"""
from pathlib import Path
import cv2
import numpy as np
from scipy.ndimage import gaussian_filter as blur

ROOT=Path(__file__).resolve().parents[2]
REF=ROOT/'reference/terrain'
OUT=ROOT/'assets/terrain'
N=256
Y,X=np.mgrid[:N,:N].astype('f')
X=(X+.5-N*.5)/80.
Y=(Y+.5-N*.5)/80.
R=np.hypot(X,Y)


def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3.-2.*t)


def remove_plane(z):
    # Suppress isolated vegetation. Robust plane fitting on the outskirts
    # removes the original field tilt while preserving the asymmetric slopes.
    side=len(z)
    z=cv2.medianBlur(z.copy(),5).astype('d')
    y,x=np.mgrid[-1.88:1.88:complex(side),-1.88:1.88:complex(side)]
    r=np.hypot(x,y)
    annulus=(r>1.31)&(r<1.72)
    plane=np.stack([x,y,np.ones_like(x)],-1)
    for _ in range(3):
        z-=plane@np.linalg.lstsq(plane[annulus],z[annulus],rcond=None)[0]
        annulus&=np.abs(z)<.112
    mass=np.clip(-z-.12,0.,.8)**2*(r<.84)
    u,v=(x*mass).sum()/mass.sum(),(y*mass).sum()/mass.sum()
    scale=max(-np.median(z[np.hypot(x-u,y-v)<.13]),.13)
    return np.clip(z/scale,-1.15,.23),u,v


def profile(index,z):
    rng=np.random.default_rng(301947+index*4539)
    def grain(k):
        g=rng.standard_normal((k,k)).astype('f')
        field=cv2.resize(g,(N,N),interpolation=cv2.INTER_CUBIC)
        return np.clip((field-field.mean())/field.std(),-2.45,2.45)
    def directional(n):
        a=np.arctan2(Y,X)
        q=np.zeros_like(a)
        for k in range(n,n+5):
            q+=np.sin(a*k+rng.uniform(-np.pi,np.pi))*rng.uniform(.25,1.)
        return np.tanh(q/q.std())

    z,u,v=remove_plane(z)
    broad=directional(2)
    splits=directional(8)
    drift=directional(17)
    slip=grain(11)
    ridges=grain(26)
    pebbles=grain(58)
    fringe=grain(97)
    bend=.068*broad+.034*splits+.013*drift+.022*slip+.012*ridges
    radial=R*(1.-bend*smooth(.07,.73,R))
    scale=(len(z)-1)/3.76
    map_x=((1.88+u+X*(1.-bend)+.019*grain(19))*scale).astype('f')
    map_y=((1.88+v+Y*(1.-bend)+.019*grain(19))*scale).astype('f')
    base=cv2.remap(z.astype('f'),map_x,map_y,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REFLECT)
    base=blur(base,1.13)
    slope=1.-smooth(.83,1.34,radial)
    # The interior keeps the measured cross-section. Enforce a small flat
    # patch at the center to make ground queries identical to the game depth.
    measured=np.clip(base,-1.03,.16)
    interior=.81*measured-.19*(1.-smooth(.13,.98,radial))
    core=smooth(.07,.25,R)
    bowl=(core*interior-(1.-core))*slope
    shoulders=smooth(.34,.88,radial)*(1.-smooth(1.1,1.45,radial))
    # A lip ranges from a shallow slump to a raised shoulder. Parallel
    # grooves split across the rim. Breaks continue into the overturned dirt.
    crest=radial-.95-.019*slip-.011*ridges-.009*pebbles
    rise=.178+.064*directional(3)+.059*splits+.02*drift+.035*slip+.023*ridges
    ridge=rise*(1.-smooth(0.,np.clip(.278+.052*slip,.179,.378),abs(crest)))
    shoulder=(.039*ridges+.016*pebbles+.009*fringe)*shoulders
    crag=.053*np.maximum(0.,pebbles+.4*ridges+.27*fringe-.7)**1.23
    scarp=crag*smooth(.15,.78,R)*(1.-smooth(1.,1.37,radial))
    loose=blur(np.clip(ridge,-.012,.42)+shoulder+scarp,.89)
    cap=1.-smooth(1.31,1.50,R)
    height=(bowl+loose)*cap
    rough=np.clip(.34*slope+.79*shoulders+.26*loose,0.,1.38)*cap*core
    edge=radial+.038*ridges+.035*pebbles+.024*fringe-.035*drift
    cover=(1.-smooth(.77,1.39,edge))*cap
    deposit=np.clip(.23+.28*broad+.18*slip+.31*ridges+.16*fringe+.46*pebbles,0.,1.)*shoulders*cap
    # The largest clods break through the original surface. No intact sod
    # or pavement should climb to the top of a loose mound.
    cover=np.maximum(cover,np.maximum(.94*smooth(.026,.145,height),.71*deposit))
    # RGBAH stores signed deformation, exposed soil, clump response, light debris.
    tile=np.dstack((height,cover,rough,deposit))
    assert np.isfinite(tile).all() and not tile[R>=1.50].any()
    assert height[127:129,127:129].max()<=-.999
    return tile.astype('<f2')


def main():
    src=np.load(REF/'cinder.npz')
    tiles=[profile(i,src[key]) for i,key in enumerate(src.files)]
    assert len(tiles)==16
    sheet=np.vstack([np.hstack(tiles[i:i+4]) for i in range(0,16,4)])
    assert sheet.shape==(1024,1024,4)
    sheet.tofile(OUT/'forms.bin')
    # A smaller shaded-relief atlas for the field viewer. Use the average
    # slope at icon size, so individual clumps do not obscure the outline.
    icons=[]
    for tile in tiles:
        relief=cv2.resize(tile[:,:,0].astype('f'),(96,96),interpolation=cv2.INTER_AREA)
        cover=cv2.resize(tile[:,:,1].astype('f'),(96,96),interpolation=cv2.INTER_AREA)
        dz,dx=np.gradient(cv2.GaussianBlur(relief,(5,5),.87)*24.)
        glow=(.537-.55*dx-.68*dz)/np.sqrt(1.+dx*dx+dz*dz)
        brightness=.68+.57*glow+relief*.27
        ink=np.array([82.,96.,77.])+(np.array([158.,121.,82.])-np.array([82.,96.,77.]))*cover[:,:,None]
        icons.append(np.uint8(np.clip(ink*brightness[:,:,None],0.,255.)))
    guide=np.vstack([np.hstack(icons[i:i+4]) for i in range(0,16,4)])
    guide.tofile(OUT/'forms-guide.bin')
    crest=(R>.86)&(R<1.05)
    print('Baked',len(tiles),'surface profiles. Crest 5th and 95th percentile')
    print(np.round([np.percentile(z[crest,0].astype('f'),[5,95]) for z in tiles],3))
    dy,dx=np.gradient(sheet[:,:,0].astype('f')*21)
    shade=114.+129*(.39-.53*dx-.74*dy)/np.sqrt(dx**2+dy**2+1.)
    folder=ROOT/'.work/soil31'
    folder.mkdir(exist_ok=True)
    cv2.imwrite(str(folder/'guide.png'),guide[:,:,::-1])
    cv2.imwrite(str(folder/'relief.png'),np.uint8(np.clip(shade,0,255)))


if __name__=='__main__':
    main()
