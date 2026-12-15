"""[FICTIONAL] Street furniture silhouettes for the five landscapes.
python -B pipeline/hamlet/furnishings.py
Pack from project root with the headless pack.gd script and -- roadside.
"""
from math import sin, cos, tau
from pathlib import Path
import os
from collections import defaultdict
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
os.environ.setdefault("RAINSHADOW_HAMLET", str(ROOT / ".work/road67"))
from fabric import (Fabric, LIME, RUST, OAK, STONE, WHITE, BLACK, OIL,
                    GOLD, RAIL, PANE, METAL, BULB, dark)

IRON = (.142, .168, .153)
DARK = (.116, .125, .14)
SILVER = (.801, .801, .765)
AMBER = (.988, .603, .182)
BLUE = (.215, .311, .415)
RED = (.941, .237, .086)
PALE = (.934, .935, .88)
PINE = (.524, .507, .461)
CERAMIC = (.453, .517, .476)
# Weathered galvanized fittings in daylight and at the warm light pool.
ZINC = (.518, .546, .577)


def polish(data):
    """Share normals around curves without softening flanges or glass seams."""
    adjacent=defaultdict(list)
    for i,row in enumerate(np.round(data[:,[0,1,2,8,9]],5)):
        adjacent[tuple(row)].append(i)
    for group in adjacent.values():
        if len(group)==1: continue
        normals=data[group,3:6]
        neighbours=(normals @ normals.T)>.82
        mean=neighbours @ normals
        data[group,3:6]=mean / np.linalg.norm(mean,axis=1)[:,None]


def turn(b, centre, profile, tint, m=LIME, n=16, fx=METAL, caps=True):
    # A succession of concentric sections. The breaks carry separate
    # bands of reflected light even where a post is small on screen.
    x, z = centre
    for j, ((y, radius), (h, end)) in enumerate(zip(profile, profile[1:])):
        first=len(b.faces)
        b.rod((x, y, z), (x, h, z), radius, m, tint, n, end=end,
              fx=fx, caps=caps and (j == 0 or j == len(profile) - 2))
        # Unroll the oak cylinder along its length, with one seam at the
        # rear. A planar wall projection cuts grain across the shaft.
        if m == OAK:
            for k in range(n):
                points, layer, step, group=b.faces[first+k]
                corners=[]
                for p,t in zip(points,[k,k,k+1,k+1]):
                    corners.append((*p[:3],p[1]/3.21,t/n*.619+x*.45,*p[5:]))
                b.faces[first+k]=(corners,layer,step,group)


def stud(b, x, y, z, size, tint=ZINC):
    b.rod((x, y, z), (x, y, z-.008), size, LIME, tint, 8, fx=METAL)
    b.rod((x, y, z-.008), (x, y, z-.019), size*.71, LIME, RAIL, 6, fx=METAL)


def stem(b, x, height, concrete=False):
    base = .134 if concrete else .148
    tip = .101
    if concrete:
        turn(b, (x, 0), [(-.18, base*1.14), (.067, base*1.08), (.14, base),
                        (height, tip), (height+.015, tip-.012)], (.76, .735, .677), STONE, 12, 0)
        for y in (.429, 2.067, 4.293, height-.431):
            r = base + (tip-base) * (y / height)
            b.rod((x, y, 0), (x, y+.023, 0), r+.0015, STONE, RAIL, 12)
    else:
        turn(b, (x, 0), [(-.166, base), (.392, base-.007), (1.128, base-.009),
                        (height, tip), (height+.042, tip-.023)], PINE, OAK, 16, 0)
        # The long darker streaks follow the grain above the stained foot.
        for j in range(14):
            a = tau * (j+.5) / 16.
            y = b.r.uniform(.02, .928)
            h = y + b.r.uniform(.237, 2.317)
            def edge(t, bias):
                r = (.141 if t < .5 else .139-.038*max(.0,t-1.128)/(height-1.128))
                r = (r+.0018)*cos(tau/32.)
                return (x+cos(a)*r-bias*sin(a), t, sin(a)*r+bias*cos(a))
            b.face([edge(y, -.004), edge(h, .0), edge(y, .009)], OAK, dark(PINE, .642), both=True)
        turn(b, (x, 0), [(-.04, .151), (.193, .148), (.384, .143)], (.42,.378,.29), OAK, 16, 0)
    for h in (1.402, 1.684, height-.503):
        r = .14 - .036*h/height
        b.rod((x,h,0),(x,h+.039,0),r+.012,LIME,OIL,16,fx=METAL)
    b.box(x, 1.549, -.143, .163, .19, .027, LIME, WHITE, METAL)
    b.box(x, 1.578, -.162, .131, .062, .016, LIME, AMBER)
    for s in (-1., 1.):
        stud(b, x+.063*s, 1.493, -.155, .012)


