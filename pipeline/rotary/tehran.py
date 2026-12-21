"""[FICTIONAL] Early-profile Cobra, based on two Iranian Army photo studies.

Illustrated replacement nose, intake cheeks and exhausts. Preserve the donor
canopy, skids, tail, rotating yoke, inner pod shells and underside detail.
"""
import numpy as np
from math import pi
from airframes import (rgb, spin, axis, unit, RIM, PIN, FRAME, BOOT, DARK,
                       BRIGHT, LENS)
from metalwork import (sided, tube, pod, lamp, curved, sleeves, hose, WHITE,
                       TYRE, INK, X, UP, Z, YELLOW, RED, FLAT, NICKEL)


def cowling(m):
    # Flatten the sides of the rounded intake box above the wing. A short
    # bridge and a pair of dark, outward-sloping nozzles close the rear.
    rows=[
      (-1.907,.424,-.179,.466),(-1.683,.501,-.251,.483),
      (-1.462,.605,-.306,.526),(-1.386,.722,-.307,.532),
      (-1.277,.783,-.317,.571),(-1.203,.788,-.331,.576),
      (-.761,.824,-.342,.651),(-.573,.828,-.34,.688),
      (.016,.832,-.354,.733),(.444,.829,-.357,.75),
      (.704,.8,-.352,.719),(.811,.763,-.331,.673),
      (.879,.699,-.288,.596),(.96,.572,-.222,.463)]
    def oval(z,x,y,h):
        a=np.arange(44)*pi/22.
        def sq(v):
            return np.sign(v)*abs(v)**.547
        return np.stack([sq(np.cos(a))*x,sq(np.sin(a))*(h-y)*.5+(h+y)*.5,
                          np.full_like(a,z)],axis=1)
    rings=[oval(*row) for row in rows]
    curved(m.skin,rings,WHITE)
    sided(m.skin,rings[0],-Z,WHITE)
    sided(m.skin,rings[-1],Z,WHITE)
    t=m.trim
    # A curved heat shield and taper beneath the exhaust outlets. Continue
    # the painted shell directly into the spine, avoiding flat trim plates.
    apron=[oval(*q) for q in [
        (.727,.72,-.341,.601),(.913,.648,-.339,.532),(1.026,.569,-.339,.248),
        (1.141,.487,-.381,.087),(1.307,.421,-.459,-.017),
        (1.594,.383,-.518,-.117),(1.827,.32,-.509,-.182),
        (1.94,.245,-.454,-.236)]]
    curved(m.skin,apron,WHITE)
    sided(m.skin,apron[-1],Z,WHITE)
    for s in (-1.,1.):
        q=np.array([s*.391,.259,.897])
        basis=spin("y",s*.134)@spin("x",-.125)@spin("y",-pi/2.)
        tube(t,q,basis,[(-.117,.354),(.102,.369),(.172,.34),(.317,.321),
                       (.417,.358),(.436,.347),(.442,.331),(.417,.317)],RIM,32)
        tube(t,q,basis,[(.433,.335),(.246,.307),(.12,.319),(.11,.008)],INK,32)
        t.pin(q+basis[:,0]*.173,q+basis[:,0]*.189,.335,DARK,30)
        for u,r in ((.044,.379),(.148,.365),(.418,.363)):
            tube(t,q,basis,[(u-.008,r-.02),(u,r),(u+.025,r),
                             (u+.027,r-.017)],PIN,32)
        # External louvres with a second skin following the outer curve.
        def rib(z):
            x=np.interp(z,[row[0] for row in rows],[row[1] for row in rows])
            return x*s
        for z0,z1 in ((-1.218,-.876),(-.804,-.722)):
            b=np.array([s*.813,.089,z0])
            t.box(b+[0,0,(z1-z0)*.5],(.099,.577,z1-z0),BOOT,.027)
            for n in range(19):
                h=-.173+n*.029
                a=np.array([s*.867,h,z0+.017])
                c=np.array([s*.864,h,z1-.016])
                t.pin(a,c,.0059,RIM,6)
            for y in (-.196,.371):
                t.box([s*.84,y,(z0+z1)*.5],(.066,.027,z1-z0+.053),m.base)
            for z in (z0-.007,z1+.005):
                t.box([s*.838,.079,z],(.081,.593,.031),m.base*.774)
        for z in (-.671,-.531,.144,.551):
            x=rib(z)
            t.box([x,.134,z],(.027,.599,.027),m.base*.796)
            for y in np.arange(-.14,.437,.057):
                t.pin([x,y,z],[x+s*.017,y,z],.009,BRIGHT,6)
        for h,z,r in ((.244,-.266,.041),(.27,.346,.052),(-.077,-.454,.03)):
            lamp(t,[rib(z),h,z],s*X,r,FLAT)
        for z in (-.914,.594):
            t.box([rib(z)*.814,.549 if z<0 else .629,z],(.161,.117,.028),m.base)
        t.pin([s*.53,.616,-.022],[s*.556,.754,.144],.015,RIM)
        t.pin([s*.556,.754,.144],[s*.591,.868,.267],.009,PIN)


