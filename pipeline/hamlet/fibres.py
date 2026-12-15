# [FICTIONAL] Tileable height fields for the garden material. The rings,
# knot, straw, weave and leaf veins are original graphics.
"""Run before pack.gd -- yards. Stores XY relief, pigment and roughness."""
from pathlib import Path
import numpy as np
import cv2
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).resolve().parents[2]/'.work'/'yards'
OUT.mkdir(parents=True, exist_ok=True)
N = 1024
rng = np.random.default_rng(635016)
v,u = (np.indices((N,N),dtype='f')+.5)/N


def noise(s, t=None):
    a = gaussian_filter(rng.standard_normal((N,N),dtype='f'),(s,s if t is None else t),mode='wrap')
    return a/a.std()


def finish(i,h,c,r,g):
    x = np.roll(h,-1,axis=1)-np.roll(h,1,axis=1)
    y = np.roll(h,-1,axis=0)-np.roll(h,1,axis=0)
    image = np.stack([.5-g*x,.5-g*y,c,np.broadcast_to(r,x.shape)],axis=-1)
    data = np.uint8(np.clip(image*255+.5,0,255))
    assert cv2.imwrite(str(OUT/f'yard{i}.png'), cv2.cvtColor(data,cv2.COLOR_RGBA2BGRA))


def heart():
    dx,dy = (u-.547)*1.03,v-.487
    a = np.arctan2(dy,dx)
    radius = np.hypot(dx,dy)
    off = radius*(1+.034*np.sin(3*a+.7)+.014*np.cos(7*a))+noise(13)*.00194+noise(3)*.00045
    rings = off*44.+.263*np.sin(107.*off)+.15*np.sin(47.*off)
    grain = (.5+.5*np.sin(rings*6.283))**3.7
    hair = np.zeros_like(radius)
    for t in rng.uniform(-np.pi,np.pi,14):
        line = abs(np.sin(.5*a-.5*t+noise(37)*.011))*radius
        split = np.clip((radius-rng.uniform(.142,.412))/.055,0,1)
        hair = np.maximum(hair,np.clip(1.-line/(.0003+.0016*split),0,1)*split)
    dots = noise(.61)
    sawn = noise(.53,6.)+.68*np.sin((v+u*.126+.0022*np.sin(9*u))*726.)
    height = .45-.18*grain+.026*sawn+.024*dots-.38*hair
    finish(0,height,.573-.12*grain+.041*noise(11)+.025*sawn+.04*dots-.387*hair,.767+.04*sawn,.91)


def straw():
    a = np.zeros((N,N),dtype='f')
    # Brush in curved stems across a periodic boundary, then wrap around a
    # core in the next layer. A different colour follows each broken stem.
    buf = np.zeros((N*3,N*3),dtype='f')
    for i in range(34500):
        x,y = rng.integers(N,2*N,size=2)
        angle = rng.normal(0,.28)+(.53 if i%6==0 else 0.)
        length = rng.uniform(8.,86.)
        dx,dy = np.cos(angle)*length,np.sin(angle)*length
        w = int(rng.integers(1,4))
        value = float(rng.uniform(.18,.89))
        pts = np.int32([(x,y),(x+dx*.52,y+.5*dy+rng.normal(0,1.5)),(x+dx,y+dy)])
        cv2.polylines(buf,[pts],False,value,w)
        if i%3==0: cv2.polylines(buf,[pts+np.int32([0,1])],False,value*.66,1)
    for x in range(3):
        for y in range(3):
            a = np.maximum(a,buf[x*N:(x+1)*N,y*N:(y+1)*N])
    a = gaussian_filter(a,.55,mode='wrap')
    mat = .066*noise(7.,23.)+.04*noise(1.,5.)+.044*noise(.5)
    finish(1,a+mat,.117+.69*a+mat,.85+.03*noise(4),.57)
    x,y = (u-.5013)*1.03,v-.474
    t = np.arctan2(y,x)
    d = np.hypot(x,y)*(1.+.014*np.sin(5.*t))+.003*noise(17)
    rolled = cv2.remap(a, np.float32(N*(t/np.pi+.1)),np.float32(d*N*1.4),
                       cv2.INTER_LINEAR,borderMode=cv2.BORDER_WRAP)
    seam = (.5+.5*np.cos(d*132.+t))**9
    finish(2,rolled+mat-.21*seam,.165+.688*rolled+mat-.164*seam,.83,.61)


def cloth():
    # Alternate warp and weft over every other crossing.
    x,y = u*142+.067*noise(9),v*91+.047*noise(11)
    cel = (np.floor(x)+np.floor(y))%2.
    warp = abs(np.sin(np.pi*x))**.68
    weft = abs(np.sin(np.pi*y))**.67
    yarn = warp*(.39+.51*cel)+weft*(.9-.51*cel)
    thread = noise(.52)*.049+.031*noise(5,.7)+.018*noise(1.,11)
    finish(3,yarn+thread,.318+.216*yarn+thread+.031*noise(19),.816,.426)
    ripple = noise(1.,41.)*.033+noise(5.,32.)*.043
    band = (.5+.5*np.sin(2.*np.pi*(v*79.+.187*noise(33))))**11
    hem = (.5+.5*np.cos(2.*np.pi*(v*6.+.063*noise(23))))**81
    finish(4,ripple+.135*band+.231*hem,.5+ripple+.039*band-.043*hem,.352+.84*ripple,.74)


def vein():
    x = abs(u-.498+.0045*noise(32.))
    y = v+.012*noise(19.)
    path = np.exp(-x*x*8800.)
    rib = np.sin((y-x*.48-x*x*.21)*np.pi*10.6)**2
    side = (1.-rib)**19.*np.exp(-x*4.6)
    fields = path+.79*side+.16*noise(19)+.059*noise(4)+.036*noise(.74)
    finish(5,fields,.473+.141*fields+.072*x+.032*noise(8),.584-.11*fields,.68)


if __name__ == '__main__':
    heart()
    straw()
    cloth()
    vein()