def post(style):
    b = Fabric(672 + style)
    twin = style == 1
    concrete = style == 2
    height = (7.863, 8.218, 7.526)[style]
    for x in ((-.565,.565) if twin else (0.,)):
        stem(b, x, height, concrete)
    spread = (.872, 1.216, .806)[style]
    material = RUST if concrete else OAK
    colour = ZINC if concrete else dark(PINE, .87)
    b.box(0, height-.227, 0, 2.*spread+.393, .141, .162, material, colour)
    for s in (-1.,1.):
        x = spread*s
        b.beam((s*(.565 if twin else 0.),height-.846,-.075),(x*.846,height-.22,-.075),
               .054,.049,RUST,RAIL,METAL)
        if twin:
            b.beam((-s*.565,height-2.,s*.074),(s*.565,height-.526,s*.074),
                   .076,.048,LIME,ZINC,METAL)
        # Short ridged ceramic silhouettes with a dark top groove.
        turn(b,(x,0.),[(height-.19,.037),(height-.061,.042),(height-.044,.092),
                       (height-.028,.091),(height-.012,.057),(height+.021,.055),
                       (height+.032,.067),(height+.072,.048),(height+.088,.021)],
             CERAMIC, n=12,fx=0)
        stud(b,x*.846,height-.229,-.083,.029)
        b.box(x,height-.309,.0,.034,.021,.194,LIME,RAIL,METAL)
    at=(-.565 if twin else .0)
    # A low loop, narrow bands and a shaded rectangular case.
    b.box(at,height-1.287,-.171,.28,.281,.136,LIME,OIL,METAL)
    b.box(at,height-1.313,-.249,.226,.179,.032,LIME,DARK,METAL)
    b.box(at,height-1.18,-.175,.322,.029,.176,LIME,RAIL,METAL)
    for u in (-.092,.092):
        stud(b,at+u,height-1.364,-.264,.011,DARK)
        stud(b,at+u,height-1.259,-.264,.011,DARK)
    for k in range(4):
        b.box(at,height-1.351+.023*k,-.269,.129,.009,.014,LIME,BLACK,METAL)
    b.rod((at,.42,-.149),(at,height-1.33,-.149),.016,LIME,BLACK,6,caps=False)
    for j in range(24):
        def loop(i):
            t=tau*i/24.
            return (at+.253*cos(t),height-1.639+.253*sin(t),-.208+.023*cos(2*t))
        b.rod(loop(j),loop(j+1),.019,LIME,BLACK,5,caps=False)
    if style==0:
        turn(b,(0.,.327),[(6.031,.198),(6.065,.249),(6.096,.243),(6.961,.243),
                          (6.969,.27),(7.017,.269),(7.041,.232),(7.051,.158)],(.385,.414,.396),LIME,20)
        for y,r in [(6.113,.248),(6.897,.247),(7.012,.271)]:
            b.rod((0.,y,.327),(0.,y+.012,.327),r,LIME,DARK,20,caps=False,fx=METAL)
        for s in (-1.,1.):
            x=s*.168
            turn(b,(x,.36),[(7.024,.047),(7.072,.047),(7.095,.031),(7.132,.043),
                            (7.144,.025),(7.156,.025)],(.235,.195,.173),n=10)
            b.rod((x,7.154,.36),(x,7.19,.36),.012,LIME,ZINC,8,fx=METAL)
            for y in (6.182,6.755):
                b.box(s*.229,y,.327,.046,.118,.071,LIME,OIL,METAL)
                stud(b,s*.229,y,.29,.024)
        b.box(.0,6.442,.57,.209,.144,.013,LIME,OIL,METAL)
        b.box(.0,6.442,.578,.193,.111,.006,LIME,RAIL,METAL)
        for h in (6.15,6.726):
            b.box(0,h,.147,.421,.073,.253,RUST,RAIL)
            b.rod((0,h,.327),(0,h+.041,.327),.25,LIME,OIL,18,caps=False)
    return b

