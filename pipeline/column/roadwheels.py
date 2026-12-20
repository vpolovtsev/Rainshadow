"""[FICTIONAL] Wheel studies for four road exteriors, in game coordinates.

Retain the bead shared by the damage, camera and contact rigs. The four
outer dishes, stud patterns and tread courses follow the photographed
silhouettes in reference/carriers. Run tyre_skin.gd -- 140 141 142 143
after importing to make a corresponding shed band and collapsed casing.
"""
from math import sin, cos, tau
import numpy as np
from scipy.spatial.transform import Rotation
from detail import Detail, rgb
from export import Exhibit
from tyre import skin, vent, lug, point, SOFT, IRON, DARK, LIP

SMOKE = rgb("383837")
STEEL = rgb("94958c")
NICKEL = rgb("c9c8bf")
BRONZE = rgb("6c4c37")


def roll(phi):
    return Rotation.from_euler('x',phi).as_matrix()


def nuts(a,n,d,base,r,c,phase=0.,washer=True):
    for i in range(n):
        phi = i*tau/n+phase
        o = point(base,d,phi)
        shade = c*(.972+.104*cos(phi*73.7))
        if washer:
            a.turned(o,[(-.36*r,r*1.24,IRON),(.32*r,1.24*r,shade*.634),
                        (.43*r,1.14*r,shade*.855),(.43*r,.87*r,shade*.847)],12)
        a.turned(o,[(.26*r if washer else -.29*r,r,DARK),(r*1.41,r,shade),
                    (r*1.61,.839*r,shade*1.177),(r*1.61,0.,shade*.751)],6,roll(phi*1.971))
        if washer:
            a.turned(o,[(1.61*r,r*.519,SMOKE),(2.07*r,.519*r,shade*.742),
                        (2.16*r,.433*r,shade),(2.16*r,0.,shade*.7)],8)


def rim(a,c,edge):
    # The rolled bead is common. Every outer face meets it at r=.487.
    a.turned((0,0,0),[(-1.61,0,DARK),(-1.61,.13,DARK),(-.659,.15,SMOKE),
                       (-.553,.216,SMOKE),(-.184,.307,DARK),(.041,.427,SMOKE),
                       (.127,.492,DARK)],48)
    a.turned((0,0,0),[(.324,.471,SMOKE),(.128,.491,SMOKE),(-.427,.489,SMOKE),
                       (-.463,.528,IRON),(-.471,.559,c*.91),(.451,.562,c*.87),
                       (.489,.568,c),(.506,.561,edge),(.507,.542,edge*.846),
                       (.486,.533,c*.879),(.417,.527,c*.937),(.327,.495,c),
                       (.326,.471,c*.632)],80)
    phi=2.723
    a.rod(point(.387,.52,phi),point(.459,.449,phi),.013,DARK)
    a.rod(point(.453,.458,phi),point(.477,.432,phi),.018,IRON)


def plated(a):
    # Dark, deep plate with two rows of silver hardware and a raised boss.
    rim(a,SMOKE,IRON*.721)
    a.turned((0,0,0),[(.305,.497,DARK),(.339,.476,SMOKE),(.351,.431,SMOKE*.81),
                       (.38,.414,SMOKE*1.17),(.401,.401,SMOKE),(.401,.383,IRON*.551),
                       (.389,.38,DARK),(.39,.307,SMOKE),(.411,.296,IRON*.39),
                       (.411,.268,SMOKE),(.434,.257,SMOKE*.844),(.434,.205,DARK),
                       (.481,.196,IRON),(.503,.185,IRON*1.124),(.503,.0,IRON)],64)
    nuts(a,20,.354,.395,.0316,NICKEL,.07)
    nuts(a,10,.241,.431,.034,NICKEL*.83,.127)
    nuts(a,6,.149,.5,.023,LIP,.06,False)
    a.case((.51,.0,.0),(.062,.192,.155),IRON,.013,roll(-.16))
    a.case((.547,.0,.0),(.032,.101,.079),SMOKE,.009,roll(-.16))
    a.rod(point(.467,.184,1.11),point(.517,.069,1.07),.021,DARK,10)
    for i in range(8):
        phi=i*tau/8
        a.case(point(.438,.432,phi),(.037,.041,.103),SMOKE,.008,roll(phi))


def drum(a):
    # Smooth stepped cap with a deep shadow channel to the outer rim.
    c=rgb("7d8869")
    rim(a,c,c*1.379)
    a.turned((0,0,0),[(.296,.497,c),(.249,.457,c*.72),(.173,.43,c*.53),
                       (.161,.396,SMOKE),(.161,.322,c*.483),(.234,.308,c*.731),
                       (.456,.289,c*.801),(.489,.271,c*1.1),(.49,.117,c),
                       (.479,.116,IRON),(.487,.089,SMOKE),
                       (.516,.084,c),(.516,.0,c*.794)],56)
    nuts(a,10,.366,.16,.032,c*.582)
    nuts(a,6,.079,.51,.019,IRON*1.212,.29,False)
    a.turned((0.,0.,0.),[(.519,.041,SMOKE),(.551,.04,IRON),(.551,0,SMOKE)],14)
    a.turned((0.,0.,0.),[(.416,.524,c),(.461,.523,c*.74),(.463,.505,c*.96),
                          (.433,.494,c*.611),(.412,.493,c*.692)],72)


