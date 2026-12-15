# [FICTIONAL] Structure dimensions and dressing match the game footprints.
from houses import *


def pallet(b,w=1.2):
    for x in (-.4,0,.4):
        b.box(x*w,.077,0,.12,.15,.94,OAK)
    for i in range(5):
        b.box(0,.163,(i-2)*.195,w,.05,.161,OAK,WHITE)
    for y in range(b.r.randint(1,3)):
        b.box(0,.39+y*.395,0,w*.92,.396,.84,OAK,(.87,.82,.7))
        for i in [-.31,.31]:
            b.box(w*i,.39+y*.395,0,.055,.402,.863,LIME,RAIL)


def barrel(b,color):
    b.rod((0,0,0),(0,.901,0),.292,LIME,color,13)
    for y in (.017,.29,.603,.888):
        b.rod((0,y-.012,0),(0,y+.012,0),.304,RUST,WHITE,13,caps=False)
    b.rod((.156,.894,0),(.156,.923,0),.036,RUST,WHITE,6)


def garage(seed,w,d,role):
    flight = role==3
    high = 5.31 if flight else 4.49
    b = Building(seed,w,d,IRON,WHITE,STEEL,role=role)
    b.h = high
    b.top = t = high+.29
    b.deck()
    for i,(x,z,width,turn) in enumerate(b.sides()):
        with b.at(x,0,z,turn,stage=.29+i*.094):
            # Reinforced base, bent iron returns, trussed steel window band.
            if i:
                b.box(0,.91,0,width,1.26,.17,STONE,fx=FACADE)
                b.box(0,2.37,0,width,1.68,.105,IRON,(.75,.78,.78),FACADE)
                b.box(0,t-.29,0,width,.59,.14,IRON,WHITE,FACADE)
                count = max(3,round(width/1.78))
                for j in range(count):
                    left = width*(j/count-.5)
                    right = left+width/count
                    b.front(left,3.16,right,t-.54,0,PANE,(.65,.7,.735),(.501,.02,.749,.49),
                            HALL_LIT if j%4==0 else HALL_GLASS,both=True)
                    b.box(left,(t+2.56)*.5,-.037,.097,t-3.57,.18,LIME,STEEL)
                    b.box((left+right)*.5,(t+2.56)*.5,-.047,.042,t-3.64,.086,LIME,RAIL)
                    b.box((left+right)*.5,(t+2.51)*.5,-.061,right-left,.06,.078,LIME,RAIL)
                    if j%2==0:
                        b.box(left,t*.5,-.092,.2,t,.14,LIME,STEEL)
                b.box(0,3.19,-.046,width,.087,.12,LIME,STEEL)
                b.box(0,1.53,-.097,width,.086,.15,RUST,RAIL)
                b.box(0,.381,-.084,width-.244,.26,.072,BRICK,RAIL)
                if i==2:
                    b.box(0,1.377,-.128,1.274,2.249,.139,LIME,STEEL)
                    b.front(-.433,1.455,.433,2.218,-.204,PANE,WHITE,(.012,.012,.24,.48),HALL_GLASS)
                    b.box(.442,1.172,-.221,.172,.081,.069,RUST)
                    for j in (-1,1):
                        b.box(j*.67,1.389,-.166,.111,2.38,.19,RUST)
                    b.box(0,2.602,-.414,1.793,.113,.815,IRON,RAIL)
                    b.box(0,-.137,-.437,1.578,.81,.795,STONE,fx=FOOTING,bottom=False)
                else:
                    # Punched louvres, cable clips and meter box on the return.
                    b.front(-1.881,1.824,-.411,2.806,-.175,PANE,WHITE,(.761,.513,.982,.983))
                    b.box(-1.137,2.816,-.191,1.62,.109,.252,RUST,RAIL)
                    b.box(1.78,1.163,-.205,.664,.973,.249,LIME,ZINC)
                    b.box(1.81,1.334,-.339,.321,.113,.026,LIME,BLACK)
                    b.box(1.81,1.182,-.338,.123,.066,.032,LIME,GOLD)
                    for j in (-1,1):
                        b.rod((1.78+j*.162,.037,-.186),(1.78+j*.162,3.19,-.186),.031,RUST,RAIL,6)
                if i!=2:
                    b.drain(width,t)
            for xx in (-width/2,width/2):
                b.box(xx,t*.5,0,.25,t,.25,LIME,OIL)
            if i==0:
                opening = w*.83 if flight else w*.367
                centers = [0.] if flight else [-w*.215,w*.215]
                bottom = t-1.08
                a = -w*.5
                for center in centers:
                    l,r = center-opening/2,center+opening/2
                    b.box((a+l)/2,t*.5,0,l-a,t,.22,STONE,(.83,.81,.73))
                    for j in [l,r]:
                        b.box(j,t*.5,-.113,.179,t,.27,LIME,STEEL)
                        for y in (.44,.76,1.08,1.4):
                            b.box(j,y,-.253,.174,.112,.019,LIME,GOLD)
                    # Sections roll under the header as finished units approach release.
                    with b.at(stage=.82):
                        b.front(l,.285,r,bottom,.089,SHUTTER,(.67,.72,.76),fx=GATE,both=True)
                        b.box(center,.332,.075,opening,.095,.078,LIME,BLACK,GATE)
                        b.box(center,bottom-.055,-.123,opening+.2,.195,.34,LIME,OIL)
                        b.box(center,bottom+.075,-.163,opening+.26,.103,.31,RUST)
                        b.box(center,bottom-.21,-.197,.84,.049,.08,LIME,GOLD,ACTIVITY)
                        b.box(center,-.194,-.37,opening,.89,.79,STONE,fx=FOOTING,bottom=False)
                        b.box(center,-.241,-.824,opening,.699,.242,STONE,fx=FOOTING,bottom=False)
                    a = r
                b.box((w*.5+a)*.5,t*.5,0,w*.5-a,t,.22,STONE)
                b.box(0,t-.49,0,w,.99,.19,IRON,(.77,.76,.71),FACADE)
                with b.at(stage=.89):
                    b.label(0,t-.49,-.349,3.07,role if role>=0 else 4)
                    for k in (-.44,.44):
                        b.box(w*k,t-.52,-.228,.67,.52,.055,LIME,WHITE,FLAG if role!=-1 else 0)
                    b.box(0,t-.025,-.105,w+.41,.18,.31,LIME,STEEL)
                    for side in (-1,1):
                        x = w*.456*side
                        b.rod((x,-.118,-.611),(x,.836,-.611),.091,RUST,(.959,.625,.258),9)
                        b.rod((x,.558,-.611),(x,.659,-.611),.093,LIME,WHITE,9,caps=False)
                        b.box(x,t-1.183,-.179,.162,.288,.19,RUST)
                        b.beam((x,t-1.14,-.173),(x,t-1.038,-.61),.065,.057,LIME,OIL)
                        b.box(x,t-1.122,-.62,.423,.128,.241,LIME,OIL)
                        b.box(x,t-1.202,-.62,.346,.059,.187,LIME,WHITE,BULB)
    # Back scene 8–10 m behind the operable doors. Racks, stock and ceiling trusses
    # remain distinct from the perspective-corrected workbench photograph.
    with b.at(stage=.57):
        b.front(-w/2,.29,w/2,3.57,d/2-.129,ROOM,(.55,.53,.52),(.008,.006,.991,.491))
        for z in [-.34*d,0,.36*d]:
            b.box(0,t-.36,z,w,.18,.14,RUST)
            for side in [-1,1]:
                b.beam((side*w*.5,t-.37,z),(0,t+(.89 if z==0 else .16),z),.09,.135,RUST)
                b.box(w*side*.208,t-.49,z,2.4,.055,.16,LIME,WHITE,BULB)
        for side in [-1,1]:
            for j in [-1,0,1]:
                with b.at(side*(w/2-.87),.28,j*1.5):
                    pallet(b)
            b.box(side*w*.273,.294,0,.093,.015,d*.93,LIME,GOLD)
        b.box(.38*w,1.62,d*.21,.33,2.8,.32,RUST)
        b.box(.38*w,2.94,d*.21,1.89,.24,.41,LIME,GOLD)
    if flight:
        # Segmental hangar roof with raised seams, deep end ribs and ventilation.
        count = 18
        for j in range(count):
            def arch(q):
                return (w*.5+.32)*sin(q*.98)/sin(.98), t-.12+4.4*(cos(q*.98)-cos(.98))
            x1,y1 = arch(j*2/count-1)
            x2,y2 = arch((j+1)*2/count-1)
            with b.at(stage=.66+.19*j/count):
                z = d*.5+.39
                color = dark((.854,.88,.871),b.r.uniform(.819,1))
                b.face([(x1,y1,-z),(x2,y2,-z),(x2,y2,z),(x1,y1,z)],IRON,color,
                       [(0,j*.7),(0,(j+1)*.7),(2*z/1.8,(j+1)*.7),(2*z/1.8,j*.7)],ROOF,both=True)
                if j in (4,5,12,13):
                    for low in (-z*.78,z*.239):
                        high = low+.542*z
                        b.face([(x1,y1+.06,low),(x2,y2+.06,low),(x2,y2+.06,high),(x1,y1+.06,high)],
                               PANE,(.448,.511,.486),[(.01,.49),(.239,.49),(.239,.018),(.01,.018)],HALL_GLASS)
                        for x,y in ((x1,y1),(x2,y2)):
                            b.box(x,y+.07,(low+high)*.5,.079,.129,high-low,LIME,RAIL)
                        for i in range(5):
                            q = low+i*(high-low)*.25
                            b.beam((x1,y1+.068,q),(x2,y2+.068,q),.071,.139,RUST,RAIL)
                for side in (-1,1):
                    b.face([(x1,t-.14,side*d*.5),(x2,t-.14,side*d*.5),(x2,y2,side*d*.5),(x1,y1,side*d*.5)],IRON,(.65,.69,.71),both=True)
                    b.beam((x1,y1,side*z),(x2,y2,side*z),.17,.22,LIME,STEEL)
                if j%2==0:
                    b.rod((x1,y1,-z),(x1,y1,z),.047,LIME,RAIL,6)
    else:
        b.roof(IRON,1.46,False)
    with b.at(stage=.91):
        for x in [-.27*w,0,.27*w]:
            top = t+(1.98 if flight else 1.38)
            b.rod((x,t-.04,0),(x,top+.46,0),.31,SHUTTER,ZINC,12)
            b.rod((x,top+.45,0),(x,top+.57,0),.46,RUST,WHITE,12,end=.24)
            b.rod((x,top+.293,0),(x,top+.385,0),.339,RUST,RAIL,12)
            b.rod((x,top+.217,0),(x,top+.236,0),.33,LIME,OIL,12,caps=False)
    if role>=0:
        b.scaffold()
    return b


