# [FICTIONAL] Building dimensions, staging, foliage and lighting are artistic choices.
"""Offline surface data and window parallax cards. Run before pack.gd -- finishes.
Uses the same local CC0 scans as plates.py. All channels are stored as data;
colour cards are premultiplied in linear light and square-root encoded for BC7.
"""
from math import sin, cos
from random import Random
import cv2
import numpy as np
from PIL import Image, ImageDraw
from fabric import OUT
from plates import RAW, KEYS, N

PLATES = OUT.parent/'plates'


def emit(layer, data):
    Image.fromarray(np.uint8(np.clip(data*255+.5,0,255))).save(PLATES/f'finishes{layer}.png',compress_level=1)


def scan(i, channel='diff'):
    key = KEYS[i]
    path = RAW/f'{key}_{channel}_1k.{"png" if i<9 else "jpg"}'
    return np.asarray(Image.open(path).convert('RGB'),np.float32)/255.


def range01(a, q=.015):
    lo,hi = np.quantile(a,(q,1.-q))
    return np.clip((a-lo)/(hi-lo),0.,1.)


def height(i):
    # Integrate the measured tangent slopes over a periodic domain. Remove very
    # broad scanner drift while keeping the raised clay crowns and mortar beds.
    nx,ny,nz = np.moveaxis(scan(i,'nor_dx')*2.-1.,-1,0)
    scale = -1./np.maximum(.28,nz)
    f = 2j*pi*np.fft.fftfreq(N)
    fx,fy = f[None,:],f[:,None]
    div = fx*np.fft.fft2(nx*scale)+fy*np.fft.fft2(ny*scale)
    z = np.fft.ifft2(div/(fx*fx+fy*fy-.0017)).real
    return range01(z)


def noise(rng, w, h):
    # A periodic bicubic lattice so arbitrary wall and roof runs join cleanly.
    s = rng.standard_normal((h,w),dtype=np.float32)
    uv = np.indices((N,N),dtype=np.float32)
    return cv2.remap(s,uv[1]*(w/N),uv[0]*(h/N),cv2.INTER_CUBIC,borderMode=cv2.BORDER_WRAP)


def mineral(rng):
    plaster = range01(scan(1).mean(axis=2))
    dirt = range01(scan(7).mean(axis=2))
    corrode = range01(scan(3)[:,:,0]-scan(3)[:,:,1])
    # A low-frequency patina, streaks, fine spall, and the rust/lichen front.
    stains = noise(rng,6,7)+.43*noise(rng,17,19)+.19*noise(rng,39,34)
    runs = noise(rng,48,4)+.51*noise(rng,131,11)+.3*noise(rng,257,23)
    broken = noise(rng,35,37)+.47*noise(rng,91,77)+.19*noise(rng,182,161)
    emit(0,np.dstack((range01(stains+1.16*plaster),range01(runs+plaster),
                      range01(.65*broken+2*dirt),range01(.5*stains+.43*broken+dirt+1.4*corrode))))
    emit(1,np.dstack([height(i) for i in (0,2,9,3)]))


def glazing(rng):
    # Water beads include hanging drops and the thin trails left as they join.
    field = np.zeros((N,N),np.float32)
    for i in range(7300):
        x,y = rng.integers(8,N-8,2)
        r = max(1,int(1.+rng.exponential(.81)))
        if r>3:
            length = int(17.+rng.exponential(53))
            cv2.line(field,(x,y),(x+int(rng.integers(-3,4)),y-length),.13,2)
        cv2.ellipse(field,(x,y),(min(5,r),min(7,round(r*1.4))),0,0,360,min(1,r*.26),-1)
    field = cv2.GaussianBlur(field,(7,7),.91)
    dy,dx = np.gradient(field)
    wipe = .4*noise(rng,11,7)+.6*noise(rng,34,7)+.24*noise(rng,123,46)
    dust = range01(scan(1).mean(axis=2)+.085*wipe)
    emit(2,np.dstack((.5-dx*1.84,.5-dy*1.84,dust,field)))
    # Stop above the pavement, people, traffic and signs. Keep the entire
    # azimuth: adjoining panes must reflect the same skyline as the eye moves.
    pano = Image.open(RAW/'urban_street_03.jpg').crop((0,800,8192,1920))
    pano = np.asarray(pano.resize((N,N),Image.Resampling.LANCZOS),np.float32)/255.
    emit(3,pano)