def shards(b,edge):
    """Small irregular lips against a rolled edge of the broken shade."""
    for i,a in enumerate(edge):
        c=edge[(i+1)%len(edge)]
        def along(k):
            return tuple(v+(w-v)*k for v,w in zip(a,c))
        low=along(b.r.uniform(.09,.46))
        tip=along(b.r.uniform(.41,.94))
        if b.r.random()<.38:
            continue
        def inward(p,k):
            return (p[0]*k,p[1]-b.r.uniform(.008,.033),-1.878+(p[2]+1.878)*k)
        b.face([a,c,inward(tip,b.r.uniform(.44,.96)),inward(low,.839)],
               LIME,(.49,.61,.664),fx=METAL,both=True)


def broken_pane(b,low,top,opposite,bottom):
    # Fragments remain in the lower and upper channels and against one
    # upright. The central hole exposes the socket and the opposite pane.
    def pane(s,t):
        return tuple((a+(d-a)*s)*(1.-t)+(c+(v-c)*s)*t
                     for a,c,v,d in zip(low,top,opposite,bottom))
    for t,d in [(0.,1.),(1.,-1.)]:
        for i in range(6):
            s=i/6.
            if b.r.random()<.29: continue
            h=b.r.uniform(.053,.37) if i in (0,5) else b.r.uniform(.035,.192)
            b.face([pane(s,t),pane(s+1./6,t),pane(s+b.r.uniform(.008,.15),t+d*h)],
                   LIME,(.42,.511,.527),fx=METAL,both=True)
    for k in [0.,1.]:
        d=1.-2.*k
        for i in range(4):
            if b.r.random()<.46: continue
            t=i*.25
            b.face([pane(k,t),pane(k,t+.25),pane(k+d*b.r.uniform(.067,.32),t+.092)],
                   LIME,(.572,.683,.681),fx=METAL,both=True)


def lantern(broken=False):
    b=Fabric(704)
    turn(b,(0.,0.),[(-.125,.158),(.052,.158),(.067,.136),(.115,.135),(.136,.107),
                   (.67,.093),(.748,.109),(.79,.098),(.814,.074),(3.268,.052),
                   (3.294,.088),(3.336,.085),(3.358,.066),(3.422,.184)],IRON)
    for j in range(12):
        s,c=sin(tau*j/12),cos(tau*j/12)
        b.rod((s*.073,.82,c*.073),(s*.053,3.24,c*.053),.009,LIME,IRON,6,end=.006,fx=METAL)
    for y,r in ((.176,.112),(.657,.102),(.851,.082),(2.815,.066),(3.246,.063),(3.391,.16)):
        b.rod((0,y,0),(0,y+.027,0),r,LIME,OIL,18,fx=METAL)
    turn(b,(0.,0.),[(3.415,.18),(3.447,.212),(3.491,.207)],IRON,n=6)
    for i in range(6):
        def pair(j):
            s,c=sin(tau*j/6),cos(tau*j/6)
            return [(.183*s,3.47,.183*c),(.287*s,3.989,.287*c)]
        low,a=pair(i)
        bottom,z=pair(i+1)
        if broken:
            broken_pane(b,low,a,z,bottom)
        else:
            b.face((low,a,z,bottom), PANE, PALE, ((0.,1.),(0.,0.),(1.,0.),(1.,1.)), fx=BULB,both=True)
        b.rod(low,a,.019,LIME,IRON,8,fx=METAL)
    turn(b,(0.,0.),[(3.976,.308),(4.011,.347),(4.054,.346),(4.193,.124),
                   (4.229,.119),(4.276,.055)],IRON,n=6)
    turn(b,(0.,0.),[(4.261,.04),(4.32,.063),(4.354,.061),(4.404,.024),(4.424,.008)],OIL,n=10)
    for i in range(6):
        s,c=sin(tau*i/6),cos(tau*i/6)
        b.rod((s*.33,4.048,c*.33),(s*.113,4.203,c*.113),.014,LIME,OIL,7,end=.009,fx=METAL)
        b.rod((s*.205,3.478,c*.205),(s*.306,3.985,c*.306),.006,LIME,RAIL,6,fx=METAL)
    turn(b,(0.,0.),[(4.185,.133),(4.21,.135),(4.219,.121)],OIL,n=12)
    turn(b,(0.,0.),[(4.046,.348),(4.053,.351),(4.061,.344)],OIL,n=6)
    if broken:
        turn(b,(0.,0.),[(3.455,.104),(3.528,.088),(3.555,.07),(3.586,.052),
                        (3.642,.05),(3.658,.042)],OIL,n=12)
        for i in range(4):
            y=3.588+i*.014
            b.rod((0.,y,.0),(.0,y+.007,.0),.054,LIME,GOLD,12,fx=METAL)
        for s in (-1.,1.):
            b.rod((s*.018,3.651,.0),(s*.027,3.739+.042*s,.012),
                  .0038,LIME,ZINC,6,fx=METAL)
        for j in range(6):
            s,c=sin(tau*j/6.),cos(tau*j/6.)
            b.rod((s*.186,3.467,c*.186),(s*.283,3.992,c*.283),.006,LIME,OIL,6,fx=METAL)
    return b