def bank(b, width, depth, height):
    # Irregular packed earth with independently drifting crest and toe lines.
    count = max(5,round(width/.41))
    last = None
    for i in range(count+1):
        x = width*(i/count-.5)
        h = height*b.r.uniform(.9,1.06)
        now = [(x,-.175,-depth*.5), (x,h*.58,-depth*b.r.uniform(.35,.4)),
               (x,h,-depth*.21), (x,h*.9,depth*.25), (x,-.19,depth*.5)]
        if last:
            for k in range(4):
                b.face([last[k],now[k],now[k+1],last[k+1]],SOIL,WHITE,both=True)
        if i==0 or i==count:
            b.face(now,SOIL,WHITE,both=True)
        last = now


def field(k,w,d):
    b = Fabric(2913+k)
    if k==4:
        # Converted concrete works shelter with a deep, shadowed entrance.
        b.box(0,-.27,0,w-.23,.88,d-.31,STONE,bottom=False)
        for s in (-1,1):
            with b.at(stage=.16 if s<0 else .37):
                b.box(s*w*.375,1.27,0,1.28,2.31,d-1.34,STONE)
                b.box(s*w*.234,1.25,-d*.34,2.01,2.21,.68,STONE)
                with b.at(s*w*.396,0,0,s*pi*.5):
                    bank(b,d-.33,1.51,1.43)
        with b.at(stage=.48):
            b.box(0,1.23,d*.29,w-1.5,2.42,.68,STONE,RAIL)
            b.front(-1.02,.14,1.02,2.41,-.72,SHUTTER,BLACK,both=True)
            b.box(0,2.53,0,w-.54,.47,d-.49,STONE)
        with b.at(stage=.76):
            with b.at(y=2.71):
                bank(b,w-.89,d-.77,.45)
            b.box(0,2.35,-d*.44,2.22,.29,.36,RUST)
            b.box(0,2.34,-d*.47,.66,.13,.14,LIME,WHITE,BULB)
            b.box(-1.32,1.22,-d*.409,.32,1.73,.088,LIME,WHITE,FLAG)
            b.box(0,.08,-d*.415,1.93,.11,.95,STONE)
            # Old civic service entrance: rain channel, name board, surface
            # drains and chipped precast soffit blocks between the banks.
            b.label(1.401,1.744,-d*.411,.694,8)
            b.box(0,.151,-d*.419,1.581,.054,.178,SHUTTER,RAIL)
            for s in (-1,1):
                b.box(s*.923,1.23,-.75,.107,2.136,.123,RUST)
                b.rod((s*2.619,.021,-d*.411),(s*2.619,2.517,-d*.411),.088,LIME,RAIL,7)
                b.box(s*2.619,.278,-d*.411,.31,.487,.284,STONE)
                b.box(s*2.467,2.621,-d*.451,1.729,.163,.194,STONE,(.786,.777,.709))
                with b.at(s*w*.375,0,0,s*pi*.5):
                    for i in range(6):
                        b.box((i-2.5)*.738,2.078,-.648,.715,.083,.117,RUST,RAIL)
                    b.front(-1.746,1.558,-.614,1.977,-.659,PANE,RAIL,(.768,.519,.986,.981))
                    b.box(1.617,1.958,-.672,.289,.429,.082,RUST,OIL)
                    b.box(1.617,1.976,-.721,.176,.094,.031,LIME,WHITE)
    elif k==5:
        for i,s in enumerate((-1,1)):
            with b.at(0,0,s*d*.327,i*pi,stage=i*.29):
                bank(b,w,1.31,.67)
                for j in range(5):
                    b.box(0,-.287+j*.19,.537,w-.06,.177,.084,OAK)
                for j in range(10):
                    b.box(w*(j/10-.45),.154,.59,.106,1.26,.085,RUST)
        for j in range(18):
            with b.at(stage=.36+j*.033):
                b.box(w*(j/18-.472),-.281,0,w/18-.04,.09,.96,OAK,dark(RAIL,b.r.uniform(.74,1.26)))
                for z in (-.346,.346):
                    b.rod((w*(j/18-.472),-.244,z),(w*(j/18-.472),-.226,z),.031,RUST,OIL,6)
    elif k==6:
        # Abstract ground-control tile and survey tabs, no device geometry.
        for i in range(4):
            with b.at(turn=i*pi*.5,stage=i*.21):
                b.box(.62,.005,-.62,.48,.046,.42,OAK,RAIL)
                b.box(.63,.033,-.62,.224,.017,.22,LIME,GOLD)
                b.rod((.74,-.088,-.69),(.75,.34,-.69),.018,LIME,WHITE,6)
                b.face([(.75,.18,-.69),(.98,.32,-.69),(.75,.34,-.69)],LIME,GOLD,both=True)
                b.box(.631,.053,-.612,.112,.018,.261,LIME,WHITE)
                b.box(.61,.067,-.617,.041,.012,.223,RUST,RAIL)
    elif k==7:
        for i in range(7):
            x = (w-.22)*(i/6-.5)
            with b.at(stage=.131*i):
                b.box(x,.46,.02,.079,1.24,.086,RUST)
                b.box(x,.96,.02,.09,.12,.10,LIME,WHITE)
                b.box(x,.074,.02,.159,.272,.157,STONE,RAIL)
                b.box(x,1.083,.02,.111,.061,.126,RUST)
                if i:
                    for y in (.24,.58,.86):
                        prev = (x-(w-.22)/6,y,0)
                        for j in range(1,5):
                            point_ = (x-(w-.22)/6*(1-j/4),y-.077*sin(j*pi/4),.023*sin(j*pi/4))
                            b.rod(prev,point_,.014,LIME,ZINC,4,caps=False)
                            prev = point_
    else:
        for j,(x,z) in enumerate([(-1.43,-.57),(0,.59),(1.43,-.57)]):
            with b.at(x,0,z,stage=.35*j):
                b.rod((0,-.16,0),(0,1.21,0),.78,STONE,WHITE,4,end=.403)
                b.rod((0,.88,0),(0,1.,0),.5,LIME,RAIL,4,end=.47)
                b.rod((0,1.2,0),(0,1.26,0),.405,STONE,WHITE,4,end=.34)
                b.rod((0,.114,0),(0,.168,0),.768,STONE,RAIL,4,end=.746)
                b.rod((0,1.017,0),(0,1.094,0),.476,LIME,(.873,.673,.357),4,end=.447)
    return b
