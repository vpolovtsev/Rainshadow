"""[FICTIONAL] The shared wheeled profile in unit radius and unit width.
Author the casing and the independent vented dish. Local X faces out.
Run from the project root, reimport, then run tyre_skin.gd headless.
"""
from math import sin, cos, tau, pi
import numpy as np
from scipy.spatial.transform import Rotation

from source import Panel
from detail import Detail, rgb
from export import Exhibit

SOFT=rgb('292929')
LIP=rgb('9a927a')
DISH=rgb('867e68')
IRON=rgb('62605b')
DARK=rgb('282727')


def point(x,r,phi):
    return np.array([x,r*cos(phi),r*sin(phi)])


def inside(art,center,section,N=64):
    """A continuous, curved cross section. Preserve hard turns at the lip."""
    a=np.arange(N)*tau/N
    p=np.c_[np.zeros(N),np.cos(a),np.sin(a)]
    q=np.array([[x,y] for x,y,_ in section])
    delta=q[1:]-q[:-1]
    delta/=np.linalg.norm(delta,axis=1)[:,None]
    tangents=np.concatenate([delta[:1],delta[:-1]+delta[1:],delta[-1:]])
    tangents/=np.linalg.norm(tangents,axis=1)[:,None]
    xyz=[]
    ns=[]
    color=[]
    for (x,r,paint),(dx,dr) in zip(section,tangents):
        xyz.extend(center+p*r+[x,0.,0.])
        ns.extend(p*dx+[-dr,0.,0.])
        color.extend([paint]*N)
    indexes=np.arange((len(section)-1)*N)
    right=indexes//N*N+(indexes+1)%N
    tris=np.vstack([np.c_[indexes,right,right+N],np.c_[indexes,right+N,indexes+N]])
    xyz=np.array(xyz)
    art.parts.append(Panel(xyz,np.array(ns),xyz[:,1:],tris,0))
    art.colours.append(np.array(color))


def skin(art):
    # Sidewall curves out to meet the shoulder. A small ledge at the bead
    # casts a narrow shadow on the flange even in the long camera.
    inside(art,np.zeros(3),[
        (-.435,.556,SOFT*.69),(-.456,.601,SOFT*.57),(-.492,.675,SOFT*.81),
        (-.505,.77,SOFT),(-.482,.857,SOFT),(-.425,.918,SOFT*.94),
        (-.334,.934,SOFT*.67),(-.156,.942,SOFT*.78),(.164,.944,SOFT*.74),
        (.329,.936,SOFT*.74),(.429,.91,SOFT*.96),(.467,.867,SOFT),
        (.491,.814,SOFT*1.16),(.504,.757,SOFT*1.07),(.505,.701,SOFT),
        (.493,.663,SOFT*.97),(.482,.638,SOFT*1.03),(.491,.626,SOFT*1.42),
        (.483,.614,SOFT*.82),(.456,.586,SOFT*.63),(.466,.562,DARK*.5)
    ],96)


def lug(art,angle,outline,base,roof,shade):
    # Each pitch bends around the crown. Separate the mould parting line,
    # sloping side and shallow chamfer. The outside rows turn downwards.
    profile=np.array(outline)
    mean=profile.mean(axis=0)
    def contour(h,g):
        out=[]
        for x,z in (mean+(profile-mean)*g):
            f=max(0.,(abs(x)-.341)*6.4)
            fall=.088*f*f
            u=angle+z
            out.append(point(x,h-fall,u))
        return np.array(out)
    bottom=contour(base,1.074)
    side=contour(roof-.011,1.)
    top=contour(roof,.91)
    art.loft(bottom,side,shade*.73)
    art.loft(side,top,shade*1.09)
    mid=contour(roof,.0)[0]
    for i in range(len(top)):
        art.face([mid,top[i-1],top[i]],shade)
        # Moulded lug tops roll over the shoulder as one continuous
        # surface. Keep the distinct chamfer on the cut edge.
        panel=art.parts[-1]
        xyz=panel.position
        s=np.maximum(0.,np.abs(xyz[:,0])-.341)
        panel.normal=xyz.copy()
        panel.normal[:,0]=7.21*s*np.sign(xyz[:,0])
        panel.normal/=np.linalg.norm(panel.normal,axis=1)[:,None]


