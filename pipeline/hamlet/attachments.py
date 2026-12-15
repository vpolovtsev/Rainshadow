"""[FICTIONAL] Regional roof and entrance geometry. Source coordinates follow fabric.py.
Build with python -B pipeline/hamlet/attachments.py then run pack.gd -- fittings.
"""
from pathlib import Path
import os
from math import pi
os.environ['RAINSHADOW_HAMLET']=str(Path(__file__).resolve().parents[2]/'.work/fittings')
from fabric import (Fabric, BRICK, OAK, LIME, SLATE, IRON, RUST, STONE, TAR, METAL,
                    WHITE, ZINC, BLACK, RAIL, STEEL, RUSSET, OIL, NAT, dark)


def cupola(b,x,y,large):
    # Ventilation grille, weathered flashing and folded ridge cap.
    size=.69 if large else .49
    with b.at(x,y,0):
        b.box(0,-.118,0,size*2,.85,size*2,BRICK)
        b.box(0,.26,0,size*2+.19,.115,size*2+.19,RUST,ZINC,METAL)
        b.box(0,.69,0,size*1.96,.83,size*1.96,TAR,BLACK)
        for j in range(4):
            with b.at(turn=j*pi/2):
                b.box(-size,.69,-size,.102,.86,.106,LIME,WHITE)
                for k in range(6):
                    b.box(0,.39+k*.123,-size,2*size-.08,.058,.12,OAK,RAIL)
                z=size+.163
                b.face([(-z,1.11,-z),(z,1.11,-z),(0,1.73,0)],SLATE,STEEL,both=True)
                b.beam((-z,1.1,-z),(0,1.74,0),.047,.052,RUST,ZINC)
                b.box(0,1.069,-z,2*z,.103,.06,LIME,WHITE)
        b.rod((0,1.72,0),(0,2.2,0),.032,RUST,RAIL)
        b.rod((-.38,2.05,0),(.39,2.05,0),.019,RUST,RAIL)
        b.face([(-.4,1.969,0),(-.186,2.057,0),(-.4,2.166,0)],RUST,RUSSET,both=True)


