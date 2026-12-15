# [FICTIONAL] Building dimensions, staging, foliage and lighting are artistic choices.
"""Metric pitched, hipped, industrial and access roofs. All elevations are
relative to the wall plate, so the same fittings work on conversions and houses.
"""
from fabric import *


def aerial(b, x, y, z):
    with b.at(x,y,z,turn=b.r.uniform(-.67,.63)):
        b.rod((0,-.31,0),(0,1.845,0),.027,LIME,RAIL,5,end=.018)
        b.rod((-.37,1.65,0),(.83,1.65,0),.019,LIME,RAIL,5)
        for i in range(6):
            a = i*.202-.298
            d = .41-.037*i
            b.rod((a,1.654,-d),(a,1.654,d),.012,LIME,ZINC,4,caps=False)
        b.box(0,.09,0,.152,.148,.163,RUST,BLACK)


def rooflight(b, x, y, z, w, d, slope):
    # Wired glass in a raised skylight curb. The short lead apron laps onto
    # the weather side of the roof; top bars run downslope, not across it.
    with b.at(x,y,z):
        def surface(a,c,r,s,offset,finish,color,fx):
            p=[(u,offset+slope*v,v) for u,v in [(a,r),(c,r),(c,s),(a,s)]]
            b.face(p,finish,color,[(.5,.49),(.74,.49),(.74,.016),(.5,.016)],fx)
        a,c,r,s = -w*.5,w*.5,-d*.5,d*.5
        surface(a-.15,c+.15,r-.19,s+.08,.053,RUST,RAIL,METAL)
        surface(a,c,r,s,.125,PANE,(.51,.59,.63),HALL_GLASS)
        for k in (r,s):
            b.box(0,slope*k+.087,k,w+.11,.168,.063,LIME,OIL,METAL)
        n = max(2, round(w/.51))
        for i in range(n+1):
            u = a+w*i/n
            b.beam((u,slope*r+.093,r),(u,slope*s+.093,s),.055,.137,LIME,RAIL,METAL)
        b.box(0,.152,0,w,.048,.039,RUST,RAIL)


def stack(b, x, z, peak, slope):
    high = peak+b.r.uniform(.42,.73)
    bottom = peak-z*slope
    b.box(x,(bottom+high)*.5-.21,z,.79,high-bottom+.42,.58,BRICK,(.73,.69,.61))
    # Folded skirt, dark soot courses, stone cap and flared clay pots.
    with b.at(x,bottom,z):
        points = [(-.535,-.46),(.535,-.46),(.538,.44),(-.522,.44)]
        b.face([(p,.069-q*slope,q) for p,q in points],RUST,RAIL,fx=METAL)
        for side in (-1,1):
            b.beam((side*.403,.433*slope+.135,-.426),(side*.403,.134-.42*slope,.423),.058,.174,RUST,RAIL)
            b.box(0,.128-side*.311*slope,side*.311,.821,.157,.055,RUST,RAIL)
    b.box(x,high-.163,z,.862,.135,.642,BRICK,RAIL)
    b.box(x,high-.032,z,.95,.133,.72,STONE,(.74,.72,.66))
    for i in (-.201,.207):
        h = b.r.uniform(.36,.55)
        b.rod((x+i,high+.037,z),(x+i,high+h,z),.143,LIME,RUSSET,10,end=.108)
        b.rod((x+i,high+h-.058,z),(x+i,high+h+.021,z),.131,LIME,RUSSET,10)
        b.rod((x+i,high+h+.02,z),(x+i,high+h+.024,z),.095,LIME,BLACK,10)
    return high


