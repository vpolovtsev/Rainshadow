"""[FICTIONAL] Dial faces and game-only instruments, atlas coordinates in booths.py.

Image fragments and modifications in reference/rotary/SOURCES.txt. Use small
samples of the real dial surrounds alongside original glass and moving needles.
No real-world flight data, procedures or measurements are represented.
"""
from pathlib import Path
import cv2
import numpy as np
from PIL import Image
from airframes import ROOT, OUTPUT

SAMPLES=ROOT/"reference/rotary/photos"
W,H=2048,1280
IVORY=(196,191,166)
MINT=(83,210,128)
CYAN=(76,179,211)
AMBER=(220,157,69)
ROSE=(190,76,61)


def text(a,at,label,col=IVORY,size=.36,weight=1,centre=True):
    font=cv2.FONT_HERSHEY_DUPLEX
    xy=np.round(at).astype('i')
    if centre:
        (w,h),_=cv2.getTextSize(label,font,size,weight)
        xy+=[-w//2,h//2]
    cv2.putText(a,label,tuple(xy),font,size,col,weight,cv2.LINE_AA)


def circular(seq,n):
    # A separate dial card from the instrument-panel scan.
    rings=[(436,87,62),(552,86,63),(679,86,62),(432,212,63),
           (557,212,73),(681,215,61),(432,331,61),(681,338,61)]
    x,y,d=rings[n]
    card=seq[y-d:y+d,x-d:x+d].astype('f')
    card=cv2.resize(card,(256,256),interpolation=cv2.INTER_CUBIC)
    card=cv2.GaussianBlur(card,(3,3),.469)
    card+=.956*(card-cv2.GaussianBlur(card,(7,7),1.362))
    return np.clip((card-42.)*[1.031,1.035,.996]+23.,12.,223.).astype('uint8')


def dial(n):
    im=np.full((512,512,3),[23,27,26] if n%3 else [25,28,31],'uint8')
    ink=IVORY
    def polar(a,r):
        p=a*2.*np.pi/60.
        return (round(256+np.sin(p)*r),round(256-np.cos(p)*r))
    cv2.circle(im,(256,256),211,(14,14,13),6,cv2.LINE_AA)
    for v in range(60):
        t=v-25
        if t>25 and n%3!=1:
            continue
        a=polar(t,202)
        b=polar(t,169 if v%5==0 else 184)
        col=ROSE if v>=45 and n%2 else ink
        cv2.line(im,a,b,col,6 if v%5==0 else 3,cv2.LINE_AA)
        if v%5==0:
            text(im,polar(t,134),str(v//5),col,1.02,2)
    if n in (0,2,5,6):
        cv2.ellipse(im,(256,256),(191,191),0,17.,48.,ROSE,12,cv2.LINE_AA)
        cv2.ellipse(im,(256,256),(191,191),0,-107.,12.,(61,143,97),8,cv2.LINE_AA)
    text(im,(256,183),['V','AMP','TEMP','GYRO','T','OIL','GEN','B'][n],ink,.789,2)
    cv2.circle(im,(256,256),19,(86,85,78),-1,cv2.LINE_AA)
    cv2.circle(im,(256,256),14,(22,22,20),-1,cv2.LINE_AA)
    for k in range(4):
        p=polar(k*15+7.5,268)
        cv2.circle(im,p,11,(94,95,88),-1,cv2.LINE_AA)
        cv2.line(im,(p[0]-5,p[1]+4),(p[0]+5,p[1]-4),(34,32,33),3,cv2.LINE_AA)
    return cv2.resize(im,(256,256),interpolation=cv2.INTER_AREA)


def extract(src,n):
    if n<3:
        tables=[((32,388),(234,388),(234,582),(32,582)),
                ((241,384),(428,384),(428,581),(241,581)),
                ((718,382),(864,382),(864,579),(718,579))]
        p=np.array(tables[n],'f')
        im=src[0]
    else:
        tables=[((229,85),(351,121),(403,235),(235,359)),
                ((232,121),(319,137),(368,247),(273,339)),
                ((424,144),(522,145),(523,231),(418,228)),
                ((520,145),(620,148),(615,231),(520,229)),
                ((627,137),(797,139),(816,262),(626,282))]
        p=np.array(tables[n-3],'f')/.278+[0.,460.]
        im=src[1]
    dst=np.array([(0,0),(255,0),(255,255),(0,255)],'f')
    result=cv2.warpPerspective(im,cv2.getPerspectiveTransform(p.astype('f'),dst),(256,256))
    if n<3:
        return np.clip((result.astype('f')-32.)*1.13+19.,11.,225.).astype('uint8')
    ink=(result.astype('f')-34.)*1.029
    ink+=.73*(ink-cv2.GaussianBlur(ink,(5,5),1.24))
    return np.clip(ink,10.,225.).astype('uint8')


def display(n):
    # The cyan/red horizon and illuminated needles are drawn on this by
    # instruments.gdshader. Fine marks go through the mip chain, too.
    a=np.full((512,512,3),[9,19,22],'uint8')
    pale=(141,188,161)
    dim=(53,91,72)
    def bar(p,q,col=MINT,k=2):
        cv2.line(a,p,q,col,k,cv2.LINE_AA)
    if n==0:
        for i in range(-7,8):
            y=256+i*21
            l=56 if i%2==0 else 26
            for s in (-1,1):
                bar((256+16*s,y),(256+l*s,y),pale)
                if l==56:
                    text(a,(256+79*s,y),str(abs(i*5)),IVORY,.44)
        for j in range(-6,7):
            q=j*np.pi/18.
            p=round(256+np.sin(q)*174),round(256-np.cos(q)*174)
            r=157 if j%3==0 else 164
            bar(p,(round(256+np.sin(q)*r),round(256-np.cos(q)*r)),IVORY)
        for x in [33,441]:
            for j in range(15):
                y=127+18*j
                bar((x,y),(x+(21 if j%2==0 else 9),y),pale)
                if j%2==0:
                    text(a,(x+35,y),str(42-j),IVORY,.4)
    elif n==1:
        rng=np.random.default_rng(92)
        relief=np.zeros((512,512),'f')
        for l in (5,10,21,43):
            noise=rng.uniform(-1,1,(l,l)).astype('f')
            relief+=cv2.resize(noise,(512,512),interpolation=cv2.INTER_CUBIC)*(5./l)**1.21
        for i in range(-6,10):
            mask=(relief>i*.147).astype('uint8')
            edge=cv2.findContours(mask,cv2.RETR_LIST,cv2.CHAIN_APPROX_SIMPLE)[0]
            a[mask>0]+=np.array([2,4,1],'uint8')
            cv2.drawContours(a,edge,-1,dim,1,cv2.LINE_AA)
        for r in [76,151,226]:
            cv2.circle(a,(256,256),r,pale,1,cv2.LINE_AA)
        cv2.polylines(a,[np.array([[170,511],[187,441],[250,367],[256,256],[335,191],[342,86]])],
                      False,AMBER,3,cv2.LINE_AA)
        for x,y in [(256,256),(335,191),(250,367),(342,86)]:
            cv2.circle(a,(x,y),7,AMBER,3,cv2.LINE_AA)
        cv2.polylines(a,[np.array([[239,279],[256,224],[273,279]])],False,IVORY,3,cv2.LINE_AA)
    elif n==2:
        for i,(x,y) in enumerate([(143,161),(369,161),(143,361),(369,361)]):
            for r in range(27):
                t=(r-13)*np.pi/18.
                col=AMBER if r>21 else MINT
                p=x+round(np.sin(t)*87),y-round(np.cos(t)*87)
                q=x+round(np.sin(t)*78),y-round(np.cos(t)*78)
                bar(p,q,col,2)
            text(a,(x,y+31),['TGL','LOOP','AC','DC'][i],pale,.61)
            text(a,(x,y+60),str([83,79,34,31][i]),IVORY,.72)
            t=[.688,1.04,-.37,-.64][i]
            bar((x,y),(x+round(np.sin(t)*73),y-round(np.cos(t)*73)),MINT,4)
    else:
        rng=np.random.default_rng(113)
        for j in range(12):
            y=89+29*j
            text(a,(90,y),['GEN A','GEN B','LOOP 1','LOOP 2','DISP L','DISP R',
                'WING L','WING R','SYS 1','SYS 2','PWR A','PWR B'][j],CYAN,.474)
            bar((151,y),(393,y),dim,8)
            bar((151,y),(round(rng.uniform(221,390)),y),MINT,8)
            text(a,(442,y),"OK",MINT,.479)
    for j in range(2):
        y=27 if j==0 else 485
        cv2.rectangle(a,(4,y-21),(508,y+21),(13,30,28),-1)
        for k,label in enumerate([("SYS","FLD","AC","MAP","AUX"),
                ("TMR","MODE","SET","BRG","RNG")][j]):
            x=59+99*k
            text(a,(x,y),label,IVORY,.549)
            if k==n:
                cv2.rectangle(a,(x-35,y-14),(x+35,y+14),MINT,2)
    return a


def atlas(folder=OUTPUT):
    rgb=lambda key: np.array(Image.open(SAMPLES/(key+'.jpg')).convert('RGB'))
    sources=[rgb('cobrapit'),rgb('hind0')]
    a=np.zeros((H,W,3),'uint8')
    for n in range(8):
        x=slice(n*256,n*256+256)
        a[:256,x]=circular(sources[0],n)
        a[256:512,x]=dial(n)
        a[512:768,x]=extract(sources,n)
    for n in range(4):
        a[768:,512*n:512*n+512]=display(n)
    folder.mkdir(parents=True,exist_ok=True)
    Image.fromarray(a).save(folder/'consoles.png',compress_level=8)


if __name__=='__main__':
    atlas()
