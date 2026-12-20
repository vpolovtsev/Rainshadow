"""[FICTIONAL] Four patrol wheel studies and one rack-mounted spare.

The low camera sees the cast hub, pressed dish, stud seats, valve,
vents, sidewall ribs, crown and returning tread at the shoulder.
Contact, steering, tyre damage and loose bands use the same bind shape.
"""
from math import sin, cos, tau
import numpy as np

from detail import Detail, rgb
from export import Exhibit
from tyre import skin, vent, lug, point, SOFT, IRON, DARK
from roadwheels import rim, nuts, roll, SMOKE, STEEL, BRONZE


def split(a):
    # Ochre split rim, dark stud strip and the broad weather cap.
    c=rgb('987e5c')
    rim(a,c,c*1.228)
    a.turned((0,0,0),[(.308,.49,c),(.339,.482,c*1.1),(.331,.456,c*.88),
       (.304,.437,c*.93),(.302,.39,c),(.336,.366,c*.812),(.341,.346,c*1.17),
       (.326,.334,c),(.311,.315,c*.512),(.311,.245,SMOKE),
       (.392,.241,c*.591),(.43,.208,c),(.445,.197,c*1.23),(.451,.0,c)],56)
    nuts(a,20,.41,.306,.0218,c*.863,.042,False)
    nuts(a,10,.285,.315,.032,IRON,.15)
    nuts(a,6,.164,.445,.018,c*.669,.131,False)
    a.turned((0,0,0),[(.452,.101,c*.971),(.459,.096,c*1.13),(.464,.0,c)],27)
    for s in (0.,tau/2):
        a.case(point(.427,.233,s),(.074,.113,.041),c,.009,roll(s))


def painted(a):
    # A painted saucer with five dark scallops and a projecting centre.
    c=rgb('626548')
    rim(a,c,c*1.18)
    a.turned((0,0,0),[(.326,.489,c),(.296,.425,c*.712),(.288,.418,c*1.1),
       (.293,.32,c),(.321,.306,c*1.1),(.319,.188,c*.94),(.358,.181,SMOKE),
       (.412,.161,c),(.421,.144,c*1.21),(.422,.0,c)],56)
    for i in range(5):
        phi=tau*i/5
        o=point(.289,.383,phi)
        a.turned(o,[(-.004,.063,c),(.019,.068,c*1.23),(.023,.058,SMOKE),
                    (.024,.049,DARK*.45),(.024,.0,DARK*.36)],19,roll(phi))
        for d in [-.213,.213]:
            a.case(point(.301,.382,phi+d),(.041,.123,.039),c,.007,roll(phi+d))
    nuts(a,10,.246,.322,.032,IRON*.84,.162)
    nuts(a,6,.122,.421,.022,SMOKE,.0,False)
    a.turned((0,0,0),[(.421,.082,c),(.449,.078,c),(.451,.0,c*.84)],10)
    a.rod(point(.457,.073,1.168),point(.446,.268,1.275),.017,DARK,7)
    a.rod(point(.446,.268,1.275),point(.411,.483,1.222),.012,IRON,7)


def recessed(a):
    # Recessed black dish and wide dished hump. A short hose crosses the
    # boss from the outer lip to the two-piece central housing.
    c=rgb('3f4139')
    rim(a,c,IRON*.844)
    a.turned((0,0,0),[(.324,.493,c),(.349,.472,c*1.146),(.347,.431,c),
       (.308,.415,c*.964),(.149,.375,SMOKE*.711),(.147,.331,c*.78),(.197,.318,c),
       (.269,.304,c*1.131),(.269,.219,c),(.288,.213,SMOKE),(.324,.2,c),
       (.421,.15,c*.941),(.442,.135,c*1.24),(.448,.0,c)],64)
    nuts(a,16,.455,.351,.021,IRON*.686,.11,False)
    nuts(a,8,.263,.269,.037,IRON,.091)
    nuts(a,6,.118,.445,.019,STEEL*.55,.114,False)
    a.turned((0,0,0),[(.446,.081,c),(.482,.078,IRON*.66),(.49,.0,c)],12)
    for phi in [.36,.36+tau/2]:
        a.case(point(.481,.064,phi),(.084,.117,.078),c,.011,roll(phi))
    p=point(.479,.117,.36)
    q=point(.417,.261,.492)
    a.rod(p,q,.023,IRON*.619)
    a.rod(q,point(.379,.447,.618),.017,DARK)
    a.rod(point(.459,.298,.469),point(.349,.448,.507),.016,c)


