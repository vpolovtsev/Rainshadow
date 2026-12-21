"""[FICTIONAL] Paint charts in body space for the four fixed-wing silhouettes."""
from carrier import *
from rake import chart,INSET,HEIGHT,WIDTH
from projections import Guide
from seams import Sheet
import cv2

STRIPS=[(0,0,4096,680),(0,680,4096,1360),(0,1360,4096,2632),
        (0,2632,4096,3656),(0,3656,2048,4096),(2048,3656,4096,4096)]
# Half span, lowest and highest points, nose, tail. Include a little headroom
# to cast from outside, and a gutter around all six faces at half resolution.
LIMITS={
    'falcon': (5.08,-1.23,3.41,-7.79,7.79),
    'chengdu':(4.99,-1.23,3.65,-8.54,8.54),
    'flanker':(7.54,-1.36,3.68,-10.34,11.19),
    'phantom':(6.33,-1.64,3.28,-9.68,9.68)
}


def project(name,p):
    a,b,c,d,e=LIMITS[name]
    x,y,z=p.T
    return np.stack((.5+x/(a+a),(c-y)/(c-b),(z-d)/(e-d)),axis=1)


def unwrap(name,points):
    return chart(name,points,STRIPS,project)


def unproject(name,index,u,v):
    a,b,c,d,e=LIMITS[name]
    x,y,z=[(1.,v,1.-u),(0.,v,u),(1.-v,0.,u),
           (v,1.,u),(u,v,0.),(1.-u,v,1.)][index]
    return np.stack(np.broadcast_arrays((x-.5)*(a+a),c-y*(c-b),d+z*(e-d)),axis=-1).astype('f')


def axes(name,index):
    a,b,c,d,e=LIMITS[name]
    return [(e,d,c,b),(d,e,c,b),(d,e,a,-a),(d,e,-a,a),(-a,a,c,b),(a,-a,c,b)][index]


class Joints(Sheet):
    def __init__(self,name,index,w,h,rng):
        self.name,self.index,self.rng=name,index,rng
        self.lines=np.zeros((h,w),'uint8')
        self.heads=np.zeros_like(self.lines)
        self.pads=np.zeros_like(self.lines)
        self.vents=np.zeros_like(self.lines)
        a,b,c,d=axes(name,index)
        self.scale=np.array([(w-2*INSET)/(b-a),(h-2*INSET)/(d-c)])
        self.offset=np.array([a,c])

    def disk(self,x,y,r,rim=False):
        size=max(1,int(r*abs(self.scale[0]))),max(1,int(r*abs(self.scale[1])))
        at=tuple(self.coords([x,y]))
        cv2.ellipse(self.pads,at,size,0.,0.,360.,int(self.rng.integers(24,134)),-1,cv2.LINE_AA)
        cv2.ellipse(self.lines,at,size,0.,0.,360.,194,2,cv2.LINE_AA)
        if rim:
            angles=np.linspace(0,np.pi*2,1+max(7,int(109*r)))
            self.stage(np.stack((np.cos(angles),np.sin(angles)),axis=1)*(r-.022)+(x,y),0.,.125)

    def plate(self,path,weight=.83):
        p=self.coords(path)
        cv2.fillPoly(self.pads,[p],int(self.rng.integers(27,168)),cv2.LINE_AA)
        self.stage(np.vstack([path,path[0]]),weight,.085)