def fabrics(rng):
    # A gathered pair, Venetian slats with pull cords, an almost drawn linen
    # curtain, and a woven roller blind. Card extends beyond the glazing line.
    out = np.zeros((N,N,4),np.float32)
    y,x = np.mgrid[:512,:512].astype(np.float32)/512
    for k in range(4):
        dust = rng.normal(0,.027,x.shape)
        if k in (0,2):
            bend = np.sin(y*3.17-.19)
            p = x+.015*bend*np.sin(x*12.)+.003*np.sin(x*39+y*3.)
            fold = p*(114 if k==0 else 93)-y*.87+np.sin(x*13.)
            opening = (.19+.097*bend) if not k else (.041+.027*bend)
            alpha = np.abs(p-.503-.021*np.sin(y*3.9))>opening
            tone = .697+.186*np.cos(fold)+.061*np.sin(2*fold)-.081*np.cos(fold*.38)
            tone *= 1.-np.maximum(0.,.19-y)*1.7
            tone *= 1.-.24*np.exp(-np.square((np.abs(p-.5)-opening-.009)*110))
            tint = (.89,.82,.685) if not k else (.69,.761,.778)
        elif k==1:
            hem = .59+x*.022
            v = (y-x*.022)*38
            slat = np.mod(v,1.)
            alpha = ((slat<.827)&(y<hem)) | (np.abs(y-hem)<.009)
            tone = .47+slat*.38
            for u in (.219,.753,.766):
                line = np.abs(x-u-.0016*np.sin(y*17.))<.0023
                tone = np.where(line,.36,tone)
                alpha |= line & (y<(.813 if u>.7 else hem))
            tint = (.93,.89,.811)
        else:
            hem = .394+.014*np.sin(x*3.4)
            alpha = y<hem
            tone = .861-.25*y-.14*np.exp(-np.square((y-hem+.008)*80))
            tone += .024*np.sin(x*579)*np.sin(y*588)
            tint = (.733,.651,.483)
        rgb = (tone+dust)[...,None]*tint
        r,c = k//2*512,k%2*512
        out[r:r+512,c:c+512] = np.dstack((rgb*alpha[...,None],alpha))
    emit(4,out)


class StillLife:
    """Near-field domestic and office objects viewed through the sash."""
    def __init__(self, seed):
        self.im = Image.new('RGBA',(512,512))
        self.d = ImageDraw.Draw(self.im)
        self.r = Random(seed)

    def books(self, x, y, n):
        for _ in range(n):
            w,h = self.r.randint(11,23),self.r.randint(58,97)
            tint = self.r.choice(['#574c3a','#384d50','#786240','#724134','#353935','#5b674e'])
            lean = self.r.choice([0,0,0,-9])
            self.d.polygon([(x,y),(x+w,y),(x+w+lean,y-h),(x+lean,y-h)],fill=tint)
            self.d.line((x+lean,y-h,x,y),fill='#271f1d',width=2)
            self.d.rectangle((x+4+lean,y-h+12,x+w-3+lean,y-h+22),fill='#b2a587')
            self.d.line((x+3,y-12,x+w-2,y-12),fill='#ad9976',width=2)
            x += w+1

    def lamp(self, x, y):
        self.d.ellipse((x-41,y-10,x+41,y+4),fill='#453629')
        self.d.line((x,y,x,y-132),fill='#6e5535',width=6)
        self.d.ellipse((x-14,y-43,x+14,y-9),fill='#846140')
        self.d.polygon([(x-55,y-101),(x+55,y-101),(x+34,y-174),(x-34,y-174)],fill='#edc58b')
        self.d.ellipse((x-54,y-109,x+54,y-93),fill='#ffdfa2')
        for j in range(-5,6):
            self.d.line((x+6*j,y-173,x+10*j,y-104),fill='#d8ad72')

    def herbs(self, x, y):
        for _ in range(13):
            end = x+self.r.randint(-56,56), y-self.r.randint(76,145)
            self.d.line((x,y-26,*end),fill='#48492b',width=2)
            for j in range(4):
                f = .49+j*.17
                a,b = x+(end[0]-x)*f, y-26+(end[1]-y+26)*f
                t = self.r.uniform(-2.1,2.1)
                u,v = sin(t),-cos(t)
                size = self.r.uniform(12,33)
                self.d.polygon([(a,b),(a+size*u*.55-v*6,b+size*v*.55+u*6),
                                (a+size*u,b+size*v),(a+size*u*.6+v*5,b+size*v*.6-u*5)],
                               fill=self.r.choice(['#4a5833','#364528','#162e23','#69743c','#385238']))
        self.d.polygon([(x-19,y),(x+19,y),(x+26,y-39),(x-26,y-39)],fill='#a05339')
        self.d.rectangle((x-28,y-46,x+28,y-37),fill='#ba7354')
        self.d.rectangle((x-25,y-37,x+25,y-34),fill='#613527')


def objects(rng):
    for layer in range(2):
        plate = Image.new('RGBA',(N,N))
        for k in range(4):
            card = StillLife(207+layer*31+k)
            shelf = (371,399,358,389,411,382,396,376)[layer*4+k]
            card.d.rectangle((0,shelf,512,512),fill='#44362b')
            card.d.rectangle((0,shelf+8,512,shelf+11),fill='#251d1a')
            if k==0 or k==2:
                card.herbs(329 if k==0 else 170,shelf)
            if k==1 or (layer and k!=2):
                card.lamp(352 if k==1 else 149,shelf)
            if not layer or k in (2,3):
                card.books(104 if k<2 else 302,shelf,7 if k==3 else 5)
            plate.paste(card.im,(k%2*512,k//2*512))
        a = np.asarray(plate,np.float32)/255.
        a[:,:,:3] *= rng.normal(.98,.046,(N,N,1))
        emit(5+layer,cv2.GaussianBlur(a,(5,5),.83))


if __name__=='__main__':
    PLATES.mkdir(parents=True,exist_ok=True)
    cv2.setNumThreads(2)
    rng = np.random.default_rng(77263)
    mineral(rng)
    glazing(rng)
    fabrics(rng)
    objects(rng)