def streetlight(twin,broken=False):
    b=Fabric(702)
    # Rounded base plate, chamfered shaft, service door and rolled rim.
    turn(b,(0.,0.),[(-.184,.19),(.055,.188),(.063,.159),(.101,.157),(.109,.127),
                   (.467,.117),(.498,.093),(5.86,.056),(6.01,.052)],ZINC,n=20)
    for j in range(6):
        x,z=.139*cos(tau*j/6),.139*sin(tau*j/6)
        b.rod((x,.047,z),(x,.073,z),.017,LIME,RAIL,6,fx=METAL)
    for y in (.511,1.118,5.844):
        b.rod((0.,y,0.),(0.,y+.036,0.),.101 if y<2 else .065,LIME,RAIL,18,fx=METAL)
    b.box(0.,.835,-.091,.139,.372,.039,LIME,OIL,METAL)
    b.box(0.,.84,-.112,.122,.352,.014,LIME,ZINC,METAL)
    for y in (.691,.992):
        stud(b,.031,y,-.121,.01)
    b.box(.0,1.644,-.091,.107,.147,.014,LIME,BLUE,METAL)
    for z in ([0.,tau*.5] if twin else [0.]):
        with b.at(turn=z):
            # Share each curved section between consecutive tube segments.
            # Separate cut cylinders leave visible wedges of sky along the bend.
            prev=None
            for k in range(14):
                a=min(k,12)*1.418/12.
                y=5.946+.608*sin(a)
                depth=-.526*(1.-cos(a))
                r=.054
                if k==13:
                    y,depth,r=6.687,-1.721,.042
                dy,dz=.608*cos(a),-.526*sin(a)
                l=(dy*dy+dz*dz)**.5
                curr=[(r*cos(tau*i/12.),y+dz*r*sin(tau*i/12.)/l,
                       depth-dy*r*sin(tau*i/12.)/l) for i in range(12)]
                if prev is not None:
                    for i in range(12):
                        b.face([prev[i-1],curr[i-1],curr[i],prev[i]],LIME,ZINC,fx=METAL)
                prev=curr
            b.rod((0.,6.667,-1.505),(0.,6.689,-1.627),.067,LIME,RAIL,12,fx=METAL)
            # Slender cast canopy with ribbed back. The bottom diffuser
            # is set into a dark lip, with a second seam along the top.
            def ring(y,w,d,c):
                return [(w*cos(tau*j/24),y,c+d*sin(tau*j/24)) for j in range(24)]
            last=None
            for y,w,d,c,tint,group in [
                    (6.486,.071,.124,-1.964,PALE,BULB),(6.509,.134,.219,-1.945,PALE,BULB),
                    (6.544,.16,.285,-1.912,PALE,BULB),(6.548,.203,.386,-1.878,BLACK,METAL),
                    (6.57,.207,.393,-1.881,OIL,METAL),(6.58,.213,.393,-1.882,ZINC,METAL),
                    (6.625,.205,.371,-1.849,ZINC,METAL),(6.712,.163,.287,-1.802,RAIL,METAL),
                    (6.731,.111,.189,-1.772,RAIL,METAL)]:
                new=ring(y,w,d,c)
                if broken and group==BULB:
                    last=new
                    continue
                if last is None:
                    b.face(new[::-1],LIME,tint,fx=group)
                else:
                    for i in range(24):
                        b.face([last[i-1],last[i],new[i],new[i-1]],LIME,tint,fx=group)
                last=new
            b.face(last,LIME,RAIL,fx=METAL)
            if broken:
                # The open throat leads to a closed, fluted inner reflector.
                # Retain the cracked porcelain barrel, two curled remnants
                # of the filament and small triangles stuck against the lip.
                throat=ring(6.544,.16,.285,-1.912)
                for height,w,d,c,tone in [
                        (6.558,.153,.277,-1.912,DARK),(6.562,.148,.266,-1.912,OIL),
                        (6.597,.132,.219,-1.908,RAIL),(6.621,.105,.192,-1.888,ZINC),
                        (6.638,.048,.113,-1.874,RAIL)]:
                    inner=ring(height,w,d,c)
                    for i in range(24):
                        b.face([throat[i],throat[i-1],inner[i-1],inner[i]],LIME,
                               dark(tone,.958 if i%2 else .862),fx=METAL)
                    throat=inner
                b.face(throat[::-1],LIME,OIL,fx=METAL)
                for z0,z1,r,c in [(-1.683,-1.776,.045,OIL),(-1.768,-1.8,.043,SILVER),
                                    (-1.799,-1.857,.032,RAIL),(-1.856,-1.879,.024,DARK)]:
                    b.rod((0.,6.581,z0),(0.,6.581,z1),r,LIME,c,12,fx=METAL)
                for k in range(3):
                    j=-1.802-.019*k
                    b.rod((0.,6.581,j),(0.,6.581,j-.008),.036,LIME,(.444,.349,.214),10,fx=METAL)
                for s in (-1.,1.):
                    b.rod((.01*s,6.58,-1.873),(.021*s,6.568,-1.975),.0034,LIME,DARK,6,fx=METAL)
                    b.rod((.021*s,6.568,-1.975),(.012*s,6.553+s*.013,-1.999+.017*s),
                          .0028,LIME,DARK,5,fx=METAL)
                shards(b,ring(6.543,.16,.282,-1.912))
            for x,c in [(-.183,-1.958),(.183,-1.958),(.0,-2.232),(.0,-1.575)]:
                b.rod((x,6.551,c),(x,6.537,c),.012,LIME,OIL,8,fx=METAL)
                b.box(x,6.536,c,.018,.004,.003,LIME,BLACK,METAL)
            for i in range(6):
                b.box(.0,6.733,-1.678-.042*i,.227,.031,.014,LIME,OIL,METAL)
            if twin:
                b.rod((.0,5.648,-.02),(.0,6.621,-1.257),.022,LIME,OIL,9,fx=METAL)
    return b

