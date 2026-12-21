"""[FICTIONAL] Base coats, flight-line fading and aircraft-specific exhaust stains."""
import cv2
import numpy as np
from scipy.ndimage import map_coordinates
from airframes import FLEET

PAINT={
    'apache':([92,92,76],[77,77,65],[125,117,91]),
    'storm':([67,70,67],[59,60,56],[96,99,90]),
    'hind':([146,147,109],[83,99,75],[181,165,114]),
    'cobra':([202,177,126],[112,84,58],[162,140,92]),
}


def mix(target,amount,tint):
    a=amount[...,None]
    target+=a*(np.asarray(tint,dtype='f')-target)


def smooth(v,a,b):
    t=np.clip((v-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)


def gaussian(x,y,w,h,slope=0.):
    return np.exp(-((x/w)**2+((y+x*slope)/h)**2))


class Lacquer:
    def __init__(self,name):
        self.name=name
        self.rng=np.random.default_rng(64837+FLEET.index(name))
        self.volumes=self.rng.normal(size=(6,56,56,56)).astype('f')

    def sample(self,grid,scale,level,order=3):
        x,y,z=grid
        v=np.array([x*scale,y*scale,z*scale],dtype='f')
        return map_coordinates(self.volumes[level],v,mode='grid-wrap',order=order)

    def coat(self,x,y,z,index):
        base,shadow,warm=PAINT[self.name]
        h,w=x.shape
        grid=tuple(a[::3,::3] for a in (x,y,z))
        def cloud(scale,layer):
            return cv2.resize(self.sample(grid,scale,layer),(w,h),interpolation=cv2.INTER_CUBIC)
        mottling=cloud(1.1,0)
        patches=cloud(2.25,1)
        fine=cloud(8.6,2)
        grain=cloud(24.,3)
        field=mottling+patches*.412+fine*.082+grain*.032
        pigment=np.full((h,w,3),base,'f')
        if self.name=='apache':
            mix(pigment,smooth(field,.24,1.39)*.76,shadow)
            mix(pigment,smooth(field,-.36,-1.47)*.48,warm)
            mix(pigment,smooth(y,.18,.356)*smooth(z,-2.7,-3.4)*.63,[57,58,55])
            mix(pigment,smooth(abs(x),1.24,1.47)*.307,[78,80,66])
            mix(pigment,smooth(y,-.63,-1.043)*.376,[108,98,76])
        elif self.name=='storm':
            mix(pigment,smooth(field,.31,1.42)*.88,shadow)
            mix(pigment,smooth(field,-.42,-1.49)*.62,warm)
            # Folded belt along the broad lower half. Keep a little of
            # the sun-bleached upper paint around the engine hatches.
            seam=np.interp(z,[-6.,-4.89,-1.61,-.83,4.3,7.],[ -.76,-.668,-.131,-.065,-.124,.05]).astype('f')
            mix(pigment,smooth(y-seam,-.022,.042)*.27,[101,106,100])
            mix(pigment,smooth(y-seam,-.006,-.077)*.22,[42,41,37])
            mix(pigment,smooth(z,4.55,6.128)*smooth(y,-.157,.077)*.24,[92,96,85])
        elif self.name=='hind':
            # The pale blue belly wraps up the side, most visibly under
            # the nose. Large rounded ochre islands flow onto the wing.
            m=cloud(.697,4)+.298*mottling+.212*patches+.041*fine+.014*grain
            mix(pigment,smooth(m,.25,.384),shadow)
            mix(pigment,smooth(m,-.532,-.746),warm)
            water=np.interp(z,[-8.,-6.,-4.,-.1,2.,6.,9.8],
                            [-1.15,-1.242,-1.174,-1.127,-.686,.029,.413]).astype('f')
            mix(pigment,smooth(y-water+.043*patches+.115*m,-.018,-.089),[121,145,148])
            mix(pigment,smooth(abs(x),1.11,1.49)*smooth(y,-.23,-.643)*.24,[97,101,84])
        else:
            # Dappled sand finish. Quantize the small repaint islands before
            # sampling the same 3-D volume on neighbouring sheets.
            coords=tuple(np.floor(a*17.53+.5)/17.53 for a in grid)
            block=self.sample(coords,3.8,5,1)
            block=cv2.resize(block,(w,h),interpolation=cv2.INTER_NEAREST)
            blot=cloud(.77,4)*.744+.44*mottling+.267*patches+block*.64+fine*.191
            mix(pigment,smooth(blot,.337,.453)*.83,warm)
            mix(pigment,smooth(blot,.766,.853),shadow)
            mix(pigment,smooth(y,-.794,-1.243)*.598,[190,183,154])
            mix(pigment,smooth(y,.01,.153)*smooth(z,-1.89,-2.444),[72,67,52])
            mix(pigment,smooth(y,-.553,-.437)*smooth(z,1.333,2.16)*smooth(z,6.51,5.93),
                [55,49,41])
        pigment+=(3.1*fine+2.6*patches+1.37*grain)[...,None]
        return pigment,grain

    def carbon(self,x,y,z):
        # Streaks drift aft following the radius and spread of each outlet.
        if self.name=='hind':
            p=gaussian(z+1.336,y-.814,1.078,.352,.116)*smooth(z,-2.555,-2.2)
            q=gaussian(z-.514,y-.685,1.42,.28,.094)
        elif self.name=='apache':
            p=gaussian(z-1.151,y-.606,.94,.32,.029)*smooth(z,.284,1.372)
            q=gaussian(z-2.376,y-.56,1.74,.272,.086)
        elif self.name=='storm':
            p=gaussian(z-2.085,y-.658,.864,.471,.01)
            q=gaussian(z-3.052,y-.403,1.286,.179,.116)
        else:
            p=gaussian(z-.966,y-.375,.587,.633,.066)
            q=gaussian(z-2.136,y+.31,1.291,.193,.06)
        return np.clip(p*.834+q*.71,0.,1.)
