# [FICTIONAL] Rubble and partial walls follow the game destruction stages.
from works import *


def car(van, paint):
    # Cross sections transcribed from street views. Roof rake, sills, glasshouse,
    # lamp clusters and tire hubs are all distinct surfaces. Front points to -Z.
    b = Fabric(151)
    data = [(-2.28,.73,.71,.69),(-2.09,.81,.91,.85),(-1.51,.84,.97,.94),
            (-.81,.86,1.41,.94),(-.45,.86,1.53,.95),(.72,.86,1.51,.95),
            (1.28,.85,1.38,.94),(1.82,.82,1.05,.94),(2.08,.79,.96,.92),(2.13,.72,.81,.8)]
    if van:
        data = [(-2.39,.83,.84,.82),(-2.23,.93,1.03,1.01),(-1.82,.96,1.12,1.09),
                (-1.13,.96,1.91,1.11),(-.86,.965,2.04,1.11),(-.2,.967,2.11,1.12),
                (.72,.967,2.11,1.12),(2.12,.96,2.09,1.12),(2.29,.91,2.03,1.12),(2.34,.87,1.95,1.11)]
    z0 = data[0][0]
    z1 = data[-1][0]
    def section(info,s):
        z,w,top,belt=info
        q = .88 if van else .773
        return [(s*(w-.09),.254,z),(s*w,.415,z),(s*w,.625,z),(s*(w-.041),belt-.029,z),
                (s*(w-.075),belt,z),(s*w*q,max(belt,top-.073),z),(s*w*(q-.064),top-.016,z),(0,top,z)]
    for s in [-1,1]:
        for j in range(1,len(data)):
            a = section(data[j-1],s)
            c = section(data[j],s)
            for i in range(len(a)-1):
                glass = (i==4 and 3<j<(6 if van else 8)) or (i>=4 and (j==3 or (not van and j==7)))
                fx = GLAZE if glass else METAL
                color = (.19,.27,.316) if glass else (RAIL if i==0 else paint)
                b.face([a[i],c[i],c[i+1],a[i+1]],LIME,color,fx=fx,both=True)
            if j in ((3,5) if van else (3,5,7)):
                b.beam(c[4],c[5],.064,.076,LIME,BLACK)
            if j==5 or (not van and j==7):
                b.rod(c[1],c[3],.011,LIME,BLACK,4)
            if j in ((4,) if van else (4,6)):
                b.box(c[3][0],c[3][1]-.1,c[3][2]-.07,.065,.033,.163,RUST)
        b.beam(section(data[2],s)[5],section(data[3],s)[5],.053,.064,LIME,paint,METAL)
        b.beam(section(data[3],s)[4],section(data[5],s)[4],.041,.027,LIME,RAIL,METAL)
        za,ya = data[2][0], data[2][2]
        b.beam((.16*s,ya+.018,za-.012),(.56*s,ya+.082,za+.068),.027,.019,LIME,BLACK)
        if not van:
            b.beam((.54*s,1.543,-.39),(.54*s,1.523,.72),.046,.051,LIME,RAIL,METAL)
            b.beam((.54*s,1.524,.72),(.54*s,1.36,1.17),.041,.048,LIME,RAIL,METAL)
        for z in ((-1.49,1.49) if van else (-1.36,1.31)):
            x = .9 if van else .804
            r = .347 if van else .315
            def wheel(a,d,rad,k):
                b.rod((a*s,r-.018,z),(d*s,r-.018,z),rad,LIME,k,18)
            wheel(x-.2,x+.055,r,BLACK)
            wheel(x+.051,x+.074,r*.657,RAIL)
            wheel(x+.074,x+.083,r*.562,BLACK)
            wheel(x+.082,x+.089,r*.234,ZINC)
            # Rolled wheel-arch lips and the shadowed return above the rubber.
            for i in range(11):
                def arc(j,d):
                    a = j*pi/11
                    return ((x+.076)*s,r-.019+sin(a)*(r+d),z+cos(a)*(r+d))
                b.face([arc(i,0),arc(i+1,0),arc(i+1,.062),arc(i,.062)],LIME,BLACK,both=True)
                b.face([arc(i,.059),arc(i+1,.059),arc(i+1,.096),arc(i,.096)],LIME,paint,fx=METAL,both=True)
            for n in range(6):
                a = n*pi/3
                b.beam(((x+.089)*s,r-.018,z),((x+.09)*s,r-.018+r*.559*cos(a),z+r*.559*sin(a)),.035,.031,LIME,ZINC)
        b.beam((.74*s,1.08 if not van else 1.26,-.785),(.919*s,1.12 if not van else 1.39,-.81),.061,.08,LIME,BLACK)
        b.box(.86*s,1.15 if not van else 1.39,-.83,.21,.115,.168,LIME,BLACK)
        b.box(.925*s,1.19 if not van else 1.42,-.86,.184,.109,.144,LIME,paint,METAL)
    for j in (0,-1):
        b.face(section(data[j],1)+section(data[j],-1)[-2::-1],LIME,paint,fx=METAL,both=True)
    b.box(0,.42,z0-.012,1.51,.19,.117,LIME,RAIL)
    b.box(0,.417,z1+.02,1.51,.195,.122,LIME,BLACK)
    b.box(0,.574,z0-.044,.77,.17,.07,SHUTTER,BLACK)
    for y in [.515,.567,.619]:
        b.box(0,y,z0-.084,.703,.011,.027,LIME,RAIL,METAL)
    for s in [-1,1]:
        b.box(.552*s,.643,z0-.031,.37,.16,.09,LIME,BLACK)
        b.box(.553*s,.653,z0-.051,.346,.115,.095,LIME,WHITE,GLAZE)
        b.box(.703*s,.651,z0-.057,.059,.095,.102,LIME,GOLD,GLAZE)
        b.box(.646*s,.687,z1+.013,.236,.199,.074,LIME,(.74,.129,.085),GLAZE)
    for z in (z0-.094,z1+.088):
        b.box(0,.421,z,.466,.112,.031,LIME,WHITE)
        b.box(0,.418,z,.332,.05,.037,LIME,RAIL)
    if van:
        for s in [-1,1]:
            b.box(.39*s,1.43,z1+.008,.69,.62,.047,LIME,STEEL,GLAZE)
            b.box(.967*s,.845,.524,.021,.095,2.69,LIME,STEEL)
        b.box(0,1.16,z1+.034,.023,1.45,.023,LIME,OIL)
    return b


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