def bollard():
    b=Fabric(766)
    turn(b,(0.,0.),[(-.105,.148),(.055,.144),(.068,.136),(.105,.129),(.142,.109),
                   (.164,.101),(.733,.079),(.753,.093),(.792,.096),(.819,.066),
                   (.839,.062),(.872,.094),(.923,.107),(.968,.098),(1.015,.06),(1.034,.021)],
         IRON,n=18)
    for y,r in [(.159,.112),(.186,.109),(.218,.107),(.702,.087),(.754,.098),(.789,.101)]:
        b.rod((0.,y,0.),(0.,y+.014,0.),r,LIME,RAIL,18,fx=METAL)
    b.rod((0.,.643,.0),(0.,.682,.0),.086,LIME,GOLD,18,caps=False)
    return b


def markers(kind):
    b=Fabric(765+kind)
    if kind==0:
        # Snow pole and cap with alternating bands.
        turn(b,(0.,0.),[(-.144,.055),(.079,.055),(.113,.037),(.401,.033)],OIL,n=10)
        for i in range(9):
            y=.321+.216*i
            b.rod((0.,y,0.),(0.,y+.216,0.),.026,LIME,RED if i%2==0 else WHITE,10,fx=METAL)
        b.rod((0.,2.226,0.),(0.,2.286,0.),.031,LIME,DARK,10,fx=METAL)
        for k in (-1.,1.):
            b.box(.0,1.71,.03*k,.089,.126,.022,LIME,BLACK,METAL)
            b.box(.0,1.71,.045*k,.061,.097,.011,LIME,AMBER)
    elif kind==1:
        # Skewed crown and two inset reflector colours.
        b.box(.0,.338,.0,.121,.916,.106,LIME,WHITE)
        b.box(.0,.86,.0,.122,.186,.107,LIME,DARK)
        b.box(.0,.961,.0,.119,.039,.105,LIME,WHITE)
        for k,t in ((1.,SILVER),(-1.,AMBER)):
            b.box(0.,.863,.055*k,.078,.147,.008,LIME,RAIL)
            b.box(0.,.863,.06*k,.064,.112,.009,LIME,t)
            for n in range(5):
                b.box(.0,.814+n*.022,.066*k,.057,.003,.002,LIME,WHITE)
        for k in (-1.,1.):
            b.box(.059*k,.427,.0,.012,.603,.074,LIME,ZINC)
        b.rod((0.,.978,.0),(.0,.997,.0),.036,LIME,OIL,12,fx=METAL)
    else:
        # Weathered granite marker near a gate.
        turn(b,(0.,0.),[(-.148,.191),(.081,.193),(.493,.171),(.593,.162),
                        (.657,.128),(.698,.07),(.709,.031)],(.728,.713,.613),STONE,12,0)
        b.rod((0.,.095,0.),(0.,.134,0.),.194,STONE,OIL,12)
    return b


