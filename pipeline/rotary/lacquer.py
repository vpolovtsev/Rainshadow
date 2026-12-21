"""[FICTIONAL] Panel joins, paint and weather on the helicopter charts."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import numpy as np
import cv2
from airframes import ROOT, TINT, FLEET
from rake import WIDTH, HEIGHT, LONG, CHARTS, INSET

COLOUR={'apache':(73,77,71),'storm':(68,84,92),'hind':(87,94,79),'cobra':(83,87,75)}


def u8(field):
    return np.clip(field+.5,0.,255.).astype('uint8')


def cloud(rng,sx,sy,w,h):
    return cv2.resize(rng.standard_normal((sy,sx),dtype='f'),(w,h),interpolation=cv2.INTER_CUBIC)


def glazing(name):
    return glass_film(FLEET.index(name)+84291,COLOUR[name])


def glass_film(seed,colour):
    rng=np.random.default_rng(seed)
    w,h=1024,512
    stains=cloud(rng,7,5,w,h)*.45+cloud(rng,17,12,w,h)*.33
    haze=cloud(rng,58,31,w,h)*.22
    fog=stains+haze+cloud(rng,w,h,w,h)*.17
    wet=np.zeros((h,w),'f')
    dust=np.zeros_like(wet)
    for _ in range(6800):
        x,y=rng.integers(0,(w,h))
        r=rng.random()**5
        cv2.ellipse(wet,(x,y),(1,1+int(2.7*r)),0.,0.,360.,float(rng.uniform(.24,.96)),-1)
        if r>.79:
            cv2.line(wet,(x,y),(x-int(rng.uniform(-1,1)),y-int(rng.uniform(3,26))),.28,1)
        if rng.random()<.37:
            cv2.circle(dust,(x,y),int(rng.random()**5*2.1),float(rng.uniform(.2,.78)),-1)
    dust=cv2.GaussianBlur(dust,(5,5),.74)
    rain=cv2.GaussianBlur(wet,(3,3),.665)
    tint=u8(np.array(colour)+(fog*5.+dust*66.)[...,None])
    orm=u8(np.stack((255.-rain*185.,44.+fog*9.+dust*101.,11.+fog*2.),axis=-1))
    return Image.fromarray(tint),None,Image.fromarray(orm)


class Samples:
    def __init__(self):
        # Existing CC0 scan samples and a small unmarked area of an
        # aircraft wing, retained with the source project photographs.
        # Use the high frequencies of the finish, never its source colour.
        self.data=[]
        for d,p in (('column/coats','green_metal_rust'),('loss/materials','metal_plate_02')):
            for channel in ('diff','rough'):
                tile=np.asarray(Image.open(ROOT/'reference'/d/f'{p}_{channel}_2k.jpg').convert('L'),'f')
                delta=tile-cv2.GaussianBlur(tile,(0,0),5.65)
                self.data.append(np.clip(delta/max(np.std(delta),.1),-4.3,4.3))
        with Image.open(ROOT/'reference/flight/photos/falcon-0.jpg') as f:
            tile=np.asarray(f.crop((2560,1390,2850,1538)).convert('L'),'f')
        delta=tile-cv2.GaussianBlur(tile,(0,0),9.)
        self.wing=np.clip(delta/max(np.std(delta),.1),-3.4,3.4)

    def weather(self,rng,w,h):
        u,v=rng.integers(0,2048,2)
        def tile(i):
            yy=(np.arange(h)+v)%2048
            xx=(np.arange(w)+u)%2048
            return self.data[i][yy[:,None],xx]
        grain=np.zeros((h,w),'f')
        for i in range(0,h,120):
            for j in range(0,w,240):
                a,b=rng.integers(0,(21,38))
                dst=grain[i:i+120,j:j+240]
                dst[:]=np.flip(self.wing[a:a+dst.shape[0],b:b+dst.shape[1]],rng.integers(2))
        return tile(0)*.649+tile(2)*.413+grain*.628,tile(1)*.43+tile(3)*.66


def damage(rng,w,h):
    # Small runnels descend from bolt rows. Air erosion is parallel to
    # the long sheet. Keep the deeper scratches scarce at this resolution.
    gouge=np.zeros((h,w),'uint8')
    wash=np.zeros_like(gouge)
    for i in range(w*h//2858):
        x,y=rng.integers(0,(w,h))
        long=int(1+rng.random()**3*59)
        angle=rng.uniform(-.735,.735)
        c=int(rng.uniform(24,193))
        cv2.line(gouge,(x,y),(x+long,y+int(long*angle)),c,1,cv2.LINE_AA)
        if i%8==0:
            cv2.line(gouge,(x+3,y+3),(x+long,y+3+int(long*angle)),c,1,cv2.LINE_AA)
        if i%4==0:
            length=int(rng.uniform(21,132))
            cv2.line(wash,(x,y),(x+int(rng.uniform(-7,7)),y+length),
                     int(rng.uniform(60,134)),int(rng.uniform(2,11)),cv2.LINE_AA)
    return gouge.astype('f')/255.,cv2.GaussianBlur(wash.astype('f'),(13,19),3.9)/255.


def shape(paint,w,h,rng):
    from pigment import smooth
    bolts=paint.heads.astype('f')/255.
    seams=paint.lines.astype('f')/255.
    panels=paint.pads.astype('f')/255.
    vents=paint.vents.astype('f')/255.
    rims=cv2.GaussianBlur(seams,(9,9),1.63)
    dents=cv2.GaussianBlur(bolts,(9,9),1.89)
    cavern=seams*.88+bolts*.164+dents*.93+1.181*vents
    grime=cv2.GaussianBlur(cavern,(21,21),4.71)
    grime=cv2.GaussianBlur(grime,(17,17),2.73)
    margin=np.clip(1.783*rims-1.035*seams,.0,.91)
    relief=panels*.099-seams*.46+rims*.286+bolts*.386-dents*.512-vents*.669
    return np.clip(cavern,0.,1.),grime,panels,margin,relief,bolts


def finish(name,index,guide,sample,tone,rng,w,h):
    from pigment import mix, smooth
    from seams import Sheet
    from markings import side
    x,y,z,distance=guide.grid(index,w,h)
    pigment,grain=tone.coat(x,y,z,index)
    soot=tone.carbon(x,y,z)
    split=Sheet(name,index,w,h,rng)
    if index<2:
        split.side()
    elif index<4:
        split.plan()
    else:
        split.ends()
    cavity,oil,panels,rims,elevation,heads=shape(split,w,h,rng)
    del split
    abrasion,deposit=sample.weather(rng,w,h)
    cuts,wash=damage(rng,w,h)
    haze=cloud(rng,w//126,h//97,w,h)*.49+cloud(rng,w//36,h//47,w,h)*.292
    tint=cloud(rng,w//9,h//73,w,h)*.194
    fade=cloud(rng,w//109,h//17,w,h)*.317
    wide=grain*.53+haze+tint+fade
    pigment+=(wide*3.31+abrasion*3.37+deposit*1.575+panels*7.02)[...,None]
    if index<2:
        signs=side(name,index,w,h)
        mask=signs[:,:,3].astype('f')/255.
        mix(pigment,mask*np.clip(.856+abrasion*.065+wide*.041,.39,.947),signs[:,:,:3])
    # Dust gathers under the belly and around service access. Small
    # downward washes start near heads and the recessed edges of the sheet.
    upper=smooth(y,-.37,1.22)
    dust=(.16+.84*smooth(y,-.366,-1.416))*(.123+.052*haze+.016*deposit)
    stripped=smooth(abrasion*.335+wide*.195+deposit*.111+rims*2.+heads*.461+cuts*1.72,
                    .96,1.69)
    chipped=np.clip(stripped*.482+rims*.165+cuts*.547,.0,.837)
    mix(pigment,dust.clip(0.,.249),[162,141,111])
    soil=np.maximum(0.,cavity*.584+1.208*oil+wash*.413)
    pigment*=1.+(.038*upper-.38*soil-.064*wash)[...,None]
    mix(pigment,np.clip(soot*(.417+.044*wide+.018*deposit),0.,.63),[51,46,41])
    mix(pigment,chipped,[155,151,137])
    pigment+=(heads*21.49+rims*9.05+cuts*14.31)[...,None]
    rough=161.+wide*6.44+deposit*9.62+abrasion*2.73+panels*4.77+wash*22.-soot*27.
    metal=10.+6.*haze+9.74*rims
    rough+=oil*28.+heads*24.-chipped*70.
    metal+=chipped*161.+cuts*39.
    ao=253.-np.clip(139.*cavity+193.*oil,0.,191.)+heads*53.
    response=u8(np.stack((ao,rough.clip(55.,237.),metal),axis=2))
    # Normal response is fitted to the chart density. Preserve contact
    # shading at the lip and reduce high-frequency noise to avoid sparkle.
    micro=elevation+wide*.061+abrasion*.017+deposit*.009-cuts*.211-.074*stripped
    micro=cv2.GaussianBlur(micro,(3,3),.519)
    dy,dx=np.gradient(micro)
    dx*=1.198 if index<2 else 1.
    dy*=.839 if index<2 else .69
    n=np.stack((-dx,dy,np.ones_like(dx)),axis=2)
    n*=127.5/np.sqrt(np.sum(n*n,axis=2,keepdims=True))
    return u8(pigment),u8(n+127.5),response


def skin(name,sheet):
    from pigment import Lacquer
    from projections import Guide
    sample=Samples()
    guide=Guide(name,sheet.parts)
    tone=Lacquer(name)
    pages=[np.empty((HEIGHT,WIDTH,3),'uint8') for i in range(3)]
    for i,(x0,y0,x1,y1) in enumerate(CHARTS):
        seed=np.random.default_rng(28549+i*21+FLEET.index(name))
        values=finish(name,i,guide,sample,tone,seed,x1-x0,y1-y0)
        for page,data in zip(pages,values):
            page[y0:y1,x0:x1]=data
    return [Image.fromarray(page) for page in pages]