def flat(b, t, w, d, finish):
    with b.at(stage=.84):
        b.box(0,t+.04,0,w+.16,.15,d+.16,finish,(.72,.76,.77),ROOF)
        for x,z,width,turn in b.sides():
            with b.at(x,t+.31,z,turn):
                b.box(0,0,0,width+.02,.55,.24,b.m,b.paint)
                n = round(width/1.33)
                cap = (width+.16)/n
                for k in range(n):
                    b.box(cap*(k+.5-n*.5),.303,0,cap-.011,.071,.34,STONE,
                          dark(WHITE,b.joinery.uniform(.79,.99)),bottom=False)
                b.box(0,-.125,.197,width-.18,.109,.169,TAR,RAIL)
                # Folded drip flashing under the coping and rain heads at
                # the two existing downpipes. The wall returns crest above it.
                b.box(0,.227,-.123,width,.058,.041,RUST,RAIL,METAL)
                if abs(turn)<.001 or abs(turn-pi)<.001:
                    outlet = (.5*width-.29)*(-1 if turn else 1)
                    b.box(outlet,-.245,-.247,.344,.302,.416,RUST,OIL,METAL)
                    b.box(outlet,-.094,-.25,.396,.068,.452,RUST,RAIL,METAL)
        # Bitumen bays are torch-welded. Wide overlap patches at the foot of
        # the risers and discoloured valleys break up the area between them.
        for i in range(int(d)-1):
            b.box(0,t+.119,i+1-d*.5,w-.42,.017,.065,TAR,RAIL)
        # Broad welded repairs and a rough line of individual duckboards
        # protecting the membrane on the service route to the two fans.
        for j in range(4):
            x,z = w*b.joinery.uniform(-.375,.365),d*b.joinery.uniform(-.399,.394)
            with b.at(x,t+.136+j*.002,z,turn=b.joinery.uniform(-.23,.197)):
                b.face([(-.535,0,-.35),(.624,0,-.35),(.607,0,.296),(-.522,0,.279)],
                       TAR,dark(WHITE,b.joinery.uniform(.55,.79)))
        for i in range(7):
            x = -.294*w+i*w*.078
            b.box(x,t+.158,-.021*d,w*.078-.048,.054,.64,STONE,
                  dark(WHITE,b.joinery.uniform(.61,.758)),bottom=False)
        b.hvac(.16*w,t+.638,.17*d)
        b.hvac(.16*w+1.45,t+.638,.17*d)
        for s in (-1,1):
            b.box(.16*w+.731,t+.209,.17*d+s*.194,2.72,.198,.123,RUST,RAIL)
        for i in (0,1):
            z = .17*d-.073+i*.16
            b.rod((-w*.219,t+.195,z),(.16*w,t+.195,z),.047,RUST,OIL,6)
            b.rod((-w*.216,t+.195,z),(-w*.216,t+.195,-.16*d),.049,LIME,ZINC,6)
        if b.levels >= 2:
            b.box(-w*.22,t+1.161,-d*.17,2.73,2.106,2.05,b.m,dark(b.paint,.87))
            b.box(-w*.22,t+2.26,-d*.17,2.98,.141,2.28,TAR)
            z = -d*.17-1.069
            b.box(-w*.22-.189,t+1.091,z,1.031,1.948,.127,LIME,STEEL,METAL)
            b.box(-w*.22-.527,t+1.057,z-.073,.122,.207,.058,RUST)
            b.box(-w*.22+.317,t+1.893,z-.067,.139,.113,.198,LIME,WHITE,BULB)
            aerial(b,-w*.22+.85,t+2.34,-d*.17-.46)
        else:
            b.box(-w*.21,t+.44,-d*.17,2.2,.58,1.21,SHUTTER,RAIL)
            b.box(-w*.21,t+.77,-d*.17,2.29,.13,1.32,RUST)
            aerial(b,-w*.21,t+.817,-d*.17)
        rooflight(b,.216*w,t+.168,-.217*d,1.67,1.43,.055)
        for i in range(3):
            x,z = -w*.39+i*.382, .326*d
            b.rod((x,t+.106,z),(x,t+.782,z),.091,SHUTTER,RAIL,8)
            b.rod((x,t+.781,z),(x,t+.869,z),.136,RUST,ZINC,8,end=.067)