def nose(m):
    # Retain the narrow upper lip on the front of the canopy. Close the
    # sensor socket under it with a taper and a short nose light.
    rows=[(-5.997,.026,-.623,.038),(-5.966,.103,-.636,.128),
          (-5.843,.187,-.683,.212),(-5.677,.228,-.699,.261),
          (-5.54,.255,-.696,.291),(-5.471,.257,-.714,.272)]
    theta=np.arange(28)*pi/14.
    rings=[np.stack((np.cos(theta)*w,y+r*np.sin(theta),np.full_like(theta,z)),axis=1)
           for z,w,y,r in rows]
    curved(m.skin,rings,WHITE)
    sided(m.skin,rings[0],-Z,WHITE)
    t=m.trim
    lamp(t,[0.,-.656,-5.969],-Z,.072,FLAT)
    lamp(t,[0.,-.661,-5.99],-Z,.051,NICKEL)
    for s in (-1.,1.):
        t.pin([s*.221,-.673,-5.571],[s*.289,-.673,-5.615],.038,FLAT)
        t.pin([s*.289,-.673,-5.615],[s*.331,-.673,-5.641],.015,RIM)
        lamp(t,[s*.333,-.673,-5.641],[s,0,-.612],.017,PIN)
        p=np.array([s*.311,-.443,-5.073])
        t.pin(p,p+[s*.033,.143,-.352],.0081,BOOT,7)
        t.pin(p+[s*.033,.143,-.352],p+[s*.043,.195,-.642],.0047,PIN,6)
    t.pin([0.,-1.11,-4.649],[0.,-1.204,-4.649],.354,FRAME,28)
    t.pin([0.,-1.101,-4.649],[0.,-1.153,-4.649],.366,m.base*.792,28)
    pod(t,[0.,-1.369,-4.654],(.357,.301,.365),m.base*.75,n=24,steps=12)
    for s in (-1.,1.):
        t.pin([s*.323,-1.363,-4.683],[s*.369,-1.363,-4.683],.107,FRAME,20)
        t.pin([s*.353,-1.363,-4.683],[s*.383,-1.363,-4.683],.097,RIM,18)


def collar(m):
    t=m.trim
    c=np.array([0.,1.063,-1.13])
    bore=spin("z",pi*.5)
    tube(t,c,bore,[(-.109,.32),(-.058,.352),(-.008,.347),(.022,.304),
                    (.026,.268),(.015,.24),(-.009,.222)],m.base*.743,32)
    tube(t,c,bore,[(-.058,.243),(-.013,.266),(.011,.235),(.01,.207),
                    (.034,.188),(.034,.076),(.026,.033)],DARK,32)
    for j in range(12):
        a=spin("y",j*pi/6.)@X
        q=c+a*.291+UP*.021
        t.pin(q-.014*UP,q+.009*UP,.012,PIN,6)
    # Nested rubber folds around the spindle and down into the opening.
    for j in (0,1,2):
        rise=.028+j*.025
        r=.159-j*.023
        tube(t,c,bore,[(rise,r),(rise+.013,r*1.07),(rise+.024,r*.939),
                      (rise+.027,r*.715)],BOOT,20)
    t.pin(c+UP*.088,c+UP*.114,.102,FRAME,22)


def fit(m):
    collar(m)
    cowling(m)
    nose(m)