def blocks(art):
    # The three courses interlock. Two narrow shoulders take small
    # alternate gaps, and the centre bar changes direction each pitch.
    for i in range(32):
        a=(i+.018*sin(i*2.342))*tau/32
        flip=1. if i%2 else -1.
        fall=.0037*sin(6.262*i)+.003*cos(i*4.32)
        for sign in [-1.,1.]:
            width=.017*flip
            # Clockwise in the axle / circumference plane.
            lugs=[(.144+width,.037),(.196,.078),(.298,.072),(.404,.088),(.47,.068),
                  (.497,.034),(.497,-.048),(.422,-.063),(.307,-.041),(.244,-.062),
                  (.184+width,-.046)]
            lugs=[(x*sign,z+.008*sign) for x,z in lugs]
            if sign<0: lugs.reverse()
            lug(art,a+.029*sign,lugs,.915,.992+fall+.0029*sin(i*1.81+sign),SOFT*(.943+.072*cos(2.49*i)))
        center=[(-.135,.043),(-.063,.081),(.083,.048),(.115,.005),
                (.132,-.064),(.044,-.077),(-.088,-.043),(-.134,-.027)]
        if flip<0: center=[(-x,z) for x,z in reversed(center)]
        lug(art,a+.078,center,.917,.999+fall,SOFT*1.033)


def vent(art,theta):
    # A small, tapered mouth. The aperture reaches the hollow inside of
    # the wheel, so the far lip and the shadow are visible through it.
    near=[]
    edge=[]
    wall=[]
    hole=[]
    size=16
    for k in range(size):
        phi=tau*k/size
        x=cos(phi)
        y=sin(phi)
        limit=max(abs(x),abs(y))
        u=x/limit
        v=y/limit
        outer=.391+.094*u
        near.append(point(.303+.023*u,outer,theta+pi*.1*v))
        edge.append(point(.310+.016*x,.393+.070*x,theta+.157*y))
        wall.append(point(.295+.017*x,.393+.062*x,theta+.145*y))
        hole.append(point(.226+.014*x,.393+.052*x,theta+.135*y))
    for k in range(size):
        for outer,inner,tone in [(near,edge,DISH*.886),
                                 (edge,wall,LIP*1.019),(wall,hole,IRON*.84)]:
            art.face([outer[k-1],outer[k],inner[k],inner[k-1]],tone)
            if outer is near:
                # One conical dish across all ten sectors. Only the
                # rolled edge of the aperture has a hard shading break.
                panel=art.parts[-1]
                q=panel.position
                r=np.linalg.norm(q[:,1:],axis=1)
                normals=np.ones_like(q)
                normals[:,1:]=-q[:,1:]*(.244/r)[:,None]
                panel.normal=normals/np.linalg.norm(normals,axis=1)[:,None]


def bolt(art,c,r,phi):
    origin=point(.363,c,phi)
    art.turned(origin,[(0.,r*1.28,IRON),(.019,r*1.28,IRON*1.1),(.023,r*1.17,LIP),(.023,0,DISH)],12)
    art.turned(origin,[(.023,r,DARK),(.056,r,IRON*1.43),(.061,r*.819,LIP),(.061,0,IRON)],
               6,Rotation.from_euler('x',phi*1.215).as_matrix())
    art.turned(origin,[(.061,r*.57,DARK),(.076,r*.57,IRON),(.079,r*.45,LIP),(.079,0,IRON*1.32)],10)


def rim(art):
    art.turned((0,0,0),[(-1.76,0,DARK),(-1.76,.153,DARK),(-.606,.164,DARK),
                         (-.475,.207,DARK),(-.435,.256,IRON),(.173,.26,DARK),(.256,.297,IRON),
                         (.285,.305,IRON),(.351,.291,DISH),(.37,.271,LIP),
                         (.371,.185,DISH),(.378,.169,IRON),(.388,.166,LIP),
                         (.416,.153,DISH),(.42,.126,DISH*.82),(.440,.121,IRON),
                         (.476,.105,DISH),(.487,.073,LIP),(.487,0,DISH)],64)
    art.turned((0,0,0),[(.329,.469,IRON),(.251,.47,DISH*.84),(-.41,.492,IRON),
                         (-.472,.506,IRON),(-.471,.556,IRON),(-.448,.56,IRON*.95),
                         (.455,.564,DISH),(.489,.568,DISH),(.506,.561,LIP),
                         (.507,.542,LIP),(.49,.531,IRON),(.47,.525,DISH),
                         (.437,.526,DISH),(.384,.509,DISH*.79),(.325,.482,DISH*.79),
                         (.324,.463,IRON)],96)
    for i in range(10):
        phi=i*tau/10
        vent(art,phi)
        bolt(art,.225,.036,phi+.313)
    for i in range(6):
        phi=i*tau/6+.181
        art.turned(point(.412,.139,phi),[(.0,.016,IRON),(.027,.016,DISH),(.029,0,IRON*1.4)],6)
    # A single dark stem catches a thin line of reflected sky.
    phi=2.144
    art.rod(point(.398,.52,phi),point(.452,.447,phi),.014,DARK,12)
    art.rod(point(.447,.456,phi),point(.465,.436,phi),.019,IRON,12)


def build():
    art=Detail()
    rim(art)
    skin(art)
    blocks(art)
    out=Exhibit('tyre')
    art.surface(out,'wheel',False)
    print('Tyre',sum(p.faces.shape[0] for p in art.parts),'triangles')
    out.write()


if __name__=='__main__':
    build()
