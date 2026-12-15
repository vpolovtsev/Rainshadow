"""[FICTIONAL] Interior sets seen through the occupied sash.

Build with Blender in background mode to include the ray-sampled light sheets.
All dimensions use the same metric frame as houses.py. Local Z grows inward
from the actual pane. Only the visible alcove is built.
"""
from pathlib import Path
import sys
from math import sin,cos,sqrt,pi
from struct import pack
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from fabric import (Fabric, LIME, STONE, BRICK, IRON, RUST, OAK, TAR, ZINC, RAIL,
                    WHITE, STEEL, RUSSET, GOLD, OIL, GREEN, dark)

ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'.work/rooms43'
WOOD=(.82,.704,.553)
PALE=(.94,.91,.822)
PAPER=(1.,.994,.966)
CORK=(.731,.525,.33)
BLUE=(.244,.368,.434)
RED=(.582,.208,.109)
BLACK=(.114,.133,.143)
INK=(.16,.204,.234)
BOOKS=[RUSSET,GREEN,BLUE,RAIL,(.721,.665,.421),OIL,(.277,.326,.184),(.376,.198,.143)]
# The emitter and its acrylic covers are excluded from the occlusion set.
WALL,WOODWORK,ENAMEL,SHADE,EMITTER,CANVAS,NOTE,PRINT=range(8)
LIGHT=(.686,1.284,1.606)
HIGH_LIGHT=(-.41,1.816,1.428)
HEIGHT=(2.621,2.621,2.12,2.935)
WIDTH=1.094
BACK=2.079


def fit(b,k):
    h=HEIGHT[k]
    hall=k>=2
    w=WIDTH
    t=BACK
    # Plaster and painted dado. Surfaces finish inside the old shell,
    # including the low beam above the workshop mezzanine.
    b.box(0,h+.008,t/2,w*2,.016,t,LIME,PALE)
    b.box(0,-.012,t/2,w*2,.024,t,STONE if hall else OAK,RAIL)
    for s in [-1,1]:
        b.box((w+.007)*s,h/2,t/2,.014,h,t,LIME,(.714,.735,.68) if hall else (.884,.853,.773))
        b.box(s*(w-.004),.58,t/2,.008,1.16,t,IRON if hall else LIME,BLUE if hall else GREEN)
        b.box(s*(w-.01),1.159,t/2,.02,.024,t,RUST if hall else OAK,RAIL)
        b.box(s*(w-.016),.06,t/2,.032,.12,t,RUST if hall else OAK,OIL)
        b.box(s*(w-.014),h-.043,t/2,.028,.081,t,LIME,WHITE)
    b.box(0,h/2,t+.009,2*w,h,.018,IRON if hall else LIME,(.65,.697,.71) if hall else PALE)
    b.box(0,.56,t-.01,2*w,1.12,.02,STONE if hall else OAK,BLUE if hall else GREEN)
    b.box(0,1.137,t-.028,2*w,.054,.048,OAK,RAIL)
    b.box(0,h-.04,t-.046,2*w,.085,.078,LIME,WHITE)
    if hall:
        for s in (-.846,.846):
            b.box(s,h*.5,t-.044,.046,h,.086,RUST,OIL,ENAMEL)
        for v in [h-.138,h-.202]:
            b.rod((-w,v,t-.127),(w,v,t-.127),.022,RUST,RAIL,9,caps=False,fx=ENAMEL)
    # The desk, its apron and two different drawer widths.
    z=1.874
    with b.at(fx=WOODWORK):
        b.box(0,.773,z,2.076,.063,.399,OAK,WOOD)
        b.box(0,.761,z-.202,2.078,.009,.007,OAK,PALE)
        b.box(0,.686,z+.013,2.002,.112,.338,OAK,CORK)
        for s in [-1,1]:
            for v in [-.115,.116]:
                b.box(s*.963,.349,z+v,.061,.696,.062,OAK,RAIL)
        b.box(-.682,.366,z+.03,.46,.642,.287,OAK,WOOD)
        for i in range(3):
            y=.152+.202*i
            b.box(-.682,y,z-.122,.445,.187,.027,OAK,CORK)
            b.box(-.682,y,z-.15,.126,.026,.037,RUST,STEEL,ENAMEL)
        for x in [-.29,.13,.55]:
            b.box(x,.669,z-.165,.407,.111,.04,OAK,PALE)
            b.box(x,.66,z-.195,.081,.018,.023,RUST,OIL,ENAMEL)


