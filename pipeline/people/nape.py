"""[FICTIONAL] Paint four original tapers around the neck and the ears."""
import argparse
from pathlib import Path

import cv2
import numpy as np
from scipy.ndimage import gaussian_filter
from rig import OUT, smooth


def taper(style):
    rng=np.random.default_rng(179702+style)
    size=(896,2048)
    def noise(sigma):
        f=gaussian_filter(rng.standard_normal(size,dtype='f'),sigma)
        return f/f.std()
    # Chart length 512 mm, from above the forehead down to the nape.
    y,x=np.mgrid[:896,:2048].astype('f')
    x=(x-1024.)*.25
    y=1935.-y*.25
    curl=noise((13.,7.))
    root=noise(2.3)
    a=np.abs(x)
    shape=[.89,1.,.822,.954][style]
    length=[.65,.819,.39,1.][style]
    edge=np.interp(a,[0,24,54,74,98,121,149,159,171,184,198,214,224],
                   [1757,1759,1764,1783,1842,1872,1877,1858,1834,1843,1886,1903,1934])
    # The lower hairline and both temple points taper independently.
    edge+=[1.,-3.,13.,5.][style]+np.sin(x*.16+style)*1.83+3.1*np.cos(.052*x)
    edge+=.62*curl+.38*root
    edge+=.9*np.tanh(x*.09)*style
    rise=y-edge
    gate=smooth((rise+6.)/[34.,26.,53.,21.][style])*smooth((222.-a)/21.)
    # Loose wisps thin gradually beyond the broad field of shorter hairs.
    base=.36+.113*noise((17.,2.81))+.084*root+.052*curl
    coat=np.clip(gate*shape*base,0.,.568)
    line=np.zeros(size,np.uint8)
    count=97583
    rows=rng.integers(0,size[0],count)
    cols=rng.integers(0,size[1],count)
    keep=rng.random(count)<(.139+.861*gate[rows,cols])*smooth((rise[rows,cols]+13.)/27.)
    rows,cols=rows[keep],cols[keep]
    pos=(rows,cols)
    a=x[pos]
    guide=gate[pos]
    twist=.219*np.sin(.093*a+style)+.149*curl[pos]+.179*root[pos]
    twist+=np.tanh(a/37.)*(.38*np.sin(a*.06+style)-.26*np.cos(.074*y[pos]))
    twist+=rng.normal(0.,.256,len(rows))
    reach=length*rng.uniform(.754,2.36,len(rows))*(4.+12.*guide)
    drift=np.stack([np.sin(twist),np.cos(twist)],axis=1)
    start=np.stack([cols,rows],axis=1)
    dest=start+reach[:,None]*drift
    knee=.422*start+.578*dest
    knee[:,0]+=.093*reach*np.cos(.16*a+twist)
    ink=rng.integers(142,255,len(rows))
    def write(src,mid,end,scale):
        pts=np.rint(np.stack([src,mid,end],axis=1)*16.).astype('i')
        for i,(a,b,c) in enumerate(pts):
            tone=int(ink[i]*scale)
            cv2.line(line,tuple(a),tuple(b),tone,1,cv2.LINE_AA,4)
            cv2.line(line,tuple(b),tuple(c),int(tone*.731),1,cv2.LINE_AA,4)
    write(start,knee,dest,1.)
    fibre=line.astype('f')/255.
    hair=.83*fibre+.523*gaussian_filter(fibre,1.59)
    coat=coat+hair*shape
    return np.uint8(np.clip(coat*255.,.0,255.))


def build(folder):
    cv2.setNumThreads(1)
    folder.mkdir(parents=True,exist_ok=True)
    texture=np.vstack([taper(style) for style in range(4)])
    (folder/'nape.bin').write_bytes(texture.tobytes())
    print(texture.shape,texture.mean(),texture.std())


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out',type=Path,default=OUT)
    build(parser.parse_args().out)