def rail():
    b=Fabric(780)
    for s in (-1.,1.):
        turn(b,(s*.769,0.),[(-.116,.124),(.064,.115),(.081,.071),(.789,.065),
                            (.824,.064),(.84,.056)],ZINC,n=16)
        for y in (.097,.739):
            b.rod((s*.769,y,0.),(s*.769,y+.038,0.),.073,LIME,RAIL,16,fx=METAL)
        stud(b,s*.769,.676,-.065,.023)
    b.rod((-.768,.657,.0),(.768,.657,.0),.048,LIME,ZINC,14,fx=METAL)
    for x in (-.57,-.469,.469,.57):
        b.rod((x-.033,.657,.0),(x+.033,.657,.0),.05,LIME,RED,14,fx=METAL)
    return b


def generate():
    items=[('linewood',post(0),(2.3,1.)),('linetwin',post(1),(2.92,.81)),('linecast',post(2),(2.2,.83)),
           ('lantern',lantern(),(.748,.748)),('light',streetlight(False),(.46,4.56)),
           ('dual',streetlight(True),(.46,4.56)),('stake',markers(0),(.24,.24)),
           ('guide',markers(1),(.24,.24)),('waystone',markers(2),(.419,.419)),
           ('bollard',bollard(),(.34,.34)),('rail',rail(),(1.816,.31)),
           ('lantern_broken',lantern(True),(.748,.748)),
           ('light_broken',streetlight(False,True),(.46,4.56)),
           ('dual_broken',streetlight(True,True),(.46,4.56))]
    for name,model,plot in items:
        # Wall shader stock pairs. The cast finish and clear shade use
        # separate combinations so masonry keeps its established stock.
        model.faces=[(p,PANE if m==LIME and fx==METAL else m,step,fx)
                     for p,m,step,fx in model.faces]
        model.save(name,plot,normal_filter=polish)
        print(name,sum(len(p[0])-2 for p in model.faces),'triangles')


if __name__=='__main__':
    generate()
