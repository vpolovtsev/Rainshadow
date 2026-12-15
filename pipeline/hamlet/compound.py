# [FICTIONAL] Building dimensions, staging, foliage and lighting are artistic choices.
"""The station service court. X points to the observer's right from the forecourt.
Wall-side furniture shares each facility's shell, construction stages and breach plane.
The walk and utility spans are separate because only the starting pair share a plot.
"""
from fabric import *
import garden

DUST = (.79,.76,.69)
ENAMEL = (.84,.78,.59)
YELLOW = (.87,.61,.19)


def post(b):
    # Galvanised collar, peeling paint, separate reflective band and a worn cap.
    b.rod((0,-.067,0),(0,.067,0),.143,STONE,DUST,8)
    b.rod((0,.065,0),(0,.22,0),.098,RUST,RAIL,9,end=.082)
    b.rod((0,.21,0),(0,.86,0),.082,RUST,YELLOW,9)
    b.rod((0,.635,0),(0,.737,0),.084,LIME,WHITE,9,caps=False)
    b.rod((0,.85,0),(0,.895,0),.087,RUST,OIL,9,end=.052)


def water(b):
    # Pallet tank with an iron cage, a filler cap, a paper ticket and a drain.
    for x in (-.443,0,.443):
        b.box(x,.072,0,.163,.144,.91,RUST)
    b.box(0,.149,0,1.156,.062,.995,OAK)
    b.box(0,.69,0,1.077,.986,.904,LIME,(.79,.81,.71))
    b.box(0,1.19,0,.91,.066,.76,LIME,DUST)
    b.rod((0,1.2,0),(0,1.31,0),.159,LIME,BLACK,12)
    for k in range(4):
        y = .244 + .305*k
        for s in (-1,1):
            b.box(0,y,.467*s,1.142,.023,.024,LIME,RAIL,METAL)
            b.box(.57*s,y,0,.029,.022,.955,LIME,RAIL,METAL)
    for s in (-1,1):
        for j in range(7):
            b.box((j-3)*.186,.667,.47*s,.023,1.106,.025,LIME,RAIL,METAL)
        for j in range(5):
            b.box(.571*s,.667,(j-2)*.168,.024,1.106,.024,LIME,RAIL,METAL)
    b.box(-.201,.791,-.497,.421,.255,.013,LIME,WHITE)
    b.box(-.201,.876,-.505,.387,.034,.012,LIME,STEEL)
    b.rod((0,.256,-.436),(0,.256,-.583),.076,RUST,BLACK,9)
    b.box(0,.341,-.51,.18,.029,.037,LIME,RUSSET)


def cabinet(b):
    # Service plant, mounted on skids. The heat exchanger is set back behind
    # a punched-metal grille with a folded edge and a louvred return.
    for x in [-.678,.678]:
        b.box(x,.074,0,.157,.148,1.08,RUST,RAIL)
    b.box(0,.208,0,1.92,.178,1.037,RUST,OIL)
    b.box(0,.812,0,1.843,1.072,.94,LIME,(.51,.57,.49),METAL)
    b.box(0,1.391,0,1.974,.097,1.09,RUST,RAIL)
    b.box(-.362,.813,-.49,.913,.81,.069,LIME,BLACK)
    b.front(-.769,.475,.044,1.146,-.533,PANE,RAIL,(.762,.512,.992,.989))
    for n in range(9):
        b.box(-.362,.481+.082*n,-.544,.826,.031,.05,LIME,(.47,.5,.473),METAL)
    b.box(.489,.826,-.485,.688,.902,.049,RUST,RAIL)
    b.box(.489,.824,-.515,.641,.861,.036,LIME,(.55,.58,.497),METAL)
    b.box(.487,.963,-.543,.463,.254,.039,LIME,OIL)
    for i in (-.117,.117):
        b.rod((.489+i,.966,-.55),(.489+i,.966,-.579),.072,LIME,DUST,9)
    b.box(.73,.694,-.565,.038,.111,.053,RUST)
    b.box(.36,.55,-.538,.228,.109,.018,LIME,GOLD)
    with b.at(.925,0,0,pi*.5):
        b.front(-.362,.513,.362,1.19,0,PANE,RAIL,(.758,.51,.99,.985))
    b.rod((.694,1.425,.23),(.694,1.64,.23),.088,RUST,BLACK,8)
    b.rod((.694,1.618,.23),(.694,1.68,.23),.141,RUST,RAIL,9,end=.074)
    # Flexible conduit bows to an exterior junction at the brickwork.
    pts = [(-.901,.58,.24),(-1.053,.492,.24),(-1.117,.153,.286),(-1.21,.099,.441),(-1.225,.134,.579),(-1.225,.675,.58)]
    for p,q in zip(pts,pts[1:]):
        b.rod(p,q,.029,LIME,BLACK,6,caps=False)
    b.box(-1.225,.866,.586,.266,.395,.145,LIME,ZINC,METAL)
    b.box(-1.225,1.064,.547,.313,.054,.248,RUST)


