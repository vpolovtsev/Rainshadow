"""[FICTIONAL] Generate a wraparound linear relief chart for the mould.
The field stores two slopes, cavity and surface wear. The letter outlines
use the same open font as the interface. No photograph is part of the map.
"""
from pathlib import Path
import numpy as np
import cv2 as cv
from PIL import Image, ImageFont, ImageDraw

ROOT=Path(__file__).resolve().parents[2]
W,H=4096,512
WORK=ROOT/'.work/wheels74'


def marks():
    mask=Image.new('L',(W,H))
    pen=ImageDraw.Draw(mask)
    def words(u,r,value,pt,spacing=1,cut=False):
        font=ImageFont.truetype(str(ROOT/'ui/sans.ttf'),pt)
        widths=[font.getlength(c) for c in value]
        x=u*W-(sum(widths)+(len(value)-1)*spacing)/2
        y=H*(.956-r)/.438
        for c,span in zip(value,widths):
            pen.text((x,y),c,fill=56 if cut else 255,font=font,anchor='lm',
                     stroke_width=2 if cut else (1 if pt>=30 else 0),stroke_fill=255)
            x+=span+spacing
    words(.508,.757,'RIDGE',102,11,True)
    words(.592,.756,'A/T',68,4)
    words(.248,.756,'ALL   TERRAIN',76,4,True)
    words(.248,.698,'SERIES  7    •    RADIAL',22,2)
    words(.783,.756,'C O R D    /    R  7',46,2)
    words(.782,.714,'H 3 6    2 4 0 7     •     G 8 1',24,1)
    words(.082,.753,'34   •   91',35)
    words(.919,.746,'R 7',36,5)
    words(.342,.716,'RS   3 7 4 5',26,2)
    words(.41,.723,'A    0 8 9',21,2)
    for i in (.092,.762,.878):
        x=i*W
        pen.rounded_rectangle((x-68,305,x+68,317),4,outline=203,width=3)
        for j in range(14):
            pen.line((x-59+j*9,305,x-59+j*9,317),fill=245,width=2)
    # Short moulding arrows and the serrations at the end of each panel.
    for i in range(8):
        c=int(W*(i+.718)/8.)
        for k in (-1,1):
            pen.line((c+k*7,115,c,102,c-k*7,115),fill=195,width=2)
    for x,d in ((586,1),(647,1),(1316,-1),(2660,1),(2724,1),(3560,-1)):
        pen.polygon([(x,180),(x+17,180),(x+54*d,248),(x+38*d,248)],fill=203)
    return np.asarray(mask,dtype='f')/255.


def field():
    rng=np.random.default_rng(22197)
    def rough(nx,ny):
        s=rng.standard_normal((ny,nx),dtype='f')
        s[:,-1]=s[:,0]
        return cv.resize(s,(W,H),interpolation=cv.INTER_CUBIC)
    def band(q):
        return np.exp(-q*q)
    def smooth(d,i):
        return cv.GaussianBlur(d,(0,0),i)
    def repeat(a):
        return a-np.floor(a+.5)
    u=(np.arange(W,dtype='f')[None,:]+.5)/W
    r=.956-.438*(np.arange(H,dtype='f')[:,None]+.5)/H
    raw=marks()
    wear=rough(39,5)*.155+rough(82,16)*.112+rough(213,33)*.068
    grit=rough(512,70)*.1+rough(1274,182)*.064+rough(W,H)*.058
    # Several fine raised concentric lines. A scratch can cross both
    # the type and the transition between the bead and outer shoulder.
    profile=smooth(raw,.96)*1.81
    for line,spread,gain in ((.579,.0021,.7),(.59,.0032,1.),(.671,.0028,.62),
                              (.825,.0036,.67),(.854,.0026,1.3),(.864,.0018,1.),
                              (.883,.0032,1.6),(.893,.0019,.81)):
        profile+=band((r-line)/spread)*gain
    section=np.logical_or.reduce([abs(repeat(u-offset))<size for offset,size in [
        (.021,.027),(.14,.018),(.366,.019),(.65,.017),(.708,.015),(.862,.013),(.96,.013)]])
    hatch=band(repeat(u*643.+13.68*r)*7.5)*band(((r-.752)/.075)**4)
    profile+=hatch*section*.68+band((r-.655)/.007)*hatch*.23
    profile+=band(repeat(u*8.-.119)*152.)*.39
    scratch=np.zeros((H,W),dtype='f')
    for _ in range(94):
        x,y=rng.integers(0,W),rng.integers(22,H-21)
        a=rng.uniform(-.8,.8)
        for _ in range(rng.integers(3,12)):
            d=rng.uniform(1,9)
            x1=x+d*np.cos(a)
            y1=y+d*np.sin(a)
            cv.line(scratch,(round(x),round(y)),(round(x1),round(y1)),rng.uniform(.35,1.),int(rng.integers(1,3)))
            x,y=x1,y1
            a+=rng.uniform(-.72,.72)
    profile-=smooth(scratch,.74)
    relief=profile+grit*.59
    du=.5*(np.roll(relief,1,axis=1)-np.roll(relief,-1,axis=1))
    dv=-np.gradient(relief,axis=0)*.73
    dish=(profile-smooth(profile,4.17))*.287+profile*.074
    age=.5+wear+grit*.78+profile*.088-.16*scratch
    linear=np.stack([.5+du,.5+dv,.5+dish,age],axis=2)
    return np.round(255*np.clip(linear,0.,1.)).astype('u1')


if __name__=='__main__':
    WORK.mkdir(exist_ok=True,parents=True)
    sheet=field()
    sheet.tofile(WORK/'mould.rgba')
    print('Linear mould chart',sheet.shape,sheet.nbytes)