def pitched(b, finish, rise, has_stack):
    w,d,t = b.w, b.d, b.top
    half, end = d*.5+.35, w*.5+.33
    y = t-.07
    slope = rise/half
    run = sqrt(half*half+rise*rise)
    hip = min(half*.88,end*.69) if b.role<0 and (finish==TILE or b.m==STONE) else 0.
    if not hip:
        for side in (-1,1):
            with b.at(side*w*.5,0,0,side*pi*.5,stage=.69):
                b.face([(-d/2,t,0),(d/2,t,0),(0,t+rise-.082,0)],b.m,b.paint,fx=FACADE,shade=(.79,.79,.52),both=True)
                b.front(-.27,t+.25,.27,t+.73,-.011,PANE,WHITE,(.756,.51,.991,.987))
                for k in (-.263,.263):
                    b.box(k,t+.49,-.032,.061,.57,.08,LIME,b.trim)
                b.box(0,t+.753,-.039,.65,.071,.114,RUST,RAIL)
    for side in (0,1):
        with b.at(turn=side*pi):
            # A stagger of slate repairs and rain-darkened laps, or distinct
            # standing-seam roofs of lightly bowed galvanised panels.
            # Eleven photographed slate courses per tile. Match every real
            # lap to a scan seam instead of cutting across the middle of slates.
            rows = 1 if finish==IRON else max(1,round(run/(.21 if finish==SLATE else .349)))
            cols = round(2*end/.87) if finish==IRON else (2 if hip else 4)
            uoff = b.r.random()
            def roofpt(u,q,lift):
                x = (end-hip*q)*(2*u-1)
                sag = .042*sin(pi*u)*sin(pi*.5+pi*.28*q) if not hip else 0.
                return x,y+q*rise+lift-sag,half*(q-1)
            # Continuous soffit boards close the back of the joints. Visible
            # from below after a breach, well behind the overlapping courses.
            with b.at(stage=.699):
                b.face([roofpt(0,0,-.064),roofpt(0,1,-.064),roofpt(1,1,-.064),roofpt(1,0,-.064)],OAK,RAIL)
                n = round((end-hip)*1.7)
                for i in range(1,n):
                    b.beam(roofpt(i/n,0,-.122),roofpt(i/n,1,-.122),.071,.113,OAK,RAIL)
            for i in range(rows):
                q,r = i/rows,(i+1)/rows
                lap = .018 if rows>1 else .003
                with b.at(stage=.73+.14*q):
                    for j in range(cols):
                        u,v = j/cols,(j+1)/cols
                        p=[roofpt(u,q,lap),roofpt(v,q,lap),roofpt(v,r,0),roofpt(u,r,0)]
                        repeats = rows/11 if finish==SLATE else run/METRES[finish]
                        uv=[(x/METRES[finish]+uoff,-(z+half)*repeats/half) for x,_,z in p]
                        shade = b.r.uniform(.78,.957) if finish==IRON else b.r.uniform(.93,1)
                        if finish==IRON and b.r.random() < .072:
                            shade *= .74
                        b.face(p,finish,dark(NAT,shade),uv,ROOF,both=True)
                        if rows>1:
                            b.face([roofpt(u,q,-.008),roofpt(v,q,-.008),p[1],p[0]],finish,RAIL)
                        elif j>0:
                            b.beam(p[0],p[3],.032,.068,RUST,ZINC,METAL)
            with b.at(stage=.872):
                b.box(0,y-.079,-half+.02,end*2,.153,.14,OAK,dark(b.trim,.77))
                b.rod((-end,y-.079,-half-.081),(end,y-.079,-half-.081),.082,LIME,OIL,7)
                b.rod((-end,y-.023,-half-.157),(end,y-.023,-half-.157),.017,RUST,ZINC,5,fx=METAL)
                for i in range(round(w/.83)):
                    b.box(.83*i-w*.5+.36,y-.083,-half-.062,.049,.173,.203,RUST,RAIL)
                if hip:
                    with b.at(turn=pi*.5):
                        b.face([(-half,y+.009,-end),(half,y+.009,-end),(0,y+rise,hip-end)],finish,
                               (.91,.91,.89),[(-half/2,0),(half/2,0),(0,-run/2)],ROOF,both=True)
                        b.box(0,y-.063,-end+.054,2*half,.15,.124,OAK,b.trim)
                for sign in (-1,1):
                    b.beam((sign*end,y,-half),(sign*(end-hip),y+rise,.018),.141,.14,RUST,RAIL)
    with b.at(stage=.889):
        length = 2*(end-hip)
        n = max(1,round(length/.76))
        for i in range(n):
            x = length*(i/n-.5)
            b.rod((x,y+rise-.021,0),(x+length/n+.012,y+rise-.021,0),.123,finish,
                  dark(WHITE,b.r.uniform(.67,.93)),7,end=.104)
        if has_stack:
            x = min(w*.31,end-hip-.548)*b.r.choice([-1,1])
            z = b.r.uniform(.079,.151)*d
            high = stack(b,x,z,y+rise,slope)
            if b.role==0 or b.r.random()<.58:
                aerial(b,x+.32,high+.068,z+.257)
            if b.role==0:
                # A low, lead-flashed access light on the clear side of the
                # command attic, opposite the stack and clear of the dormer.
                with b.at(turn=pi):
                    rooflight(b,x,y+rise*.432,-.568*half,1.569,1.291,slope)
                for wall in (0,pi):
                    with b.at(turn=wall):
                        # Iron snow rails on the deep eave. Stands remain
                        # individually visible against a blanketed winter roof.
                        for k in range(10):
                            u = w*(k/9-.5)*.957
                            b.beam((u,y+.51*slope,-half+.51),(u,y+.51*slope+.211,-half+.48),.037,.054,RUST,RAIL)
                        for lift in (.112,.206):
                            b.rod((-w*.483,y+.51*slope+lift,-half+.48),(w*.483,y+.51*slope+lift,-half+.48),.023,RUST,RAIL,6)
        if finish==IRON:
            with b.at(turn=pi if b.role==1 else 0):
                for i in (-1,1):
                    rooflight(b,w*.245*i,y+rise*.488,-.512*half,1.719,run*.379,slope)
        elif not hip:
            for i in range(2):
                x,z = -w*.392+i*.23,half*.41
                h = y+rise*.59
                b.rod((x,h-.094,z),(x,h+.048,z),.167,RUST,OIL,8,end=.112)
                b.rod((x,h,z),(x,h+.532-.094*i,z),.069,LIME,RAIL,7)