def freight(b):
    for x in (-.62,0,.62):
        b.box(x,.069,0,.119,.14,1.017,OAK)
    for z in (-.443,-.224,0,.224,.443):
        b.box(0,.157,z,1.57,.052,.194,OAK,WHITE)
    for k in range(2):
        with b.at(.025*k,.168+.537*k,-.036*k,turn=.037*k):
            b.box(0,.258,0,1.32,.503,.86,OAK,WHITE)
            for x in [-.562,.562]:
                b.box(x,.26,0,.082,.53,.961,OAK,DUST)
                b.box(x*.576,.26,0,.039,.541,.893,RUST,RAIL)
            b.beam((-.536,.03,-.451),(.536,.493,-.451),.041,.066,OAK,ENAMEL)
            b.box(.12,.28,-.482,.244,.153,.011,LIME,DUST)
            for x in (-.562,.562):
                b.box(x,.26,-.489,.116,.061,.021,RUST,RAIL)


def reel(b):
    for x in (-.274,.274):
        b.rod((x-.037,.395,0),(x+.037,.395,0),.393,OAK,DUST,12)
    b.rod((-.289,.395,0),(.289,.395,0),.266,LIME,BLACK,12)
    for i in range(8):
        x = i*.063-.227
        b.rod((x-.014,.395,0),(x+.014,.395,0),.279,RUST,OIL,11,caps=False)
    b.rod((-.343,.395,0),(.343,.395,0),.084,RUST,BLACK,8)


def bicycle(b):
    # Thin steel rims, two crossed spoke sets and a pressed mudguard on the rear.
    for center in (-.526,.526):
        def ring(angle,rad):
            return center+rad*cos(angle),.337+rad*sin(angle),0
        for k in range(18):
            a,c = k*pi/9,(k+1)*pi/9
            b.rod(ring(a,.315),ring(c,.315),.027,LIME,BLACK,5,caps=False)
            b.rod(ring(a,.286),ring(c,.286),.011,LIME,ZINC,4,caps=False)
            b.rod((center,.337,.023*(-1)**k),ring(c,.285),.004,LIME,ZINC,3,caps=False)
            if center<0 and 0<k<10:
                b.rod(ring(a,.372),ring(c,.372),.026,RUST,RAIL,5,caps=False)
        b.rod((center,.337,-.087),(center,.337,.087),.052,RUST,RAIL,7)
    hub = (-.526,.337,0)
    pedal,head,seat = (-.065,.309,0),(.369,.824,0),(-.184,.825,0)
    for p,q in [(hub,pedal),(hub,seat),(seat,pedal),(seat,head),(head,pedal),
                ((.526,.337,0),(.341,.938,0)),(seat,(-.214,.945,0)),((.341,.935,0),(.413,1.032,0))]:
        b.rod(p,q,.023,LIME,STEEL,6)
    b.rod((.413,1.032,-.266),(.413,1.032,.266),.018,LIME,ZINC,7)
    for z in [-.252,.252]:
        b.rod((.413,1.031,z),(.259,1.05,z),.024,LIME,BLACK,6)
    b.box(-.186,.956,0,.235,.063,.139,LIME,BLACK)
    b.rod((-.065,.309,-.057),(-.065,.309,.051),.095,RUST,RAIL,9)
    b.rod((-.466,.358,.03),(-.389,.018,.152),.014,RUST,RAIL,5)
    b.box(-.548,.772,0,.48,.036,.178,RUST,OIL)


def rail(b,width):
    # Irregular sun-bleached timber, dark metal uprights and weather caps.
    n = max(2,round(width/1.7))
    for i in range(n+1):
        x = (i/n-.5)*width
        height = b.r.uniform(.973,1.053)
        b.box(x,height*.455,0,.113,height*1.09,.115,OAK,RAIL)
        b.box(x,height+.017,0,.145,.055,.142,RUST)
        if i:
            for y in [.359,.793]:
                b.beam((x-width/n+.011,y,-.056),(x-.012,y+b.r.uniform(-.029,.011),-.056),.052,.125,OAK,DUST)
            b.box(x,.814,-.094,.051,.054,.019,LIME,WHITE)


