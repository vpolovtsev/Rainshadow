# [FICTIONAL] Rubble and partial walls follow the game destruction stages.
from works import *


def lamp():
    b = Fabric(6)
    b.rod((0,-.43,0),(0,.38,0),.148,STONE,WHITE,8,end=.124)
    b.rod((0,.35,0),(0,5.92,0),.092,LIME,RAIL,8,end=.053)
    b.rod((0,5.87,0),(0,6.41,-.332),.056,LIME,RAIL,7)
    b.rod((0,6.405,-.325),(0,6.64,-1.6),.054,LIME,RAIL,7)
    b.box(0,6.599,-1.81,.36,.152,.756,LIME,RAIL)
    b.box(0,6.507,-1.83,.29,.087,.657,LIME,WHITE,BULB)
    b.box(0,.93,0,.182,.244,.157,RUST)
    b.box(0,1.42,0,.161,.153,.161,LIME,WHITE)
    return b


def utility():
    b = Fabric(341)
    b.rod((0,-.6,0),(0,7.86,0),.158,OAK,WHITE,9,end=.102)
    b.box(0,7.6,0,2.04,.124,.146,RUST)
    for x in (-.86,.86):
        b.rod((x,7.576,0),(x,7.94,0),.061,LIME,WHITE,7)
        b.rod((x,7.783,0),(x,7.849,0),.103,LIME,RAIL,8)
        b.beam((x*.68,7.6,0),(0,7.19,0),.053,.056,RUST)
    b.rod((0,6.04,.33),(0,6.98,.33),.255,LIME,ZINC,10)
    b.rod((0,6.966,.33),(0,7.02,.33),.292,LIME,OIL,10)
    for h in (6.089,6.735):
        b.box(0,h,.191,.506,.079,.394,RUST,RAIL)
    b.box(0,6.681,-.132,.281,.219,.148,LIME,BLACK)
    for k in range(15):
        def loop(i):
            return (.216*cos(i*2*pi/15),6.451+.216*sin(i*2*pi/15),-.217)
        b.rod(loop(k),loop(k+1),.023,LIME,BLACK,4,caps=False)
    b.rod((0,.62,-.166),(0,6.611,-.136),.019,RUST,OIL,4)
    b.box(0,1.036,-.174,.244,.417,.158,RUST,RAIL)
    b.box(0,1.75,-.115,.172,.23,.061,LIME,GOLD)
    return b


def sign(k):
    b = Fabric(320)
    b.rod((0,-.37,0),(0,2.52,0),.041,LIME,ZINC,7)
    b.label(0,2.19,-.078,1.58,k)
    if k==9:
        b.label(0,1.75,-.078,1.51,10)
    return b


def gate():
    b = Fabric(813)
    for i in (-1,1):
        with b.at(i*2.85,0,0):
            for x in (-1.57,1.57):
                b.box(x,.36,0,.18,1.61,.177,BRICK)
                b.box(x,1.206,0,.22,.103,.22,STONE)
            for j in (0,1):
                b.box(0,.29+j*.48,0,3.23,.12,.069,OAK)
            for j in range(13):
                y = b.r.uniform(.92,1.06)
                x = (j-6)*.228
                tint = dark(WHITE,b.r.uniform(.637,.963))
                b.box(x,y*.42,-.06,.153,y*1.19,.067,OAK,tint)
                b.face([(x-.076,y,-.093),(x+.076,y,-.093),(x,y+.127,-.093)],OAK,tint,both=True)
                if j%3==0:
                    b.box(x,.783,-.103,.024,.024,.022,RUST)
    b.box(-1.29,1.18,-.13,.35,.28,.214,LIME,RUSSET)
    b.box(-1.29,1.22,-.24,.28,.023,.026,LIME,BLACK)
    return b