def books(b,x,y,z,count,tall=False):
    # Recess the page block between the two protruding covers. An uneven
    # shelf line remains visible in both light and silhouette.
    with b.at(fx=WOODWORK):
        for j in range(count):
            w=b.r.uniform(.043,.075) if not tall else b.r.uniform(.073,.097)
            h=b.r.uniform(.161,.241) if not tall else b.r.uniform(.264,.288)
            c=b.r.choice(BOOKS)
            depth=b.r.uniform(.147,.171)+(0.044 if tall else .0)
            front=z-depth*.5+b.r.uniform(-.015,.012)
            b.box(x+w/2,y+h/2,front+depth/2,w-.006,h-.006,depth,LIME,PALE)
            for side in (.002,w-.002):
                b.box(x+side,y+h/2,front+depth/2,.004,h,depth+.011,LIME,c)
            b.box(x+w/2,y+h/2,front-.005,w,h,.013,LIME,c)
            label(b,x+w/2,y+h*.674,front-.014,w*.83,h*.202)
            if tall: b.rod((x+w/2,y+.051,front-.011),(x+w/2,y+.051,front-.016),.013,RUST,BLACK,9,fx=ENAMEL)
            else: b.box(x+w/2,y+h*.19,front-.012,w*.86,.006,.003,RUST,GOLD,ENAMEL)
            x+=w+b.r.uniform(.001,.005)


def sheets(b,x,y,z,n=5):
    with b.at(x,y,z,fx=NOTE):
        for j in range(n):
            with b.at(b.r.uniform(-.016,.015),.004+j*.009,0,b.r.uniform(-.143,.153)):
                b.box(0,0,0,.267,.008,.207,LIME,b.r.choice([PALE,PALE,PAPER,ZINC]))
        for j in range(3):
            b.box(-.029,n*.009+.001,-.043+.026*j,.141-.014*j,.001,.006,LIME,INK,PRINT)


