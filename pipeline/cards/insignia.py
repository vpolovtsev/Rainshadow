"""[FICTIONAL] Four original enamel field badges for the player's command bar.

Run with Python 3, Pillow, NumPy and SciPy. Each closed outline contributes
a signed distance profile, metal return and baked light. Coordinates use
a 128 unit die. No flags, insignia sheets or interface assets are inputs.
"""
from pathlib import Path
from math import sin, cos, pi
import io
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter, shift

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/desk/badges.bin'
S=4
D=128*S
EDGE=[(12,17),(64,5),(116,17),(113,61),(107,78),(96,95),(80,111),(64,122),
      (48,111),(32,95),(21,78),(15,61)]
BASE=['164474','922d22','323b4e','0f5748']
METAL=['e1e9e1','efba56','e3dfd2','f5d58d']


def polyline(points,scale=1.):
    return [tuple((np.array(v)-64)*S*scale+S*64) for v in points]


def radial(n,r1,r2=None,theta=-pi/2.,cy=55.):
    radii=[r1,r2]*n if r2 is not None else [r1]*n
    return [(64.+r*cos(theta+2*pi*i/len(radii)),cy+r*sin(theta+2*pi*i/len(radii))) for i,r in enumerate(radii)]


def die(i):
    y,x=(np.indices((D,D),np.float32)/S-64.)
    rgba=np.zeros((D,D,4),'f')
    def plate(shapes,color,scale=1.,rim=1.2,drop=1.,mirror=False,shine=True):
        img=Image.new('L',(D,D))
        draw=ImageDraw.Draw(img)
        for shape in shapes:
            draw.polygon(polyline(shape,scale),fill=255)
            if mirror: draw.polygon(polyline([(128.-a,b) for a,b in shape],scale),fill=255)
        alpha=np.array(img)>0
        d=distance_transform_edt(alpha).astype('f')/S
        height=gaussian_filter(np.minimum(d/rim,1.),.42*S)
        dy,dx=np.gradient(height)
        n=1./np.sqrt(1.+(dy*dy+dx*dx)*S*S)
        spec=np.clip(n*(.71+.44*S*dx+.58*S*dy),0,1)
        color=np.array(tuple(bytes.fromhex(color)),np.float32)
        glare=np.exp(-((.51*x+y+31.)/5.5)**2)+.4*np.exp(-((.62*x+y-20.)/8.)**2)
        lit=spec*.91+.25-y*.0029
        pixels=lit[...,None]*color
        if shine: pixels+=((.18+spec**10*.81)*glare*56.+94.*spec**14)[...,None]
        pixels*=np.minimum(1.,.5+d/(rim*1.6))[...,None]
        shadow=gaussian_filter(shift(alpha.astype('f'),(drop*S,drop*S*.6),order=1),max(.5,drop*S*.63))
        rgba[:,:,:3]*=(1.-shadow*.82)[...,None]
        rgba[alpha,:3]=pixels[alpha]
        rgba[alpha,3]=255.
    plate([EDGE],'241c1b',rim=1.7)
    plate([EDGE],'cb9b59',.967,2.4)
    plate([EDGE],'443123',.865,1.3)
    plate([EDGE],'f2d39c',.82,1.1)
    plate([EDGE],BASE[i],.777,1.76,shine=False)
    for k in range(4):
        q=26.+k*6.
        leaf=[(q,67.+k*8.),(q+5,69.+k*8.),(q+10,81.+k*8.),(q,75.+k*8.)]
        # One impression per pair of leaves at a time.
        plate([leaf],'be945b',.938,.96,mirror=True)
    if i==0:
        plate([radial(64,28.8)],'ebcf8b')
        plate([radial(64,25.5)],BASE[i],rim=.85)
        plate([radial(4,37.,9.1)],METAL[i],rim=2.4,drop=2.)
        dark=[]
        for k in range(4):
            angle=k*pi/2.
            dark.append([(64.+a*cos(angle)-b*sin(angle),55.+a*sin(angle)+b*cos(angle))
                         for a,b in [(0.,0.),(6.,-6.),(0.,-31.)]])
        plate(dark,'4a81a2',rim=.59,drop=0.)
    elif i==1:
        plate([radial(5,34.,14.5)],'de963e',rim=3.5,drop=2.)
        plate([radial(5,29.,12.45)],METAL[i],rim=3.)
        plate([radial(5,4.7,2.3,cy=92.),*[[ (x+a,y) for x,y in radial(5,5.9,2.8,cy=29.)] for a in [-26.,26.]]],METAL[i],rim=.65)
    elif i==2:
        wing=[(28.,34.),(50.,40.),(59.,51.),(59.,65.),(42.,58.),(35.,51.),(48.,54.),(30.,44.)]
        plate([wing],METAL[i],rim=1.59,mirror=True,drop=2.)
        plate([[(42.,64.),(64.,74.),(86.,64.),(78.,75.),(64.,84.),(50.,75.)]],'c1513c',rim=2.)
        plate([radial(4,23.,14.,cy=48.)],'cea054',rim=2.6)
        plate([radial(5,12.,5.7,cy=48.)],'f8ebcb',rim=1.78)
    else:
        plate([radial(8,35.,21.)],METAL[i],rim=1.9,drop=2.)
        plate([radial(8,25.,15.)],BASE[i],rim=1.28)
        plate([radial(4,20.,8.4)],'edf5e6',rim=1.65)
        plate([radial(4,8.2,5.5)],'cc4f36')
    plate([[(58,98),(64,101),(70,98),(64,106)]],'dfb577',rim=.8)
    return Image.fromarray(np.clip(rgba+.5,0,255).astype('uint8')).resize((256,256),Image.Resampling.LANCZOS)


def craft(path=OUT):
    atlas=Image.new('RGBA',(1024,256))
    for i in range(4): atlas.paste(die(i),(256*i,0))
    buff=io.BytesIO()
    atlas.save(buff,format='PNG',compress_level=8)
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_bytes(buff.getvalue())
    print('Four command badges',len(buff.getvalue()),'bytes')


if __name__=='__main__':
    craft()
