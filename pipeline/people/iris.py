"""[FICTIONAL] Twenty iris and conjunctiva charts, generated from strokes.

The upper 384 rows in each patch describe a 13 mm square. Channels
are relative intensity and warm pigment. The next 192 rows cover the
wider eye surface. They carry variation in tone and branching vessels.
"""
from pathlib import Path
import argparse
import cv2
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from rig import OUT, smooth


SIZE=384
SIDE=13.


def field(rng,shape,blur=1.,mode='reflect'):
    base=gaussian_filter(rng.standard_normal(shape,dtype='f'),blur,mode=mode)
    return base/base.std()


def iris(index,rng):
    y,x=(np.mgrid[:SIZE,:SIZE]+.5-SIZE*.5)*np.float32(SIDE/SIZE)
    base=np.hypot(x,y)
    angle=np.arctan2(y,x)
    # Trabeculae change direction a little across the collar. Continue
    # over the angular seam and interrupt the fibres with irregular crypts.
    r=base+field(rng,x.shape,7.)*.036
    a=angle+.024*np.sin(6.*angle+index+1.81*r)+.007*field(rng,x.shape,8.)
    def rays(sectors,rows=9):
        strip=field(rng,(rows,sectors),1.,'wrap')
        return map_coordinates(strip,[(r/9.)*rows,(a/(2.*np.pi))*sectors],
                               order=1,mode='grid-wrap')
    bundle=rays(103,9)
    spine=rays(413,11)
    bristles=rays(527,22)
    dots=field(rng,x.shape,.88)
    bands=field(rng,x.shape,2.74)
    channel=.67*rays(130,18)+.69*rays(311,23)+.23*bands
    ring=3.09+.15*np.sin(index*1.81)+.213*rays(85,1)+.075*rays(263,1)
    cut=smooth((r-ring+.22)/.46)
    collar=np.exp(-((r-ring)/.103)**2)*(.57+.43*smooth(channel))
    reach=smooth((base-2.14)/.69)*smooth((5.17-base)/.856)
    pockets=smooth((channel-.88)/1.38)*reach
    spring=smooth((.1-channel)/1.68)*reach
    wisps=.38*bristles+.426*spine+.251*channel+.31*bundle
    light=.428+.078*cut+.082*reach+.192*wisps+.028*dots+.022*bands
    light*=1.-.857*pockets
    light+=.143*collar+.086*spring
    # Thin interrupted outer contraction furrows and a darker edge.
    furrow=np.sin(24.*r+.76*spine+.32*bundle+index)
    light-=.091*smooth((furrow-.25)/.64)*smooth((base-4.22)/.56)*smooth(.381+.61*bundle)
    light*=.254+.746*smooth((5.69-base+.062*bands)/.986)
    light*=.591+.409*smooth((base-1.86)/.65)
    dye=.49+.267*np.sin(1.761*index)
    warm=.21+.093*bundle+.103*spine+.641*collar+.152*reach
    warm+=.638*(1.-cut)*dye-.091*furrow
    warm*=.583+.417*dye
    return np.stack((light,warm),axis=2)


def surface(index,rng):
    shape=(192,384)
    value=np.zeros(shape,np.uint8)
    # A few tapering trees run from the corners into the white. Forks
    # arise on the parent curve. Widths vary independently of opacity.
    def draw(origin,heading,reach,strength,depth):
        step=max(6,int(reach/2.5))
        path=[np.asarray(origin)]
        slope=heading
        for k in range(step):
            slope+=.231*(heading-slope)+rng.normal(0.,.173)
            end=path[-1]+np.array((np.cos(slope),np.sin(slope)))*reach/step
            width=int(strength*(1.-.731*k/step))
            cv2.line(value,tuple(np.rint(path[-1]*16).astype('i')),
                     tuple(np.rint(end*16).astype('i')),width,1,cv2.LINE_AA,4)
            if depth and k/step>.21 and k/step<.87 and rng.random()<.098:
                draw(end,slope+rng.choice([-1,1])*rng.uniform(.31,.943),
                     rng.uniform(.193,.472)*reach,width*.793,depth-1)
            path.append(end)
    for side in [-1,1]:
        for j in range(27):
            y=rng.uniform(21.,173.)
            heading=(np.pi if side>0 else .0)+side*.0067*(y-96.)
            pos=[192.+side*rng.uniform(148.,183.),y]
            draw(pos,heading,rng.uniform(51.,134.),rng.uniform(106.,255.),2)
    y,x=np.mgrid[:192,:384]-np.array([96,192])[:,None,None]
    edge=smooth((np.hypot(x,y)-70.)/42.)
    rays=value.astype('f')/255.
    vessel=np.clip(.866*rays+.647*gaussian_filter(rays,1.84),0.,1.)*edge
    white=.537+.039*field(rng,shape,3.)+.026*field(rng,shape,1.)
    white+=.041*field(rng,shape,11.)-.227*gaussian_filter(vessel,4.62)
    return np.stack((white,vessel),axis=2)


def build(folder):
    folder.mkdir(parents=True,exist_ok=True)
    cv2.setNumThreads(1)
    fields=[]
    for index in range(20):
        rng=np.random.default_rng(370120+index)
        tile=np.vstack((iris(index,rng),surface(index,rng)))
        fields.append(np.uint8(np.clip(np.rint(tile*255.),0.,255.)))
    atlas=np.stack(fields).reshape(4,5,576,384,2).transpose(0,2,1,3,4).reshape(2304,1920,2)
    (folder/'irides.bin').write_bytes(atlas.tobytes())
    print('irides',atlas.shape,atlas.mean(),atlas.std())


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out',type=Path,default=OUT)
    build(parser.parse_args().out)