def fit(b):
    # Everything above walking height remains inside the parent Book footprint.
    hq = b.role==0
    front = -b.d*.5
    with b.at(0,0,front,stage=.927):
        garden.porch(b)
        b.box(0,-.306,-.871,b.w+.184,.705,1.709,STONE,(.82,.8,.758),FOOTING,bottom=False)
        for x in (-1.472,1.472):
            with b.at(x,.046,-1.534):
                post(b)
        # A narrow iron rain channel across the landing and grating bars.
        b.box(0,.053,-1.162,1.992,.031,.159,RUST,OIL)
        for k in range(-10,11):
            b.box(k*.092,.071,-1.162,.017,.014,.147,LIME,RAIL,METAL)
        if hq:
            with b.at(3.858,.047,-.691):
                cabinet(b)
            with b.at(5.708,.047,-.712,-.052):
                water(b)
            with b.at(-4.837,.047,-.687,.083):
                freight(b)
            with b.at(-3.318,.047,-1.048,-.66):
                reel(b)
        else:
            with b.at(2.991,.046,-.443,-.124):
                bicycle(b)
            with b.at(-3.168,.047,-.732,-.116):
                freight(b)
        for s in (-1,1):
            # Bracketed task lamps frame the porch instead of floating UI markers.
            x = s*(3.39 if hq else 4.69)
            b.box(x,2.789,-.053,.117,.232,.101,RUST)
            b.rod((x,2.86,-.033),(x,2.951,-.486),.032,LIME,OIL,6)
            b.rod((x,2.891,-.481),(x,2.96,-.481),.195,RUST,OIL,10,end=.083)
            b.rod((x,2.827,-.481),(x,2.894,-.481),.11,LIME,WHITE,10,end=.148,fx=BULB)
        # Runs are supported at the jambs, then loop into the service box.
        for s in (-1,1):
            x = s*(b.w*.5-.338)
            end = s*(2.26 if hq else 4.19)
            for k in (0,1):
                y = 2.992+k*.067
                riser = x-s*.057*k
                b.rod((riser,y,-.11),(end,y,-.11),.019,LIME,OIL,5)
                b.rod((riser,y,-.11),(riser,1.667,-.11),.019,LIME,OIL,5)
            for k in (0,.5,1):
                b.box(x*(1-k)+end*k,3.026,-.11,.04,.163,.049,RUST,RAIL)
            b.box(x,1.619,-.138,.171,.267,.17,RUST,RAIL)
        if hq:
            b.rod((4.921,2.994,-.099),(4.921,.683,-.099),.031,LIME,BLACK,5)
            b.box(4.921,1.719,-.133,.187,.196,.13,RUST)
    with b.at(0,0,b.d*.5,pi,stage=.953):
        b.box(0,-.332,-.863,b.w+.123,.724,1.704,STONE,DUST,FOOTING,bottom=False)
        width = b.w*.405
        for side in (-1,1):
            with b.at(side*(width*.5+1.14),.019,-1.526):
                rail(b,width)
        with b.at(-b.w*.295,.031,-.869,-.059):
            if hq:
                bicycle(b)
            else:
                water(b)
        # Beneath the back eaves: exposed supply trunking, inspection cards
        # and a covered service trolley, behind the main arrival elevation.
        b.box(0,2.806,-.057,b.w-.636,.084,.109,RUST,RAIL)
        b.rod((-b.w*.436,.157,-.09),(-b.w*.436,2.814,-.09),.043,LIME,RAIL,7)
        for i in range(5):
            b.box((i-2)*b.w*.214,2.809,-.109,.039,.176,.091,RUST)
        with b.at(b.w*.297,.039,-1.061,.045):
            b.box(0,.361,0,1.592,.562,.631,LIME,(.42,.495,.461))
            b.box(0,.678,0,1.681,.094,.681,RUST,RAIL)
            for x in (-.626,.626):
                b.rod((x,.115,-.35),(x,.115,.35),.121,LIME,BLACK,8)
                b.box(x,.444,-.337,.172,.097,.035,LIME,DUST)
        if hq:
            with b.at(-b.w*.411,.014,-.978):
                garden.boxwood(b,1.176,.253,.509)
        for s in (-1,1):
            with b.at(b.w*.5*s+.241*s,0,-.3,turn=s*pi*.5):
                rail(b,2.11)
    with b.at(b.w*.5,0.,-.061,pi*.5,stage=.931):
        # A wall-fixed access ladder and ventilator on the blank gable.
        x = -b.d*.337
        height = b.top+.16
        for s in (-1,1):
            b.rod((x+s*.28,.337,-.241),(x+s*.28,height,-.241),.032,LIME,RAIL,6)
            for i in range(1,int(height),2):
                b.box(x+s*.28,i,-.127,.055,.062,.246,RUST)
        for i in range(round((height-.583)/.318)):
            y = .457+i*.318
            b.rod((x-.278,y,-.241),(x+.278,y,-.241),.023,LIME,ZINC,5)
        b.box(0.,b.top+.442,-.088,.716,.277,.176,RUST,OIL)
        for i in range(4):
            b.box(0.,b.top+.362+.051*i,-.192,.623,.019,.061,LIME,RAIL)