def woodshed(b,w,d,side):
    # A shallow rack against the gable keeps the existing porch walk clear.
    with b.at(side*w*.5,0,-.19*d,side*pi*.5):
        for x in [-1.11,1.11]:
            b.box(x,.74,-.821,.117,2.69,.114,OAK)
            b.beam((x,1.53,-.82),(x,2.28,-.08),.115,.133,OAK)
            b.beam((x,2.27,-.01),(x,1.954,-1.067),.112,.123,OAK)
        b.box(0,.17,-.42,2.38,.146,.873,OAK)
        b.box(0,1.98,-.857,2.39,.117,.115,OAK)
        b.face([(-1.31,2.351,.027),(1.31,2.351,.027),(1.31,2.011,-1.13),(-1.31,2.011,-1.13)],IRON,ZINC,both=True)
        for k in range(11):
            x=k*.258-1.29
            b.beam((x,2.365,.0),(x,2.024,-1.13),.028,.04,RUST,RAIL)
        for j in range(6):
            for i in range(8-j//4):
                if j>3 and b.r.random()<.14: continue
                x=-.873+i*.235+(j%2)*.092
                y=.348+.199*j+b.r.uniform(-.012,.012)
                z=b.r.uniform(-.97,-.84)
                r=b.r.uniform(.095,.117)
                b.rod((x,y,z),(x,y,-.16),r,OAK,(.41,.33,.29),6)
                b.rod((x,y,z-.006),(x,y,z),r*.8,LIME,(.68,.501,.327),6)
        b.beam((-.69,.223,-1.04),(.51,1.632,-.94),.093,.054,OAK)


def vestibule(b,d,alt):
    # The original animated door and step stay reachable under a storm porch.
    accent=STEEL if alt else RUSSET
    with b.at(0,0,-.5*d):
        for side in [-1,1]:
            for z in [-.046,-1.47]:
                b.box(1.193*side,1.355,z,.142,3.07,.156,OAK,WHITE)
            b.box(1.18*side,.39,-.722,.137,1.49,1.47,IRON,accent)
            b.box(1.18*side,1.867,-.746,.077,1.42,1.421,TAR,(.44,.613,.75))
            for z in [-.83,-.451]:
                b.box(1.191*side,1.865,z,.111,1.44,.067,LIME,WHITE)
            for y in [1.108,1.791,2.52]:
                b.box(1.191*side,y,-.744,.147,.086,1.536,LIME,WHITE)
            b.box(1.18*side,2.708,-.72,.138,.356,1.501,IRON,accent)
            x=side*1.437
            b.face([(0,3.73,.034),(x,2.819,.034),(x,2.819,-1.736),(0,3.73,-1.736)],IRON,ZINC,both=True)
            b.beam((0,3.738,-1.74),(x,2.814,-1.74),.118,.128,LIME,WHITE)
            for j in range(1,7):
                f=j/7
                b.box(x*f,3.73-.91*f,.0-.85,.039,.055,1.8,RUST,RAIL)
        b.face([(-1.28,2.83,-1.50),(1.28,2.83,-1.50),(0,3.656,-1.50)],OAK,accent,both=True)
        b.box(0,2.866,-1.497,2.613,.155,.168,LIME,WHITE)
        b.box(0,3.693,-.86,.154,.198,1.83,RUST,ZINC)
        for i in range(3):
            b.box(0,3.021+.115*i,-1.544,.512,.047,.119,LIME,WHITE)

def shelter(b,w,d,t,alt):
    # Open roof terrace with timber posts, reed courses and slatted sides.
    shade=(.84,.674,.419) if alt else (.76,.571,.362)
    with b.at(-.186*w,t+.11,.232*d):
        for x in [-1.664,1.664]:
            for z in [-1.041,1.041]:
                b.box(x,1.146,z,.119,2.34,.118,OAK)
                b.box(x,.167,z,.232,.364,.228,STONE)
                b.beam((x,1.718,z),(x*.713,2.256,z),.083,.091,OAK)
            b.box(x,2.313,0,.139,.14,2.56,OAK)
        for z in [-1.041,1.041]:
            b.box(0,2.194,z,3.78,.137,.148,OAK)
        for k in range(19):
            z=-1.191+k*.132
            b.box(0,2.425,z,3.761+b.r.uniform(-.14,.07),.089,.088,OAK,dark(shade,b.r.uniform(.87,1.16)))
        for k in range(15):
            b.box(0,.441+.113*k,1.055,3.32,.089,.077,OAK,shade)
        b.box(0,.227,.572,2.86,.43,.644,LIME,(.76,.62,.46))
        if alt:
            for k in range(7):
                b.box(-1.632,.719+.17*k,0,.084,.087,2.094,OAK)


def wind_tower(b,w,d,t):
    # Recessed louvers and cap, with a narrow shadow gap between courses.
    with b.at(.307*w,t+.083,.277*d):
        sand=(.93,.795,.609)
        b.box(0,1.267,0,1.374,2.615,1.287,LIME,sand)
        b.box(0,2.526,0,1.59,.158,1.535,STONE,NAT)
        b.box(0,2.621,0,1.44,.077,1.382,TAR,OIL)
        b.box(0,2.777,0,1.566,.201,1.48,LIME,sand)
        for i in range(4):
            with b.at(turn=i*pi/2):
                b.box(0,1.928,-.686,1.071,.964,.077,TAR,BLACK)
                for x in [-.51,0,.51]:
                    b.box(x,1.95,-.733,.097,1.06,.149,LIME,sand)
                b.box(0,1.429,-.742,1.23,.089,.179,LIME,sand)


def collector(b,w,d,t,side):
    # Two rows of glazed panels, small raised seams and rack shadows.
    with b.at(-.145*w,t+.16,.242*d):
        for x in [-2.082,-.642,.644,2.083]:
            b.box(x,.513,.709,.087,.99,.079,RUST,ZINC,METAL)
            b.box(x,.118,-.771,.078,.265,.078,RUST,RAIL,METAL)
            b.beam((x,.201,-.88),(x,1.018,.864),.109,.075,RUST,ZINC)
        for i in range(4):
            left=i*1.11-2.207
            right=left+1.089
            for k in range(2):
                z=-.857+.862*k
                h=.288+.403*k
                b.face([(left,h,z),(right,h,z),(right,h+.39,z+.829),(left,h+.39,z+.829)],TAR,(.294,.468,.799),fx=METAL,both=True)
                b.beam((left,h+.01,z),(right,h+.01,z),.029,.041,RUST,ZINC)
                b.beam((left,h+.013,z),(left,h+.399,z+.84),.036,.03,RUST,ZINC)
        b.box(0,1.085,.841,4.52,.065,.081,RUST,ZINC)
        b.box(0,.276,-.881,4.514,.084,.085,RUST,ZINC)
        b.box(2.544,.384,.37,.334,.775,.749,LIME,RAIL)
        b.rod((2.489,.692,.55),(2.204,.719,.55),.052,RUST,RAIL)
        if side:
            for i in [-1,1]:
                x=.41*w*i
                b.box(x,.467,0,.867,.964,1.167,IRON,ZINC)
                for j in range(6):
                    b.box(x,.164+j*.122,-.595,.769,.067,.105,RUST,RAIL)


def tank(b,w,d,t):
    # Riveted rooftop water cistern on a braced steel rack.
    with b.at(-w*.265,t+.129,d*.233):
        for j in range(4):
            with b.at(turn=pi*.5*j):
                b.box(.766,.639,.766,.126,1.343,.121,RUST,RAIL)
                b.beam((-.753,.051,.766),(.753,1.266,.766),.067,.065,RUST,RAIL)
        b.box(0,1.349,0,2.307,.186,2.26,RUST,RAIL)
        b.rod((0,1.429,0),(0,3.17,0),1.057,OAK,(.831,.769,.654),24)
        for y in [1.56,2.012,2.839,3.067]:
            b.rod((0,y-.034,0),(0,y+.039,0),1.071,RUST,RAIL,24,fx=METAL)
        b.rod((0,3.187,0),(0,3.69,0),1.155,RUST,STEEL,24,end=.083)
        b.rod((1.27,.078,0),(1.27,2.814,0),.081,RUST,RAIL)
        b.rod((1.27,2.814,0),(.98,2.814,0),.091,RUST,RAIL)

def compile_all():
    for i, (key,w,d,n,rise) in enumerate([
        ('chapel',10.8,7.7,2,2.21),('byre',8.9,6.5,1,1.85),('stone',11.8,7.3,1,2.38),
        ('pine',8.4,6.3,1,2.39),('birch',10.6,6.2,2,2.98),('timber',7.3,5.7,1,1.61),
        ('estate',16.1,11.4,4,0),('flats',13.5,9.1,3,0),
        ('adobe',10.1,7.8,1,0),('sand',12.1,7.4,2,0),
        ('lodge',11.9,8.8,2,3.73),('tin',7.8,6.5,1,1.41)]):
        t=.29+n*2.98
        for variant in range(2):
            b=Fabric(3137+i*13+variant,True)
            if i<3:
                cupola(b,0,t+rise-.07,variant)
            elif i<6:
                woodshed(b,w,d,1 if variant else -1)
                for x in [-w*.5,w*.5]:
                    for j in range(n*10):
                        y=.45+.294*j
                        b.rod((x,y,-d*.5-.225),(x,y,-d*.5+.145),.131,OAK,(.636,.493,.349),7)
            elif i<8:
                if variant: tank(b,w,d,t)
                else: collector(b,w,d,t,key=='estate')
            elif i<10:
                if variant: wind_tower(b,w,d,t)
                else: shelter(b,w,d,t,key=='adobe')
            else:
                vestibule(b,d,variant)
                sign=1 if variant else -1
                for x in [w*.327,-w*.327]:
                    b.rod((x-1.19,t+.055,-.5*d-.137),(x+1.19,t+.055,-.5*d-.137),.063,RUST,RAIL)
                x,z=sign*(w*.5+.18),d*.28
                b.rod((x,.18,z),(x,t+rise+1.12,z),.117,RUST,ZINC,9)
                for j in range(n*3+1):
                    b.rod((x,.694+j*.897,z),(sign*w*.496,.694+j*.897,z),.05,RUST,RAIL,5)
                b.rod((x,t+rise+1.121,z),(x,t+rise+1.247,z),.218,RUST,ZINC,9,end=.049)
            b.save(key+str(variant))
    print('Generated 24 regional attachments')


if __name__=='__main__':
    compile_all()
