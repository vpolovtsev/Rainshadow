"""[FICTIONAL] Studio material preview for the sampled game tile.
Decode the player's BC7 surface pairs. The studio is dry and uses its own
lighting and filtering. Its output is outside the game and the release.
"""
from pathlib import Path
from functools import lru_cache
import json,sys
import numpy as np
from PIL import Image
import cv2

ROOT=Path(__file__).resolve().parents[2]
SRC=ROOT/'assets/terrain'
STAGE=ROOT/'.work/soil31'
if '--intact' in sys.argv: STAGE=STAGE/'intact'
SPAN=16.
if '--wide' in sys.argv:
    STAGE=STAGE/'wide'
    SPAN=32.
SIZE=3072
cv2.setNumThreads(3)
pack=(SRC/'surfaces.bin').read_bytes()
stride=len(pack)//42
loam=np.fromfile(SRC/'loam.bin',dtype='u1').reshape(2048,2048,4)
ground=np.fromfile(STAGE/'ground.bin',dtype='<f4').reshape(513,513,6)
cx,cy=json.loads((STAGE/'map.json').read_bytes())['center']


@lru_cache(None)
def read(index):
    data=pack[index*stride:(index+1)*stride]
    return np.array(Image.frombytes("RGBA",(1024,1024),data,'bcn',7))


def tex(data,x,y):
    return cv2.remap(data,(x%1)*len(data)-.5,(y%1)*len(data)-.5,cv2.INTER_LINEAR,
                     borderMode=cv2.BORDER_WRAP).astype('f')/255.


def scan(i,x,y):
    a=tex(read(i*2),x,y)
    b=tex(read(i*2+1),x,y)
    colors=a[:,:,:3]**2.2*(.4+.6*a[:,:,3:])
    return np.concatenate((colors,b[:,:,:2]*2.-1.,b[:,:,2:]),axis=-1)


def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3.-2.*t)


def blend(a,b,t):
    return a+(b-a)*t[:,:,None]


def stratum(layer,x,y,mask):
    a=scan(layer,x,y)
    b=scan(layer,(-.574*x-.819*y)*.838+.273,(.819*x-.574*y)*.838+.428)
    dx,dy=b[:,:,3].copy(),b[:,:,4].copy()
    b[:,:,3]=-.574*dx+.819*dy
    b[:,:,4]=-.819*dx-.574*dy
    return blend(a,b,smooth(.4,.59,mask+.22*(b[:,:,6]-a[:,:,6])))


def slice_at(top):
    y,x=np.mgrid[top:top+96,:SIZE].astype('f')
    x,y=(x+.5)*(SPAN/SIZE)-SPAN*.5,(y+.5)*(SPAN/SIZE)-SPAN*.5
    data=cv2.remap(ground,(x+SPAN*.5)*(512./SPAN),(y+SPAN*.5)*(512./SPAN),cv2.INTER_LINEAR)
    work,mask,dirt,asphalt,edge=[data[:,:,k] for k in range(1,6)]
    x+=cx
    y+=cy
    broad=tex(loam,x/31.3,y/31.3)[:,:,3]
    mid=tex(loam,x/12.18,y/12.18)[:,:,3]
    grit=tex(loam,x/3.7,y/3.7)[:,:,3]-.5
    breakup=.49*broad+.51*mid+.17*grit
    leaf=stratum(0,x/2.64,y/2.64,breakup)
    leaf[:,:,:3]*=[.784,1.27,.88]
    litter=scan(19,x/2.38,y/2.38)
    litter[:,:,:3]*=[.28,.42,.235]
    leaf=blend(leaf,litter,smooth(.19,.73,.77*breakup+.58*litter[:,:,6]-.43*leaf[:,:,6]))
    leaf=blend(leaf,scan(5,x/1.71,y/1.71),.78*smooth(.51,.93,1.-breakup-.17*leaf[:,:,6]))
    shoulder=stratum(13,x/4.56,y/4.56,breakup)
    road=blend(shoulder,scan(8,x/1.57,y/1.57),.29+.27*grit)
    ground_layer=blend(leaf,road,1.-smooth(-.18,.94,edge+.55*grit+.29*(mid-.5)))
    soil=stratum(5,x/2.82,y/2.82,breakup)
    fine=scan(11,x/3.24,y/3.24)
    gravel=scan(8,x/2.07,y/2.07)
    compact=1.-smooth(-.68,-.10,work+.12*(soil[:,:,6]-.5))
    broken=smooth(-.035,.21,work+.15*grit+.11*(gravel[:,:,6]-.5))
    soil=blend(soil,fine,.68*compact)
    soil=blend(soil,gravel,np.clip(.41*broken+.19*asphalt+.32*dirt,0,1))
    soil[:,:,:3]*=np.array([.41,.40,.38],dtype='f')+np.array([.44,.42,.38],dtype='f')*smooth(-.72,.13,work)[:,:,None]
    soil[:,:,:3]*=(.97+.24*dirt)[:,:,None]
    soil[:,:,3:5]*=(1.19+.19*dirt)[:,:,None]
    crumbs=tex(loam,x/2.84,y/2.84)
    fine=tex(loam,y*1.35,x*1.35)
    soil[:,:,3:5]+=(crumbs[:,:,:2]-.5)*1.57+(fine[:,:,1::-1]-.5)*.67
    soil[:,:,:3]*=((.46+.54*crumbs[:,:,2])*(.79+.4*crumbs[:,:,3]))[:,:,None]
    soil[:,:,5]=np.maximum(.66,soil[:,:,5])+.09-.16*crumbs[:,:,3]
    damage=smooth(.10,.88,mask+(breakup-.5+.92*grit)*(2.1*mask*(1.-mask)))
    damage=np.maximum(damage,.95*smooth(.052,.164,abs(work)))
    damage=np.clip(damage+(crumbs[:,:,3]-.53)*damage*(1.-damage)*2.5,0,1)
    a=blend(ground_layer,soil,damage)
    albedo=np.clip(a[:,:,:3],0.,1.)**(1/2.2)
    normal=np.dstack((.84*a[:,:,3],-.84*a[:,:,4],np.ones_like(x)))
    normal=normal/np.linalg.norm(normal,axis=2,keepdims=True)
    return np.dstack((albedo,.5+.5*normal,a[:,:,5]))


def main():
    out=np.empty((SIZE,SIZE,7),dtype='u1')
    for y in range(0,SIZE,96):
        out[y:y+96]=np.clip(slice_at(y)*255+.5,0.,255.).astype('u1')
    for name,values in [('albedo',out[:,:,:3]),('normal',out[:,:,3:6]),('rough',out[:,:,6])]:
        Image.fromarray(np.ascontiguousarray(values)).save(STAGE/(name+'.png'),compress_level=1)
    print('Saved studio maps',out.shape)


if __name__=='__main__': main()