def court():
    # An accessible footway between front porches and the yard, not a road.
    # Vertices are only a few centimetres over the level HQ terrain bench.
    b = Fabric(9237)
    def walk(length, width):
        n = max(1,round(length/1.76))
        run = length/n
        for i in range(n):
            y = b.r.uniform(.03,.041)
            x = (i+.5)*run
            b.box(x,y-.286,0,run-.009,.572,width,STONE,
                  dark((.818,.794,.758),b.r.uniform(.77,1.)),PAVING,bottom=False)
            for side in (-1,1):
                b.box(x,-.251,side*(width*.5+.077),run-.016,.603,.146,PAVER,WHITE,FOOTING,bottom=False)
    with b.at(-18.85,0,-8.98):
        walk(19.69,1.71)
    with b.at(0,0,-8.127,pi*.5):
        walk(1.985,1.64)
    with b.at(-8.16,0,-8.128,pi*.5):
        walk(14.26,1.226)
    with b.at(-7.526,0,5.508):
        walk(1.132,1.204)
    with b.at(-18.23,0,.85):
        walk(9.435,1.137)
    with b.at(-18.21,0,.187,pi*.5):
        walk(.196,1.17)
    # Flush service access covers with bolt rings along the outer path.
    for z in [-5.75,3.959]:
        b.rod((-8.16,.022,z),(-8.16,.057,z),.338,RUST,OIL,18)
        b.rod((-8.16,.056,z),(-8.16,.061,z),.283,SHUTTER,RAIL,18)
        for i in range(8):
            x = -8.16+.31*cos(i*pi/4)
            k = z+.31*sin(i*pi/4)
            b.rod((x,.057,k),(x,.063,k),.018,LIME,BLACK,5)
    # Water sheds to narrow brick drainage runs near the back doors.
    # These shallow broken aprons stay flush when the building is removed.
    for x,z,length in [(-7.258,-3.8,9.379),(-12.067,-7.912,7.835),(-18.23,.85,1.44)]:
        with b.at(x,0,z,turn=pi*.5):
            n = round(length/.72)
            for i in range(n):
                u = (i+.5)*length/n
                b.box(u,-.232,0,length/n-.019,.521,.343,PAVER,dark(WHITE,b.r.uniform(.59,.809)),PAVING,bottom=False)
                if i%4==0:
                    b.box(u,.031,0,.434,.023,.216,SHUTTER,OIL)
    return b


def supply():
    # Runs behind both roofs. The middle support turns the corner, keeping the
    # sagging copper clear of the ridge and well behind the deployment camera.
    b = Fabric(453)
    supports = [(6.978,5.998),(-6.896,5.995),(-23.432,.187)]
    for index,(x,z) in enumerate(supports):
        b.rod((x,-.31,z),(x,8.086,z),.139,OAK,WHITE,9,end=.093)
        b.rod((x,-.14,z),(x,.61,z),.176,STONE,DUST,9,end=.158)
        b.box(x,7.727,z,.16,.143,1.621,OAK,RAIL)
        for side in (-1,1):
            k = z+.675*side
            b.beam((x,7.302,z),(x,7.711,k),.064,.058,RUST)
            b.rod((x,7.773,k),(x,8.106,k),.066,LIME,WHITE,7)
            b.rod((x,7.873,k),(x,7.959,k),.101,LIME,RAIL,8)
        b.box(x,2.117,z-.122,.209,.339,.162,RUST,WHITE)
        b.box(x,2.185,z-.214,.127,.069,.018,LIME,GOLD)
        if index==0:
            b.rod((x,5.725,z-.441),(x,6.859,z-.441),.306,LIME,RAIL,12)
            for y in (5.74,6.479,6.89):
                b.rod((x,y,z-.441),(x,y+.059,z-.441),.343,RUST,WHITE,12)
            for y in (5.878,6.636):
                b.box(x,y,z-.17,.737,.071,.11,RUST)
        # The visible corner hanger carries a lower black service loop.
        b.box(x,6.67,z-.103,.327,.183,.218,LIME,OIL)
        for j in range(11):
            def ring(i):
                return (x+.232*cos(i*2*pi/11),6.414+.234*sin(i*2*pi/11),z-.227)
            b.rod(ring(j),ring(j+1),.023,LIME,BLACK,4,caps=False)
    for i in (1,2):
        x,z = supports[i-1]
        u,v = supports[i]
        for side in (-1,0,1):
            k = .675*side if side else -.195
            height = 8.012 if side else 6.71
            start = (x,height,z+k)
            for j in range(1,15):
                t = j/14
                end = (x+(u-x)*t,height-(2.51+i*.395+.427*side)*t*(1.-t),z+k+(v-z)*t)
                b.rod(start,end,.019 if side else .034,LIME,BLACK,5,caps=False)
                start = end
    return b
