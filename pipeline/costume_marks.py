"""[FICTIONAL] Draw the worn moulding, impressed patterns and costume
marks for the three unpainted CC0 meshes on one shared normal atlas.
All numbers refer to the flat artwork. No text or commercial logos.
"""
import math
import zlib
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as soften

SIZE=2048
HEIGHT=672
K=1.80
FIRST=17
LANES={0:0,1:1,3:2}


def map_paint(i,xyz):
    start=HEIGHT*LANES[i]+FIRST
    return (np.array([500,145])-xyz[:,:2]*1000)*K/SIZE+np.array([.012,start/SIZE])


def lane(i):
    # R and G carry the local gradient. B is signed burnish and cavity
    # shading. A is a separate field for faded paint and cloth marks.
    rng=np.random.default_rng(8005+i)
    maps=[Image.new('L',(SIZE,HEIGHT),v) for v in (127,128,0)]
    pens=list(map(ImageDraw.Draw,maps))
    def xy(x,y):
        return int(round(K*x+.012*SIZE)),int(round(K*y+FIRST))

    def rect(x,y,u,v,r,s,t,m=0):
        for d,f in zip(pens,(s,t,m)):
            if f is None: continue
            d.rounded_rectangle([xy(x,y),xy(u,v)],radius=K*r,fill=f)

    def line(coords,width,s,t,m=0):
        p=[xy(x,y) for x,y in zip(*[iter(coords)]*2)]
        for d,f in zip(pens,(s,t,m)):
            if f is None: continue
            d.line(p,fill=f,width=max(1,round(K*width)),joint='curve')

    def stamp(x,y,r=4.4):
        for a,s,t in [(1.06,93,71),(.88,124,186),(.76,165,148),(.46,134,100),(.26,97,43)]:
            b=a*r
            rect(x-b,y-b,x+b,y+b,b,s,t)
        theta=rng.random()*math.pi
        dx=math.cos(theta)*r*.48
        dy=math.sin(theta)*r*.48
        line((x-dx,y-dy,x+dx,y+dy),.88,84,53)

    def press(x,y,u,v,r=2.6,s=161,t=139):
        rect(x,y,u,v,r,81,60)
        rect(x+1.1,y+1.1,u-1.1,v-1.1,r*.81,s,t)
        line((x+r,y+1.2,u-r,y+1.2),.68,min(220,s+12),t+13)

    def dots(x,y,u,v,step=4):
        for j,b in enumerate(range(y,v,step)):
            for a in range(x+(j%2)*(step//2),u,step):
                rect(a,b,a+1.62,b+1.48,.74,101,96)

    def maker(x,y,key):
        # Abstract chevron, worn batch of pale transfer bars.
        for m in range(2):
            k=x+m*4.7
            line([k,y,k+4,y+4,k,y+8],1.12,129,135,210)
        for j in range(8):
            xx=x+12.7+j*2.48
            line([xx,y+1,xx,y+2.7+(key>>(j%4))%4],.72,132,142,165)
        line([x+12,y+7.3,x+30.2,y+7.3],.61,128,129,148)

    if i==0:
        press(82,118,242,147,5,99,112)
        line([76,166,133,177,205,160],2,147,164)
        rect(67,111,78,259,1,91,67)
        for y in range(120,241,6):
            line([68,y,77,y+1],1.9,162,107)
        for x in (88,232): stamp(x,129)
        dots(104,122,222,143)
        for y in (120,140,158):
            line([255,y,288,y],2.6,86,91)
        for x in range(260,295,8):
            line([x,110,x,170],1.2,165,159)
        press(335,138,386,166,6,97,94)
        press(406,141,471,171,4.9,145,129)
        line([385,142,401,142,401,176,470,176],1.6,77,57)
        line([511,153,559,153,574,165,572,198,501,216,493,167,511,153],1.5,86,82)
        maker(520,171,11)
        rect(427,120,449,128,1,59,58)
        for x,y in [(354,144),(377,143),(405,163),(431,155),(455,153),(478,172),(497,143),(563,163),(423,78),(568,97)]:
            stamp(x,y)
        for d in (372,396,467):
            line([d,110,d+1,129],1.7,72,56)
        line([593,94,593,177],5,62,59)
        line([608,118,787,118],1.7,116,93)
        line([608,156,787,156],1.3,156,162)
        for n,x in enumerate(range(618,784,12)):
            rect(x-3,103,x+2,167,2.2,96,84)
            rect(x-1,111,x+3,162,1.7,167,156)
            rect(x-3,106,x+2,111,1.9,49,44)
        for x in (598,603,786,790,800,837,845,889,960,976,984,1005):
            line([x,105,x,158],2,174,171)
        press(379,62,444,93,3,118,113)
        for x in range(392,441,5):
            line([x,64,x+3,90],1,97,85)
        for x in (503,518,533,548,563):
            line([x,213,x+5,267,x+23,345],7.5,96,92)
            line([x,212,x+5,267,x+23,345],4.5,107,114)
        line([514,343,600,321],5,171,181)
        line([515,348,601,326],1,71,50)
        dots(344,211,428,303)
    if i==1:
        press(46,86,162,118,5,103,127)
        dots(50,91,156,114,5)
        press(44,123,196,156,8,143,124)
        for y in range(77,203,7):
            line([25,y,45,y+2],2.3,154,93)
        line([53,68,55,186],2,84,63)
        line([174,66,173,115,198,125,201,163],2,88,88)
        line([193,76,267,76],2,152,160)
        press(212,119,264,142,5,107,102)
        maker(216,126,6)
        for x in range(225,279,12):
            line([x,187,x+26,322],6,98,89)
            line([x+1,187,x+27,322],2.9,137,138)
        line([226,320,301,300],4,171,186)
        line([236,303,301,283],1.2,99,81)
        press(297,84,460,101,7,102,94)
        press(294,110,413,136,6,161,139)
        line([408,115,428,116,462,136],3,87,73)
        for x,y in [(77,145),(156,145),(185,105),(222,150),(272,127),(308,118),(364,123),(389,122),(437,125),(466,93),(268,52)]:
            stamp(x,y)
        dots(350,159,431,287)
        press(488,102,719,145,6,149,131)
        for x in range(501,717,19):
            rect(x-5,109,x+6,119,4.4,69,56)
            rect(x-4,120,x+7,137,3.,116,105)
        for k in (485,724):
            line([k,92,k,158],2,91,68)
        for k in (731,744,751,763,787,797,809,831):
            line([k,100,k,151],2,166,154)
        line([252,77,406,79],2.5,75,58)
    if i==3:
        for y in range(123,236,6):
            line([58,y,82,y],2,162,117)
        for x in (71,85,242,253):
            line([x,120,x,222],1.5,94,65)
        stamp(98,159)
        stamp(235,145)
        line([268,130,333,114,553,114],2,93,88)
        line([270,143,339,127,554,127],2,161,168)
        press(358,139,485,175,7,145,139)
        press(401,143,455,166,4,107,105)
        maker(411,150,9)
        line([472,134,502,134,520,165,557,165],1.3,82,69)
        press(502,125,559,146,6,145,131)
        for x,y in [(282,153),(327,139),(354,155),(380,158),(397,176),(476,151),(496,157),(539,151),(555,138),(377,100)]:
            stamp(x,y)
        dots(338,197,417,282)
        for x in (512,528,544,560,576):
            line([x,186,x+7,300],6.,86,83)
            line([x,187,x+7,300],3.,117,109)
        line([506,283,587,271],5,161,166)
        for x in (566,574,581,617,831,889,896,901,923,958,1007,1026,1038):
            line([x,80,x,179],2.6,84,63)
        for x in range(632,830,23):
            rect(x,115,x+12,125,4.6,72,49)
        line([595,135,882,135],1.8,83,68)
        line([594,141,878,141],1.3,156,163)
    # Long handling scratches and interrupted transfer, stable under pans.
    for j in range(517):
        x,y=rng.uniform([0,10],[1084,348])
        u,v=rng.normal(size=2)*[10.,5.8]
        line([x,y,x+u,y+v],.49,114,int(rng.integers(132,203)),None)
    a,b,c=[np.asarray(m,dtype=np.float32)/255. for m in maps]
    dy,dx=np.gradient(soften(a,.81))
    n=np.dstack((-dx*2.95,-dy*2.95,np.ones_like(dx)))
    n/=np.linalg.norm(n,axis=2,keepdims=True)
    b=soften(b,.52)+.32*(a-soften(a,3.6))
    c*=np.clip(rng.standard_normal(c.shape)*.26+.75,.0,1.)
    return np.clip(np.dstack((n[:,:,:2]*.5+.5,b,c))*255+.5,0,255).astype('uint8')


def emboss(out):
    atlas=np.zeros((SIZE,SIZE,4),dtype=np.uint8)
    for i,slot in LANES.items():
        atlas[slot*HEIGHT:(slot+1)*HEIGHT]=lane(i)
    (out/'carry_marks.bin').write_bytes(zlib.compress(atlas.tobytes(),9))