def cutouts(a):
    # Light scalloped plate, open vents and a dark stepped hub.
    c=rgb('aea99d')
    rim(a,c,STEEL*1.127)
    for i in range(10):
        first=len(a.parts)
        vent(a,i*tau/10)
        for j in range(first,len(a.parts)):
            a.colours[j]*=np.array([1.56,1.681,1.906])
    a.turned((0,0,0),[(.275,.307,c),(.302,.294,c*1.11),(.307,.197,c),
       (.311,.189,c*.8),(.311,.175,IRON),(.358,.169,SMOKE),(.377,.132,SMOKE),
       (.464,.124,IRON*.744),(.473,.111,IRON),(.474,.0,SMOKE)],56)
    nuts(a,10,.243,.308,.035,SMOKE,.315)
    nuts(a,6,.102,.474,.018,STEEL*.878,.0,False)
    a.turned((0,0,0),[(.474,.064,IRON),(.477,.056,BRONZE),(.481,.0,IRON)],12)
    a.case((.48,.021,.006),(.034,.058,.057),SMOKE,.007)


def tread(a,key):
    count={130:34,131:31,132:24,133:36}[key]
    pitch=tau/count
    for i in range(count):
        angle=(i+.019*sin(i*1.924))*pitch
        for s in [-1,1]:
            def row(points,phase,height):
                q=[(x*s,(z+phase)*pitch) for x,z in points]
                if s<0: q.reverse()
                tone=SOFT*(.984+.069*sin(i*7.96+s))
                lug(a,angle,q,.913,height+.0018*cos(i*.64),tone)
            if key==130:
                row([(.016,.272),(.103,.366),(.245,.211),(.218,-.352),
                     (.137,-.384),(.027,-.211)],s*.154,.999)
                row([(.251,.187),(.383,.327),(.503,.219),(.519,-.256),
                     (.398,-.312),(.334,-.396),(.262,-.249)],s*.183,.991)
            elif key==131:
                row([(.012,.184),(.116,.309),(.166,.283),(.344,.143),(.415,.163),
                     (.492,.051),(.507,-.336),(.411,-.426),(.253,-.222),
                     (.127,-.289),(.03,-.201)],s*.21,.998)
            elif key==132:
                row([(.004,.382),(.117,.381),(.193,.239),(.31,.176),
                     (.375,.215),(.502,.123),(.5,-.296),(.401,-.414),
                     (.253,-.219),(.113,-.172),(.018,.012)],s*.207,.998)
                row([(.202,.449),(.273,.562),(.463,.469),(.452,.275),
                     (.304,.312)],s*.232,.98)
            else:
                row([(.017,.182),(.131,.381),(.241,.227),(.239,-.293),
                     (.121,-.47),(.041,-.262)],s*.118,.999)
                row([(.264,.343),(.349,.394),(.466,.285),(.49,.154),
                     (.495,-.352),(.409,-.379),(.281,-.182)],s*.16,.99)
        if i%2==0:
            phi=angle+pitch*.052
            a.case(point(.494,.772,phi),(.025,.123,.016),SOFT*1.04,.002,roll(phi))
    # Fine moulded bands follow the sidewall. Shallow relief reads as
    # wear without stamping baked text across a moving low-detail tyre.
    for x,r in [(.491,.673),(.484,.833)]:
        a.turned((0,0,0),[(x,r-.009,SOFT*.98),(x+.01,r-.004,SOFT*1.28),
                            (x+.009,r+.003,SOFT*1.134),(x,r+.01,SOFT*.76)],80)


def wheel(key):
    art=Detail()
    [split,painted,recessed,cutouts][key-130](art)
    skin(art)
    tread(art,key)
    return art


def build(key):
    art=wheel(key)
    out=Exhibit('tyre%d'%key)
    art.surface(out,'wheel',False)
    out.write()
    print('Wheel',key,sum(len(p.faces) for p in art.parts),'triangles',flush=True)


if __name__=='__main__':
    for k in range(130,134):
        build(k)