def yard(k):
    b = Fabric(693+k)
    if k==0:
        for i in (-1,1):
            with b.at(i*.68,0,0,turn=b.r.uniform(-.14,.14)):
                pallet(b)
        with b.at(0,0,1.04):
            barrel(b,STEEL)
    elif k==1:
        for i in range(3):
            with b.at(.735*i-.735,0,b.r.uniform(-.116,.126),b.r.uniform(-.139,.076)):
                b.box(0,.58,0,.576,.923,.64,LIME,[OIL,GREEN,STEEL][i])
                b.box(0,1.07,0,.619,.12,.718,LIME,RAIL)
                b.box(0,.77,-.334,.175,.14,.041,LIME,WHITE)
                b.rod((-.335,.116,.2),(.335,.116,.2),.116,RUST,BLACK,9)
                for s in (-1,1):
                    b.box(s*.246,.586,-.322,.022,.774,.071,LIME,OIL)
                    b.box(s*.191,.987,.375,.061,.093,.148,RUST,RAIL)
                b.rod((-.24,1.054,.427),(.24,1.054,.427),.034,LIME,BLACK,7)
    else:
        # Clothes line: individual hanging towels on a soft catenary, pegged hems.
        for x in (-1.66,1.66):
            b.rod((x,-.29,0),(x,1.94,0),.052,OAK,WHITE,6)
            b.rod((x,1.853,0),(0,1.7,0),.012,LIME,RAIL,4)
        for j in range(5):
            x = j*.57-1.27
            y = 1.68+.088*abs(x)
            z = b.r.uniform(.04,.28)
            h = b.r.uniform(.56,1.03)
            for k in range(6):
                def hem(t,base):
                    return x+.45*t,y-(h*(1-.09*t) if base else 0),(.082*t+z if base else 0)+.032*sin(t*13+j)
                a,c = k/6,(k+1)/6
                b.face([hem(a,1),hem(c,1),hem(c,0),hem(a,0)],LIME,
                       [WHITE,STEEL,GREEN,RUSSET,WHITE][j],both=True)
            for u in (.053,.391):
                b.box(x+u,y,0,.021,.106,.054,OAK)
    return b


def rubble(seed, breach):
    # Normalized to a 10x8 m foundation. A partial collapse stops at the
    # intact rear half and exposes burnt framing and irregular fallen courses.
    b = Fabric(seed)
    z0,z1 = -3.82,(-.08 if breach else 3.82)
    for i in range(41 if breach else 65):
        x,z = b.r.uniform(-4.68,4.68),b.r.uniform(z0,z1)
        r = b.r.uniform(.16,.63)
        h = b.r.uniform(.09,.42)
        if breach and z>-.8:
            h += b.r.uniform(.41,1.33)
        with b.at(x,-.16,z,b.r.uniform(-pi,pi)):
            b.rod((0,0,0),(b.r.uniform(-.11,.11),h+.12,0),r,b.r.choice([SOIL,STONE,BRICK,SLATE]),
                  dark(NAT,b.r.uniform(.31,.76)),b.r.randint(4,6),end=r*.62)
    for i in range(13):
        x=b.r.uniform(-3.4,3.4)
        z=b.r.uniform(z0+.54,z1-.54)
        b.beam((x-1,.04,z-.41),(x+1,b.r.uniform(.12,.54),z+.42),.155,.176,OAK,RAIL)
    # Thin remnants of brick courses, slate slivers and floorboards are more
    # numerous than the large broken masses beneath them.
    for i in range(52):
        x,z = b.r.uniform(-4.71,4.71),b.r.uniform(z0+.25,z1-.29)
        with b.at(x,0,z,b.r.uniform(-pi,pi)):
            m = b.r.choice([SLATE,BRICK,STONE,OAK])
            run = b.r.uniform(.206,.638)
            b.beam((-run*.47,.033,-.079),(run*.47,b.r.uniform(.063,.286),.014),
                   .172,.044 if m==SLATE else .112,m,dark(NAT,b.r.uniform(.438,.746)))
    if breach:
        for x in [-4.5,-1.46,2.71,4.51]:
            b.beam((x,.15,-1.17),(x*.89,b.r.uniform(1.57,2.76),.064),.12,.176,OAK,BLACK)
    return b
