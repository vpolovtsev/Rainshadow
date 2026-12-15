"""[FICTIONAL] Stitched uppers, a flexible welt and divided outsoles.

Measurements follow the unscaled local skeleton of this game's walker.
The mesh shares the existing garment atlas and is skinned into the same draw.
"""
from math import cos,sin,pi
import numpy as np

# Forefoot, instep and heel half-widths sampled along the original footwear.
# X points to the outside of a left shoe. Heel to toe runs along positive Z.
LAST=np.array([
    [-208,164, 9,10, 79],[-201,165,26, 6, 88],[-188,167,40, 3, 93],
    [-168,171,48, 0, 97],[-147,175,52, 0, 99],[-121,179,55, 0,100],
    [-102,184,55, 1,101],[-84,187,55, 5,106],[-64,191,55, 9,117],
    [-48,194,56,10,122],[-32,198,58, 7,133],[-15,202,59, 3,129],
    [  4,205,61, 0,116],[ 25,208,61, 0,108],[ 45,210,61, 0, 98],
    [ 64,211,59, 1, 89],[ 84,212,55, 3, 81],[103,212,47, 6, 77],
    [116,212,38,10, 74],[127,211,29,15, 71],[134,211,19,19, 66],
    [138,211, 7,23, 54]],float)*.001


def section(z):
    return [float(np.interp(z,LAST[:,0],col)) for col in LAST.T[1:]]


def tuck(p):
    # The source has a flat painted outsole. Hide that underside inside the
    # raised edge. Leave the ankle opening and trouser attachment untouched.
    x,y,z=p.T
    w=np.clip((.075-y)/.041,0.,1.)
    mid=np.sign(x)*np.interp(z,LAST[:,0],LAST[:,1])
    x+=(mid-x)*.075*w
    y+=.016*w


def fit(c,s):
    def pt(x,y,z): return (s*x,y,z)
    def rings(profile,mat,dye,lo=0,hi=None):
        layers=[]
        for z,mid,width,base,top in LAST[lo:hi]:
            layers.append([pt(mid+w*width,base+h*(1.-.22*base/.023),z) for w,h in profile])
        c.loft(layers,None,mat,dye)
    # Closed volumes split exactly where the metatarsal blend starts.
    # The thin contrasting stripe makes the join read in silhouette.
    rings([(-.91,.007),(-.98,.012),(-1.,.021),(-1.,.026),(-.961,.033),
           (.961,.033),(1.,.026),(1.,.021),(.98,.012),(.91,.007)],3,.86)
    rings([(-.94,.024),(-1.004,.028),(-1.003,.031),(-.929,.037),
           (.929,.037),(1.003,.031),(1.004,.028),(.94,.024)],5,.63)
    # Raised cap, rolling over the top of the toe.
    toe=[]
    for z,mid,width,base,top in LAST[14:]:
        r=[]
        for a in np.linspace(-pi*.5,pi*.5,11):
            u=np.sign(sin(a))*abs(sin(a))**.69
            high=base*.67+.031
            v=high+(top-high)*abs(cos(a))**.77
            r.append(pt(mid+.966*u*width,v,z))
        toe.append(r+[pt(mid,base+.022,z)])
    c.loft(toe,None,5,.894)
    for i in (0,1):
        x,y,z=np.array(toe[i][:11]).T
        path=np.stack((x,y+.001,z),axis=1)
        c.tape(path,.004,None,0,.67,axis=(0,0,1))
    # Staggered centre chevrons and recessed flex channels, same pitch as
    # the footprint texture. Taper the faces toward the contact plane.
    for j,z in enumerate([-.182,-.153,-.121,-.088,-.033,.0,.032,.064,.097,.123]):
        mid,width,base,top=section(z)
        for side in (-1,1):
            rim=width*.984
            inner=.006
            shell=[]
            for h,off in ((.0,.002),(.002,.0),(.016,.0)):
                slab=[]
                for x,dz in ((inner+off,-.009+off),(rim-.006-off,-.016+off),
                             (rim-off,-.013+off),(rim-off,.006-off),
                             (rim*.61,.002),(inner+off,.009-off)):
                    t=z+dz+side*.002
                    cx,breadth,level,_=section(t)
                    slab.append(pt(cx+side*min(x,breadth*.971),h+level,t))
                shell.append(slab)
            c.loft(shell,None,3,.61+.055*(j%2))
    for side in (-1,1):
        def rail(z,y,k):
            mid,width,base,top=section(z)
            return pt(mid+side*k*width,y,z)
        # An asymmetric quarter panel, ankle stays and turn-up at the back.
        up=[rail(z,y,k) for z,y,k in [
            (-.202,.043,.86),(-.188,.055,.96),(-.166,.059,1.01),(-.144,.064,1.025),
            (-.121,.071,1.034),(-.098,.084,1.043),(-.083,.097,1.052)]]
        c.tape(up,.018,None,5,.78,axis=(0,1,0))
        over=[rail(z,y,k) for z,y,k in [
            (-.119,.035,.961),(-.116,.05,1.01),(-.097,.07,1.06),
            (-.077,.089,1.037),(-.066,.116,.945)]]
        c.tape(over,.011,None,0,.75,axis=(0,0,1))
        seam=[rail(z,y,k) for z,y,k in [
            (-.025,.038,.963),(-.014,.06,.995),(.008,.073,.88),
            (.027,.091,.69),(.04,.097,.45)]]
        c.tape(seam,.009,None,5,.92,axis=(0,0,1))
    # The lace goes over an eyelet on one side and under on the other.
    def tie(z,t,over):
        mid,width,base,top=section(z)
        return pt(mid+width*.49*t,top+.006+over*.004-.008*abs(t)**1.56,z)
    levels=[.044,.025,.005,-.011,-.027]
    for side in (1,-1):
        c.tape([tie(z,side,0) for z in levels],.012,None,0,.69)
        for i,(a,b) in enumerate(zip(levels,levels[1:])):
            path=[tie(a+(b-a)*v,side*(1.-2.*v),.25+.5*(side==1)) for v in (0.,.24,.5,.76,1.)]
            c.tape(path,.0057,None,2,.78,axis=(0.,0.,1.))
    c.tape([pt(.16,.032,-.207),pt(.162,.049,-.212),pt(.163,.087,-.208),
            pt(.165,.11,-.207),pt(.166,.13,-.195)],.019,None,0,.74)