def flanged(a):
    c=rgb("3d4140")
    rim(a,c,IRON)
    a.turned((0,0,0),[(.31,.49,c),(.239,.463,SMOKE),(.153,.422,SMOKE*.731),
                        (.162,.36,SMOKE*.653),(.211,.34,c*.774),(.211,.276,c),
                        (.251,.237,c*1.234),(.32,.204,c*.913),(.365,.199,BRONZE),
                        (.39,.177,c),(.39,.0,c*.932)],64)
    nuts(a,8,.29,.213,.039,IRON*.77,.223)
    nuts(a,6,.155,.393,.025,BRONZE,.19,False)
    a.turned((0.,0.,0.),[(.383,.12,c),(.445,.113,IRON*.584),(.462,.093,DARK),
                          (.467,.0,SMOKE)],10,roll(.127))
    for phi in [0.,tau/2]:
        a.case(point(.443,.115,phi),(.108,.137,.083),c,.013,roll(phi+.16))
    for i in range(5):
        phi=tau*i/5-.419
        a.turned(point(.252,.419,phi),[(.0,.049,SMOKE),(.029,.049,IRON*.47),(.033,0,DARK)],12)
    a.rod(point(.483,.01,.0),point(.318,.33,1.024),.018,DARK,10)
    a.rod(point(.318,.33,1.024),point(.325,.47,1.11),.018,SMOKE,10)


def enamel(a):
    # Bright commercial dish with real cutouts between the stud seats.
    c=rgb("b7b7aa")
    rim(a,c,STEEL)
    for i in range(10):
        vent(a,i*tau/10)
    a.turned((0.,0.,0.),[(.256,.306,c),(.306,.294,c),(.338,.273,c*1.124),
                          (.339,.176,c),(.329,.174,SMOKE),(.381,.146,STEEL),
                          (.438,.134,c*.81),(.449,.128,c),(.449,.0,STEEL)],56)
    nuts(a,10,.229,.337,.031,STEEL*.67,.319)
    nuts(a,6,.106,.446,.017,IRON,.089,False)
    a.turned((0,0,0),[(.447,.077,STEEL),(.474,.072,c),(.474,.0,c*.93)],28)


def treads(a,key):
    # Bevels break up the long cast shadow. A phase difference between
    # the two outside rows keeps the shoulder outline from strobing.
    count={140:43,141:22,142:26,143:38}[key]
    for i in range(count):
        pitch=tau/count
        angle=(i+.021*sin(1.891*i))*pitch
        flip=1 if i%2 else -1
        for s in [-1.,1.]:
            def course(outline,shift=0.,h=.998):
                q=[(x*s,(z+shift)*pitch) for x,z in outline]
                if s<0: q.reverse()
                lug(a,angle,q,.91,h+.0021*sin(i*.83),SOFT*(.934+.081*cos(i*9.423+s)))
            if key==140:
                course([(.009,.32),(.068,.448),(.226,.179),(.224,-.419),(.156,-.26),
                        (.027,-.117)],.126*s)
                course([(.256,.213),(.338,.347),(.487,.309),(.501,.16),
                        (.491,-.311),(.371,-.272),(.274,-.461)],.083*s,.992)
            elif key==141:
                course([(.027,.28),(.162,.366),(.283,.236),(.376,.198),(.486,.059),
                        (.508,-.277),(.452,-.363),(.351,-.317),(.26,-.191),(.139,-.128),
                        (.093,-.038),(.033,-.076)],.221*s)
            elif key==142:
                course([(.011,.397),(.209,.264),(.296,.053),(.404,.048),(.493,-.089),
                        (.5,-.41),(.368,-.388),(.307,-.429),(.193,-.19),(.015,-.073)],.177*s)
            else:
                course([(.118,.291),(.204,.366),(.295,.187),(.293,-.478),
                        (.187,-.364),(.123,-.429)],.113*s,.996)
                course([(.321,.289),(.409,.391),(.485,.326),(.482,-.346),
                        (.371,-.335),(.319,-.417)],.182*s,.992)
        if key==143:
            q=[(-.091,.27),(.009,.45),(.093,.31),(.087,-.386),(.01,-.32),(-.091,-.482)]
            lug(a,angle,[(x*flip,z*pitch*flip) for x,z in q],.917,.999,SOFT*1.074)


def build(key):
    wheel=Detail()
    [plated,drum,flanged,enamel][key-140](wheel)
    # Use the common tyre-to-wheel seam. Retain a unique tread in
    # the high and low LODs and in the broken tyre on the ground.
    skin(wheel)
    treads(wheel,key)
    out=Exhibit('tyre%d'%key)
    wheel.surface(out,'wheel',False)
    print('Tyre',key,sum(p.faces.shape[0] for p in wheel.parts),'triangles',flush=True)
    out.write()


if __name__=='__main__':
    for k in range(140,144):
        build(k)