def label(b,x,y,z,w,h):
    i=b.r.randrange(18)
    left=417+(i%6)*101
    top=657+(i//6)*71
    uv=(left+2,top+2,left+93,top+64)
    b.front(x-w/2,y-h/2,x+w/2,y+h/2,z,LIME,WHITE,tuple(s/1024 for s in uv),8)


def notes(b,x,y,z,w,h,i):
    # Small crest under the pin, lifted lower corner, uneven side light.
    alpha=b.r.uniform(-.116,.113)
    turn=cos(alpha),sin(alpha)
    buckle=b.r.uniform(.007,.027)
    def xy(u,v):
        a=(u-.5)*w
        j=(.5-v)*h
        height=(v*v*.58+.44*u**3)*buckle+.002*sin(3.6*u+5.*v)
        return x+a*turn[0]-j*turn[1],y+a*turn[1]+j*turn[0],z-height
    def uv(u,v):
        return (i%4*256+3+u*250)/1024,(i//4*326+3+v*320)/1024
    for a in range(4):
        for j in range(4):
            q=((a/4,(j+1)/4),((a+1)/4,(j+1)/4),((a+1)/4,j/4),(a/4,j/4))
            b.face([xy(*t) for t in q],LIME,WHITE,[uv(*t) for t in q],8)
    pivot=xy(.51,.062)
    b.rod(pivot,(pivot[0],pivot[1],pivot[2]-.015),.007,RUST,b.r.choice([GOLD,RED,STEEL]),7,fx=ENAMEL)


def board(b,k):
    with b.at(.391,1.53 if k==3 else 1.621,1.995,fx=WOODWORK):
        b.box(0,0,0,.868,.691,.059,OAK,CORK)
        b.front(-.435,-.34,.435,.34,-.031,LIME,WHITE,(.006,.647,.389,.992),8)
        for s in [-1,1]:
            b.box(s*.44,0,0,.028,.716,.078,OAK,WOOD)
            b.box(0,.349*s,0,.899,.028,.078,OAK,WOOD)
        offsets=[(-.221,.118,.232,.267),(.062,.037,.211,.287),(.281,-.128,.16,.224)]
        for i,(x,y,w,h) in enumerate(offsets):
            offset=b.r.uniform(-.043,.073) if i else b.r.uniform(-.108,.052)
            notes(b,x+offset*.38,y+offset,-.039-i*.008,w,h,(i+3*k)%8)
        if k in (1,2): notes(b,-.179,-.163,-.065,.234,.203,(7-k)%8)
        for j in range(3+k):
            b.box(.197+j*.033,.212+b.r.uniform(-.013,.014),-.039,.027,.046,.006,LIME,b.r.choice([PALE,GOLD,STEEL]),NOTE)


def tea(b,x,z):
    with b.at(x,.805,z,.24,fx=ENAMEL):
        b.rod((0,0,0),(0,.092,0),.042,LIME,WHITE,15,.05)
        b.rod((0,.0921,0),(0,.0929,0),.043,LIME,INK,15)
        b.rod((0,.063,0),(0,.071,0),.05,LIME,BLUE,15)
        for j in range(7):
            def point(t):return (.045+.029*sin(pi*t),.051+.027*cos(pi*t),0.)
            b.rod(point(j/7),point((j+1)/7),.006,LIME,WHITE,6,caps=False)


def reading_lamp(b):
    with b.at(.795,.805,1.787,fx=ENAMEL):
        b.rod((0,0,0),(0,.024,0),.098,RUST,STEEL,22,.085)
        b.rod((0,.022,0),(0,.279,-.082),.012,RUST,RAIL,10)
        b.rod((0,.278,-.082),(-.106,.574,-.17),.011,RUST,ZINC,10)
        b.rod((-.016,.279,-.082),(.016,.279,-.082),.027,RUST,BLUE,12)
        b.rod((-.106,.529,-.17),(-.106,.607,-.17),.04,RUST,OIL,14)
        b.rod((-.106,.46,-.17),(-.106,.542,-.17),.127,RUST,GREEN,24,.066,False,SHADE)
        b.rod((-.106,.45,-.17),(-.106,.46,-.17),.127,LIME,PALE,24,fx=EMITTER)


def shelves(b,hall):
    mid=-.538
    with b.at(mid,0,1.907,fx=ENAMEL if hall else WOODWORK):
        for s in [-1,1]:
            b.box(.461*s,1.464,0,.022,1.315,.229,RUST if hall else OAK,RAIL)
        for i in range(4):
            y=1.098+i*.331
            b.box(0,y,.004,.935,.028,.246,OAK,WOOD)
            if i==3: break
            if hall and i!=1:
                for k in range(3):
                    with b.at(-.29+k*.29,y+.142,0,.025*k,fx=WOODWORK):
                        b.box(0,0,0,.273,.254,.239,OAK,b.r.choice([CORK,PALE,WOOD]))
                        b.box(0,0,-.122,.046,.25,.004,LIME,WOOD)
                        label(b,.069,.037,-.126,.098,.064)
            elif not hall and i==1:
                sheets(b,-.191,y+.015,0,9)
                books(b,.025,y+.015,0,5)
            else:
                books(b,-.427,y+.015,.011,8 if hall else 11,hall)


def drape(b):
    # Side of a hanging curtain, tucked against the bevel of the jamb.
    # The outer wall still closes the room on all four sides.
    for s in (-1,1):
        for j in range(13):
            def edge(t,v):
                u=t/13.
                x=s*(.594+u*.293+.031*v+.014*sin(9*u+2*v))
                return (x,.584+v*1.947+.023*cos(18*u),.117+.051*cos(u*18+v*.71))
            c=dark(WHITE,.767+.141*sin(j*1.5))
            strip=[edge(j,0),edge(j+1,0),edge(j+1,1),edge(j,1)]
            b.face(strip if s>0 else strip[::-1],LIME,c,fx=CANVAS)


def build(k):
    b=Fabric(3615+k*731,False)
    h=HEIGHT[k]
    hall=k>=2
    fit(b,k)
    shelves(b,hall)
    board(b,k)
    tea(b,-.272,1.786)
    sheets(b,.066,.805,1.84,4 if hall else 7)
    books(b,-.952,.805,1.941,6)
    for j in range(3):
        x=.267+.02*j
        b.rod((x,.811,1.712),(x+.13,.815,1.846),.004,LIME,(RED,STEEL,GOLD)[j],6,fx=ENAMEL)
    if hall:
        b.box(-.412,1.936,1.438,.642,.044,.164,RUST,RAIL,ENAMEL)
        for d in [-.04,.04]: b.rod((-.70,1.88,1.437+d),(-.125,1.88,1.437+d),.022,LIME,WHITE,14,fx=EMITTER)
        for x in [-.65,-.155]: b.rod((x,1.958,1.437),(x,h,1.437),.006,RUST,INK,7,fx=ENAMEL)
        for x in [.56,.79]:
            b.box(x,.971,1.908,.204,.328,.216,RUST,STEEL if x<.65 else GREEN,ENAMEL)
            b.box(x,1.137,1.908,.213,.018,.227,RUST,OIL,ENAMEL)
            b.box(x,.961,1.794,.099,.067,.012,LIME,PALE,NOTE)
            b.box(x,.965,1.784,.069,.013,.009,RUST,BLACK,ENAMEL)
    else:
        reading_lamp(b)
        if k==1: drape(b)
        with b.at(-.719,2.303,1.996,fx=ENAMEL):
            b.rod((0,0,0),(0,0,-.046),.166,RUST,STEEL,32)
            b.rod((0,0,-.046),(0,0,-.051),.143,LIME,PALE,32,fx=NOTE)
            dial=[(cos(j*pi/16.),sin(j*pi/16.)) for j in range(32)]
            b.face([(.142*x,.142*y,-.052) for x,y in dial],LIME,WHITE,
                   [((492+71*x)/1024,(947-71*y)/1024) for x,y in dial],8)
            b.beam((0,0,-.058),(.094,.032,-.058),.006,.004,RUST,INK)
            b.beam((0,0,-.064),(-.079,.093,-.064),.009,.004,RUST,BLACK)
    return b

# [FICTIONAL] The shaded sheet holds exposure to the room, daylight at
# the actual opening and a shaded desk lamp. We never bake the occupant.
SIZE=1024
BORDER=3


def charts(b):
    patches=[]
    for verts,m,stage,fx in b.faces:
        verts=np.array(verts)
        p=verts[:,:3]
        u=p[1]-p[0]
        axis=np.cross(p[-1]-p[0],u)
        length=np.linalg.norm(axis)
        if length<1e-8: continue
        axis/=length
        # For narrow, pleated curtains, align the chart to the long fold.
        if np.linalg.norm(p[-1]-p[0])>1.4*np.linalg.norm(u):
            u=p[-1]-p[0]
        u/=np.linalg.norm(u)
        basis=np.stack([u,np.cross(axis,u)])
        uv=p@basis.T
        uv-=uv.min(0)
        span=uv.max(0)
        origin=p[0]-uv[0]@basis
        patches.append(dict(verts=verts,basis=basis,span=span,uv=uv/span,origin=origin,
                            fx=fx,m=m,axis=axis))
    return patches


def arrange(patches,density):
    heights=np.zeros(SIZE,np.int32)
    for op in patches:
        scale=density if op['fx'] not in (PRINT,NOTE,CANVAS) else density*.58
        op['width'],op['height']=[max(1,int(np.ceil(a*scale))) for a in op['span']]
    for op in sorted(patches,key=lambda q:(q['height'],q['width']),reverse=True):
        w=op['width']+2*BORDER
        h=op['height']+2*BORDER
        domain=np.lib.stride_tricks.sliding_window_view(heights,w).max(1)
        x=int(domain.argmin())
        y=int(domain[x])
        if y+h>SIZE: return False
        op['x'],op['y']=x+BORDER,y+BORDER
        heights[x:x+w]=y+h
    return True


def layout(patches):
    for density in range(144,48,-4):
        if arrange(patches,density): return density
    raise RuntimeError('No free light sheet')


def bake(patches,k,quality):
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    vertices=[]
    faces=[]
    for op in patches:
        if op['fx'] in (EMITTER,SHADE): continue
        start=len(vertices)
        vertices.extend(op['verts'][:,:3].tolist())
        faces.append(list(range(start,len(vertices))))
    cast=BVHTree.FromPolygons(vertices,faces).ray_cast
    pixels=np.zeros((SIZE,SIZE,4),dtype='u1')
    hall=k>=2
    light=HIGH_LIGHT if hall else LIGHT
    aperture=(1.801,2.838 if k==3 else 2.038) if hall else (1.2,2.288)
    samples=16 if quality else 4
    rng=np.random.default_rng(3191+k)
    def disk(t,r):
        p=t*2.399963
        return cos(p)*r,sin(p)*r
    starts=[]
    # Decorrelated cosine-weighted directions per frame of reference.
    for j in range(12):
        dirs=[]
        for i in range(samples):
            x=(i+rng.random())/samples
            a,b=disk(i+j*5.873,sqrt(x))
            dirs.append([a,b,sqrt(1.-x)])
        starts.append(np.asarray(dirs))
    count=samples//2
    sources=[]
    # The high loft has a strip light. The study has a small desk lamp.
    for j in range(len(starts)):
        lamps=[]
        sky=[]
        for i in range(count):
            u=(i+rng.random())/count
            v=(i*.61803+rng.random()*.29+j*.371)%1.
            sky.append(Vector(((u-.5)*aperture[0],.915+(aperture[1]-.915)*v,-.005)))
            a,c=disk(i+j*4.07,.073*sqrt(u))
            bend=(u-.5)*.526 if hall else a
            lamps.append(Vector((light[0]+bend,light[1],light[2]+c)))
        sources.append((lamps,sky))
    def incoming(p,n,points,kind):
        power=0.
        for src in points:
            line=src-p
            axis=n.dot(line)
            if axis<.00001: continue
            r=line.length
            if cast(p,line,max(.0001,r-.002))[0] is not None: continue
            if kind==1:
                power+=axis/r*min(1.,max(.0,-line.z/r))*1.7/(1.+.456*r*r)
            else:
                cosine=line.y/r
                reach=(.39+.61*max(.0,cosine)) if hall else (.19+.81*max(.0,cosine))
                power+=min(1.85,axis/r*reach*.524/(.084+r*r))
        return min(1.,power/count)
    for op in patches:
        w,h=op['width'],op['height']
        basis=op['basis']
        n=Vector(op['axis'])
        origin=Vector(op['origin'])+n*.0014
        a,b=[Vector(x) for x in (op['span']/np.array([w,h]))[:,None]*basis]
        samples_at=np.empty((h,w,4),dtype='u1')
        clouds=[list(map(Vector,ds@np.vstack((basis,op['axis'])))) for ds in starts]
        for y in range(h):
            p=origin+(y+.5)*b+.5*a
            for x in range(w):
                j=(x*7+y*11+3*x*y)%len(starts)
                lamps,sky=sources[j]
                cover=0.
                for direction in clouds[j]:
                    hit=cast(p,direction,.674)[3]
                    if hit is not None: cover+=(1.-hit/.674)**2
                day=incoming(p,n,sky,1)
                local=incoming(p,n,lamps,0)
                samples_at[y,x]=(round(255*(1.-cover/samples)),round(255*sqrt(day)),round(255*sqrt(local)),255)
                p+=a
        x=op['x']-BORDER
        y=op['y']-BORDER
        pixels[y:y+h+2*BORDER,x:x+w+2*BORDER]=np.pad(samples_at,((BORDER,BORDER),(BORDER,BORDER),(0,0)),mode='edge')
    return pixels


def write(k,draft=False):
    patches=charts(build(k))
    density=layout(patches)
    assert density>=76
    # UV2 packs the integer layer and finish alongside the local chart.
    vertices=[]
    indices=[]
    for op in patches:
        base=len(vertices)
        x,y,z=op['axis']
        for (px,py,pz,u,v,r,g,b),(s,t) in zip(op['verts'],op['uv']):
            l=(op['x']+.5+s*(op['width']-1))/SIZE
            m=(op['y']+.5+t*(op['height']-1))/SIZE
            vertices.append([-px,py,pz,-x,y,z,u,v,l+op['m'],m+op['fx'],r,g,b,1.])
        for i in range(1,len(op['verts'])-1):
            indices.extend([base,base+i+1,base+i])
    data=np.asarray(vertices,dtype='<f4')
    assert np.isfinite(data).all()
    print('Room',k,'density',density,'patches',len(patches),'tris',len(indices)//3,flush=True)
    light=bake(patches,k,not draft)
    dest=WORK/'objects'
    dest.mkdir(exist_ok=True,parents=True)
    name=('draft' if draft else 'room')+str(k)
    with (dest/(name+'.meshdata')).open('wb') as out:
        out.write(pack('<III',len(vertices),len(indices),SIZE))
        for l,r in [(0,3),(3,6),(6,8),(8,10),(10,14)]:out.write(data[:,l:r].tobytes())
        out.write(np.array(indices,'<i4').tobytes())
        out.write(light.tobytes())
    print('Wrote',name,light[:,:,:3].mean(axis=(0,1)).round(2),flush=True)


if __name__=='__main__':
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    for i in [int(v) for v in args if v in ('0','1','2','3')] or range(4):
        write(i,'draft' in args)
