"""One [FICTIONAL] field trench and its breakable support graph.

In the project root run python -B pipeline/hamlet/revetment.py. Then
run the project engine headless with these scripts, one at a time.
  --script res://pipeline/hamlet/pack.gd -- trench
  --script res://pipeline/hamlet/pieces.gd -- pack trench
  --script res://pipeline/hamlet/bonds.gd -- trench
The general architecture export also calls build(). The soil itself is
the editable terrain. Keep its pattern in step with terrain/trench.gd.
"""
import math
from pathlib import Path

from fabric import GREEN, OAK, OIL, RAIL, RUST, WHITE, ZINC, dark

ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'.work/revetments'


def ease(a,b,x):
    t=max(0.,min((x-a)/(b-a),1.))
    return t*t*(3-2*t)


def bend(x):
    return -.086+.219*ease(-2.91,-1.42,x)-.191*ease(.948,2.71,x)


def lip(x):
    return .117*(1-ease(.341,1.306,abs(x)))


def foot(x):
    return -1.163*(1-ease(3.18,5.16,abs(x)))


def build(b):
    # Fabric.save flips the first coordinate. Layout here uses the same
    # axes as the finished trench. Lightly warped timbers vary in length,
    # shade and cut. Do not include a second soil surface over a shell hole.
    oak=(.927,.878,.781)
    old=(.757,.709,.627)
    gaps=[-3.62,-2.994,-2.14,-1.23,-.397,.354,1.31,2.11,2.956,3.593]
    for sign in [-1.,1.]:
        front=sign<0
        def side(x,shift=.0):
            return bend(x)+sign*(.735+lip(x)+shift)
        for k,(a,d) in enumerate(zip(gaps,gaps[1:])):
            stage=.263+.041*k+(.117 if not front else 0.)
            with b.at(stage=stage):
                # The bottom boards disappear into the sloped ground.
                for j in range(6):
                    if j==0 and k in (0,8): continue
                    y=-1.018+j*.196
                    raise_end=.023*b.r.uniform(-1.,1.)
                    face=b.r.uniform(-.017,.018)
                    color=dark(oak if b.r.random()<.773 else old,b.r.uniform(.86,1.064))
                    if not j: color=dark(color,.72)
                    b.beam((-a-.012,y,side(a,face)),(-d+.014,y+raise_end,side(d,face)),
                           b.r.uniform(.081,.117),b.r.uniform(.161,.189),OAK,color)
                # Weathered cap and a few lengths of tie wire.
                if k not in ((3,7) if front else (0,4,5)):
                    y=.099+b.r.uniform(-.022,.028)
                    b.beam((-a,y,side(a,.019)),(-d,y-.016,side(d,.012)),.131,.062,OAK,old)
                if not front and k in (3,4,5):
                    start=(-a,-.181,side(a,-.165))
                    end=(-d,-.181,side(d,-.165))
                    q=(-(a+d)/2,-.341,side((a+d)/2,-.17))
                    b.rod(start,q,.014,RUST,OIL,6)
                    b.rod(q,end,.014,RUST,OIL,6)
        for i,x in enumerate(gaps):
            y=foot(x)
            z=side(x,-.105)
            top=b.r.uniform(.13,.267)
            with b.at(stage=.215+i*.031):
                knot=b.r.uniform(-.038,.038)
                edge=side(x,-.099+knot)
                b.beam((-x,y-.129,z),(-x+knot,top,edge),.124,.109,OAK,dark(oak,b.r.uniform(.74,.98)))
                b.box(-x+knot,top+.003,edge,.113,.013,.102,OAK,WHITE)
                for v in (-.509,-.051):
                    b.rod((-x,v,z),(-x,v,z-sign*.073),.019,RUST,RAIL,6)
                if i in (1,5,8):
                    b.box(-x+knot,top-.114,edge,.141,.072,.127,RUST,ZINC)
                    b.box(-x+knot,top-.112,edge-sign*.071,.067,.044,.015,RUST,GREEN)
            # Straps in the bank. Some ends are held by a rear picket.
            if i in [1,3,6,8]:
                tail=side(x,.954)
                with b.at(stage=.729+.018*i):
                    b.beam((-x,top-.028,z),(-x,.214,tail),.043,.046,RUST,OIL)
                    b.rod((-x,-.133,tail),(-x,.347,tail),.058,RUST,RAIL,7)
                    b.rod((-x,.278,tail),(-x,.331,tail),.061,RUST,ZINC,8)
    # Duckboards stay narrow. Both approach ramps are kept clear of
    # cross-bracing. A few separate risers follow the ends of the cut.
    for j in range(31):
        x=(j-15)*.203
        y=foot(x)-.043+b.r.uniform(-.009,.012)
        with b.at(-x,y,bend(x)+.104,turn=b.r.uniform(-.029,.029),stage=.372+j*.019):
            w=b.r.uniform(.156,.187)
            b.box(.0,.0,.0,w,.081,.687,OAK,dark(old,b.r.uniform(.73,1.08)))
            for k in [-1.,1.]:
                if j%4==1: continue
                b.rod((.0,.037,.244*k),(.0,.048,.244*k),.016,RUST,OIL,6)
    for s in [-1.,1.]:
        for k in range(6):
            x=s*(3.292+k*.292)
            a,bx=x-.116,x+.116
            with b.at(stage=.635+k*.053):
                b.beam((-a,foot(a)-.044,bend(a)+.036),(-bx,foot(bx)-.044,bend(bx)+.036),
                       .764,.087,OAK,dark(oak,.797+.021*k))
                b.box(-x,foot(x)+.019,bend(x)+.061,.068,.038,.603,OAK,old)


def package():
    import json
    import struct
    import fabric
    import pieces
    import bonds
    import plates
    import tears
    import shadows
    from works import field
    name='station5'
    fabric.OUT=WORK/'objects'
    form=field(5,9.9,3.9)
    form.save(name,(9.9,3.9))
    # Single material sheet, exactly the same surface streams as pack.gd.
    source=(fabric.OUT/(name+'.meshdata')).read_bytes()
    n,ni=struct.unpack('<II',source[:8])
    assert len(source)==8+4*(14*n+ni)+16 and ni%3==0
    bands={}
    chunks=[]
    pos=8
    for field,width in [('vertices',3),('normal',3),('uv',2),('uv2',2),('c',4),('i',0)]:
        bands[field]=len(chunks)
        length=4*(n*width if width else ni)
        chunks.append((pos,length))
        pos+=length
    (WORK/(name+'.raw')).write_bytes(source)
    (WORK/(name+'.json')).write_text(json.dumps(dict(parts=[bands],arrays=chunks)))
    print(n,'vertices',ni//3,'triangles')
    pieces.STAGE=bonds.SOURCE=WORK
    pieces.bake(name)
    prepared=[]
    for tool in [bonds,plates,tears]:
        target=tool.DEST/(name+'.bin')
        tool.DEST=WORK
        tool.bake(name)
        prepared.append((target,(WORK/(name+'.bin')).read_bytes()))
    shadows.replace(WORK/(name+'.panel'))
    for target,data in prepared:
        target.write_bytes(data)


if __name__=='__main__':
    package()
