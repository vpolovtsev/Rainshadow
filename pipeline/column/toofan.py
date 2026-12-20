"""[FICTIONAL] An original exterior study based on the Tehran and parade
photographs. Surface construction only. The door, window and wheel markers
are poses on a game mesh. See reference/patrol/SOURCES.txt.
"""
import numpy as np
from coach import (Patrol, plate, border, gasket, pin_line, catch, stalk, service, underfloor)
from foundry import spin, rgb, PRISM, RUBBER, COAT, FIXED, DULL, PIN, DARK, BOOT, RED, AMBER
from motor import PEAT, PITCH, IVORY, aperture, stud
from steelparts import cable, grab
from forward import outline
from roadstudies import blades
from drape import satchel, roll, KHAKI, MOSS, WEB


def hull(m):
    a,c=m.base,m.c
    underfloor(m,.687,1.352)
    # Open wheel wells, two sloping lower cheeks and a raised threshold.
    a.shell([(.601,outline(.584,-1.462,1.366)),
             (.774,outline(.851,-1.339,1.273)),
             (1.298,outline(1.096,-1.278,1.245))],c*.714)
    # Hollow footwell. The front row, rear seats, driver and glove
    # motion remain inside the skin even from the passenger viewpoint.
    a.box((0,1.163,.578),(2.193,.146,4.409),c*.855,.032)
    for s in [-1.,1.]:
        a.box((s*1.051,1.338,.381),(.108,.476,4.817),c*.943,.024)
    a.box((0,1.413,-1.871),(2.098,.373,.298),c*.857,.031)
    a.box((0,1.605,2.657),(2.193,.434,.384),c*.967,.05)
    a.box((0,1.053,2.688),(1.921,.657,.358),c*.683,.063)
    a.box((0,.783,2.428),(1.293,.136,.687),PEAT,.037)
    # Upper room. The skin narrows above the belt line. Leave open
    # windows so skylight and the actual occupants remain visible.
    for s in [-1.,1.]:
        a.box((s*1.049,1.712,.466),(.123,.363,4.487),c,.031)
    a.box((0,2.142,2.684),(1.974,.59,.115),c*.832,.032)
    a.shell([(2.382,outline(.937,-1.378,2.753)),
             (2.491,outline(.868,-1.295,2.673)),
             (2.534,outline(.823,-1.269,2.587))],c*1.035)
    a.box((0,2.378,.699),(1.671,.026,3.82),PEAT,.012)
    for s in [-1,1]:
        a.box((s*1.083,.972,-.012),(.074,.594,2.565),c*.924,.024)
        a.box((s*1.109,1.254,.0),(.102,.075,2.652),c,.019)
        a.box((s*1.11,.758,-.013),(.084,.093,2.532),c*.79,.014)
        for z in [-.72,.569]:
            a.box((s*1.126,.966,z),(.039,.287,1.101),c*.704,.011)
            a.box((s*1.144,1.052,z),(.038,.118,1.089),c*1.01,.017)
        for z in [-.168,.0]:
            a.box((s*1.141,1.118,z),(.038,.247,.054),c,.009)
            stud(a,(s*1.149,1.037,z),(s*.026,.0,.0),.02)
        for y in [.823,1.212]:
            pin_line(a,(s*1.112,y,-1.191),(s*1.112,y,1.061),11,(s*.022,.0,.0),.011,c*.65)
        plate(a,[(s*1.168,1.31,-1.309),(s*1.168,1.31,1.306),
                 (s*1.168,1.389,1.31),(s*1.168,1.389,-1.39)],[-.186*s,.0,.0],c,edge=.01)
        grab(a,(s*1.026,.699,-.617),(.0,.0,.426),(.057*s,-.259,.0),PEAT,.022)
        for z in [-.819,-.411]:
            a.pin((s*1.029,.713,z),(s*1.077,.451,z),.027,BOOT,8)
        a.box((s*1.088,.448,-.616),(.123,.042,.399),DULL)
        for j in range(9):
            a.box((s*1.088,.471,-.791+.044*j),(.108,.013,.021),PEAT,.001)
        for y in [1.463,1.855]:
            a.box((s*1.112,y,1.185),(.064,.041,2.803),c*.819,.007)
        for z in [-.141,2.661]:
            a.box((s*1.012,2.117,z),(.104,.674,.201),c,.038,spin('z',.293*s))
        for z in [.501,1.091,1.681,2.271]:
            # Deep reveals, fasteners in the top and bottom rails, four
            # separate reflections down each side of the rear compartment.
            def side(u,v):
                return (s*(1.162-.145*v),1.952+.344*v,z+u*.216)
            pane=np.array([side(u,v) for u,v in [(-1,0),(1,0),(1,1),(-1,1)]])
            outer=np.array([side(u,v) for u,v in [(-1.384,-.284),(1.384,-.284),
                                                    (1.384,1.316),(-1.384,1.316)]])
            d=np.array([s*.13,.032,.0])
            border(a,outer,pane,c,-d)
            gasket(m,pane,(s,.39,0.))
            for u in [-1.18,1.18]:
                for v in [-.16,1.18]:
                    stud(a,side(u,v),(s*.014,.006,.0),.012,c*.676)
        for y,x in [(1.868,1.166),(2.451,.963)]:
            a.box((s*x,y,1.389),(.107,.071,2.617),c,.022)
        a.box((s*1.082,2.141,.125),(.194,.589,.194),c,.028,spin('z',s*.342))
        a.box((s*1.024,2.137,2.621),(.168,.607,.187),c,.03,spin('z',s*.338))
        # Slanted crew door. A solid door extends to the lower light,
        # with a raised overlapping edge and three unequal hinge leaves.
        rim=[(s*1.124,h,z) for z,h in [(-1.334,1.447),(-.435,1.447),(-.249,1.591),
              (-.179,1.98),(-1.412,1.98),(-1.465,1.818)]]
        plate(a,rim,[-s*.071,.0,.0],c*.75,edge=.011)
        plate(a,np.array(rim)+[s*.026,.0,.0],[-s*.021,.0,.0],c,edge=.019)
        def edge(z,h):
            return (s*(1.141-.349*(h-1.91)),h,z)
        outer=[edge(z,h) for z,h in [(-1.577,1.92),(-.167,1.92),(-.23,2.444),(-1.173,2.444)]]
        pane=[edge(z,h) for z,h in [(-1.321,2.009),(-.432,2.009),(-.443,2.334),(-1.114,2.334)]]
        border(a,outer,pane,c*.936,(-s*.105,-.041,.0))
        gasket(m,pane,(s,.349,0.))
        pin_line(a,edge(-1.275,1.969),edge(-.451,1.969),6,(.017*s,.003,.0),.011,c*.529)
        catch(a,s,1.16,1.804,-.497,c)
        for y in [1.547,1.75,1.878]:
            service(a,s,1.166,y,-1.311,c)
        for z in [-.264,-.046]:
            a.pin(edge(z,1.941),edge(z,2.455),.023,c,8)
        grab(a,(s*1.132,1.705,-.031),(0,.388,.0),(.05*s,.0,.0),c,.017)
        stalk(m.bolted,s,1.379,2.063,-1.123,np.array([1.163*s,1.807,-1.323]),.201,.398)
        grab(a,(s*1.136,1.512,-.831),(.0,.0,.552),(.081*s,.0,-.013),c,.023)


def screen(m):
    a,c=m.base,m.c
    def q(x,v):
        return (x*(.858-.047*v),1.948+.408*v,-1.908+.366*v)
    pane=[q(1.,0.),q(-1.,0.),q(-1.,1.),q(1.,1.)]
    outer=[q(1.117,-.221),q(-1.117,-.221),q(-1.117,1.291),q(1.117,1.291)]
    d=np.array([.0,-.071,.071])
    border(a,outer,pane,c,d)
    gasket(m,pane,(0,.668,-.744),True,.023,.052)
    blades(m.trim,1.948,-1.908,.897,.858,.0,.6)
    plate(a,[q(1.061,1.25),q(-1.061,1.25),q(-1.,1.39),q(1.,1.39)],d,c*.915,edge=.012)
    for y in [-.119,1.176]:
        pin_line(a,q(-.951,y),q(.951,y),14,(0,.01,-.014),.012,c*.82)
    for s in [-1,1]:
        plate(a,[q(s*1.07,-.221),q(s*1.081,1.291),
                 (s*.952,2.479,-1.134),(s*1.116,1.914,-1.525)],
              [-s*.086,.0,.048],c,edge=.013)
        a.pin(q(s*1.106,-.12),q(s*1.113,1.287),.058,c,8,COAT)
        a.box((s*.434,2.485,-1.337),(.798,.072,.258),c,.014,spin('x',-.133))
        for j in range(18):
            a.box((s*(.074+j*.043),2.526,-1.342),(.024,.014,.182),DULL,.001,spin('x',-.133))
    a.box((0,1.872,-1.873),(1.833,.143,.182),c,.028)
    for s in [-1,1]:
        grab(a,(s*.154,1.915,-1.915),(.242,.0,.0),(.0,.057,-.088),PEAT,.016)
        a.pin((s*.812,1.713,-1.961),(s*.812,1.945,-1.961),.044,DULL,8)
        aperture(a,(s*.812,1.979,-1.911),.082,
                 [(.0,.75,PEAT),(.069,1.,BOOT),(.113,1.,BOOT),(.114,.851,PIN),
                  (.112,.742,DARK)],(.0,.0,-1.),20)
        a.pin((s*.812,1.979,-2.017),(s*.812,1.979,-2.021),.065,IVORY*.521,20,PRISM)
        for j in range(-2,3):
            for t in range(-2,3):
                if j*j+t*t<6:
                    stud(a,(s*.812+j*.024,1.979+t*.024,-2.022),(0,0,-.005),.009,IVORY*1.169)


def nose(m):
    a,c=m.base,m.c
    # The sloping engine cover is broken up by pressed ribs. Terminate
    # the two outer folds above the headlamp shoulders.
    a.shell([(.746,outline(.584,-2.719,-1.337)),(1.168,outline(.694,-2.988,-1.524)),
             (1.561,outline(.677,-2.963,-1.803)),(1.724,outline(.592,-2.931,-1.819))],c*.741)
    a.box((0,1.787,-2.384),(1.198,.131,1.126),c,.055,spin('x',-.173))
    a.box((0,1.858,-2.429),(.898,.031,.669),c*.84,.012,spin('x',-.173))
    for j in range(8):
        a.box((0,1.935-.0136*j,-2.171-.077*j),(.846,.044,.058),c,.007,spin('x',-.368))
    for s in [-1,1]:
        a.box((s*.563,1.839,-2.41),(.075,.069,1.127),c*1.064,.014,spin('x',-.171))
        grab(a,(s*.449,1.747,-2.827),(.163,.0,.0),(.0,.065,-.039),c,.017)
        a.pin((s*.618,1.611,-2.663),(s*.653,1.722,-2.751),.043,PIN,11)
        # Bevelled opening in the prow and an inset smoked lens. Each
        # horizontal strip bends up over the lamp at the outer end.
        a.box((s*.901,1.492,-2.781),(.689,.336,.354),c*.882,.034)
        def led(x,y,z=-2.987):
            return (s*x,y,z+.183*(x-.601))
        border_pts=[led(x,y) for x,y in [(.621,1.309),(.827,1.292),(1.264,1.471),
                         (1.194,1.663),(.813,1.59),(.687,1.57)]]
        plate(a,border_pts,[.0,-.012,.136],DULL,edge=.013)
        inner=np.array(border_pts)*[.947,.881,1.]+[.047*s,.171,-.021]
        plate(a,inner,(.0,.0,.029),PITCH*.472,FIXED,edge=.006)
        border(a,border_pts,inner,c,(.0,.0,.032))
        for j,x in enumerate([.769,1.024]):
            y=1.451+.047*j
            p=np.array(led(x,y,-3.022))
            a.pin(p,p+[0,0,-.019],.084,DARK,16)
            a.pin(p+[0,0,-.016],p+[0,0,-.025],.076,PIN if j else IVORY*.51,16,PRISM)
            a.pin(p+[0,0,-.022],p+[0,0,-.032],.055,LENS_LIGHT,16,PRISM)
        for j in range(5):
            h=1.338+j*.049
            cable(a,[led(.637,h,-3.069),led(.866,h,-3.069),led(1.228,h+.109,-3.063)],.012,c*.641,6)
        a.pin(led(.923,1.372,-3.063),led(.934,1.579,-3.063),.013,PEAT,7)
    # Stepped grille, cast corners, tow recesses and a guarded winch.
    a.box((0,1.416,-3.007),(1.263,.524,.099),PITCH*.663,.013,style=FIXED)
    for i in range(11):
        a.box((0,1.197+.042*i,-3.064),(1.171,.019,.039),DULL*.786,.002,spin('x',.18),FIXED)
    for s in [-1,1]:
        plate(a,[(s*.517,1.696,-3.124),(s*.643,1.711,-3.124),(s*.811,1.246,-3.124),
                 (s*.69,1.173,-3.124)],[.0,.0,.086],c,edge=.011)
        plate(a,[(s*.674,1.254,-3.191),(s*1.243,1.254,-3.009),(s*1.172,1.043,-3.043),
                 (s*.863,.938,-3.201),(s*.585,.996,-3.219)],[.0,.0,.348],c,edge=.025)
        for j in range(3):
            a.box((s*(.958+j*.092),1.211,-3.128+j*.032),(.059,.033,.028),PEAT,.003,spin('y',-.346*s))
        a.box((s*.634,1.11,-3.237),(.163,.272,.131),c,.018)
        a.box((s*.634,1.11,-3.305),(.071,.132,.017),PITCH,.006,style=FIXED)
        cable(a,[(.477*s,.999,-3.135),(.472*s,.843,-3.267),(.424*s,.809,-3.27),
                 (.376*s,.827,-3.269),(.371*s,.997,-3.16)],.023,PIN,8)
        stud(a,(s*.354,.893,-3.197),(.143*s,0.,.0),.026,DULL)
        aperture(a,(s*.436,1.389,-3.066),.083,[(0.,.9,PEAT),(.053,1.,BOOT),
                  (.132,1.,DARK),(.135,.81,PIN)],(0,0,-1),20)
        a.pin((s*.436,1.389,-3.187),(s*.436,1.389,-3.203),.067,LENS_LIGHT,20,PRISM)
        for i in range(7):
            t=np.pi*i/3.
            p=[s*.436+.045*np.cos(t),1.389+.045*np.sin(t),-3.203]
            stud(a,p,(0,0,-.006),.012,IVORY*1.19)
    a.box((0,1.675,-3.079),(1.202,.106,.113),c,.014)
    a.box((0,1.136,-3.161),(1.226,.32,.231),c,.019)
    a.box((0,1.069,-3.27),(.538,.197,.112),c*.825,.026)
    a.box((0,1.08,-3.327),(.34,.126,.044),PITCH,.009)
    for y in [1.13,1.025]:
        a.pin((-.17,y,-3.353),(.17,y,-3.353),.023,PIN,11)
    cable(a,[(-.036,1.084,-3.341),(-.052,1.077,-3.417),(-.049,.963,-3.46),
             (.012,.941,-3.467),(.033,1.024,-3.424)],.018,RED*1.368,10)
    cable(a,[(-.302,1.082,-3.308),(-.302,1.181,-3.377),(-.302,1.337,-3.37),
             (-.286,1.401,-3.309),(-.234,1.417,-3.291),(.231,1.417,-3.291),
             (.286,1.401,-3.309),(.302,1.337,-3.37),(.302,1.181,-3.377),
             (.302,1.082,-3.308)],.035,c*.746,10)
    a.box((0,.854,-2.991),(1.207,.357,.132),c*.897,.016,spin('x',-.722))
    for y in range(4):
        for i in [-1,0,1]:
            a.box((.326*i,.741+.05*y,-2.974-.044*y),(.281,.021,.033),PEAT,.003,spin('x',-.72))
    pin_line(a,(-.534,1.685,-3.135),(.534,1.685,-3.135),13,(.0,.0,-.009),.01)

LENS_LIGHT=rgb('a8ada9')


def fenders(m):
    a,c=m.base,m.c
    for s in [-1,1]:
        # Faceted crowns have a stepped rim following the individual
        # segments. Keep space at the front when the wheel turns.
        for i,path in enumerate([[( -2.913,1.514),(-1.692,1.728),(-1.283,1.346),(-1.264,1.184)],
                                 [(1.253,1.158),(1.344,1.401),(2.204,1.497),(2.587,1.072)]]):
            path=np.array(path)
            p=path[:-1]
            q=path[1:]
            corner=1.311 if i==0 else 1.298
            lower=.249 if i==0 else .112
            for (z,y),(z1,y1) in zip(p,q):
                first=np.array([(s*x,h,t) for x,t,h in [(.719,z,y),(corner,z,y),
                                    (corner,z1,y1),(.719,z1,y1)]])
                plate(a,first,(.0,-.082,.0),c,edge=.012)
                length=np.hypot(z-z1,y-y1)
                w0,w1=lower,lower
                if z>-.9 or z1>-1.4:
                    w0,w1=.094,.088
                outer=[(s*corner,y,z),(s*corner,y-w0,z),(s*corner,y1-w1,z1),(s*corner,y1,z1)]
                plate(a,outer,(-s*.128,.0,.0),c*.947,edge=.012)
                local=np.array([.0,-(z1-z),y1-y])/length
                pa=np.array([1.322*s,y,z])
                pb=np.array([1.322*s,y1,z1])
                # Rolled lip and dark return into the wheel housing.
                a.pin(pa+local*.061,pb+local*.061,.022,c*1.163,8,COAT)
                a.pin(pa+local*.074,pb+local*.074,.013,c*.552,6)
                plate(a,first+[0,-.082,.0],[.0,-.021,.0],PEAT,FIXED)
            # Thin rubber flap below the rear lip.
            z=path[-1][0]+.011
            h=path[-1][1]-.023
            plate(a,[(s*x,y,z+drift) for x,y,drift in [(.841,h,0),(1.259,h,.0),
                   (1.278,h-.533,.091),(.853,h-.507,.074)]],[.0,.0,-.016],BOOT,RUBBER)
            a.box((1.051*s,h-.096,z+.015),(.417,.049,.035),DULL)
        for j in range(4):
            for k in range(5):
                z=-2.834+k*.077
                a.box((s*1.311,1.405+j*.027+k*.014,z),(.016,.012,.054),PEAT,.002,spin('x',-.169),FIXED)
        p=np.array([1.304*s,1.651,-1.807])
        a.pin(p,p+[s*.036,.0,.0],.048,DULL,14)
        a.pin(p+[s*.035,.0,.0],p+[s*.067,.0,.0],.035,AMBER*1.39,14,PRISM)
        for t in [-1.,1.]:
            x=s*(.944+.157*t)
            a.pin((x,1.53,-2.79),(x,1.692,-1.874),.012,c*.832,7)
        pin_line(a,(1.311*s,1.403,1.395),(1.311*s,1.484,2.182),7,(s*.019,.0,.0),.013)
        a.box((s*1.109,1.111,2.741),(.289,.577,.256),c*.82,.035)
        a.box((s*1.111,1.381,2.683),(.276,.079,.48),c*.94)


def rear(m):
    # Recessed rear aperture, two ladder steps and chamfered light pods.
    a,c=m.base,m.c
    a.box((.0,1.646,2.777),(1.772,1.486,.177),c*.875,.058)
    a.box((.0,1.642,2.869),(1.052,1.497,.102),PEAT,.039)
    a.box((.0,1.648,2.902),(1.014,1.461,.108),c,.053)
    a.box((.0,2.098,2.978),(.49,.318,.082),c*.673,.016)
    a.box((.0,2.098,3.011),(.424,.253,.023),BOOT,.009,style=RUBBER)
    a.box((.0,2.099,3.023),(.389,.226,.011),rgb('3b4747'),.006,style=PRISM)
    a.box((.0,1.021,2.981),(.916,.151,.052),c*.794)
    for s in [-1,1]:
        grab(a,(s*.604,1.684,2.863),(.0,.547,.0),(.0,.0,.096),c,.021)
        for y in [1.114,1.904,2.258]:
            a.box((s*.473,y,2.958),(.213,.099,.049),c*.831,.013)
            a.pin((s*.537,y-.077,2.992),(s*.537,y+.077,2.992),.034,DULL,10)
        a.box((s*.933,1.847,2.817),(.288,.559,.091),c,.017)
        for i,dye in enumerate([RED,RED,AMBER]):
            y=1.688+i*.143
            p=np.array([.918*s,y,2.858])
            a.pin(p,p+[0,0,.047],.067,BOOT,16)
            a.pin(p+[0,0,.041],p+[0,0,.069],.054,dye*1.866,16,PRISM)
        for x in [.83,1.009]:
            grab(a,(s*x,1.838,2.856),(.0,.493,.0),(.0,.0,.091),DULL,.014)
        a.box((s*.703,1.059,2.906),(.283,.161,.149),c,.021)
        pin_line(a,(s*.601,1.054,2.982),(s*.808,1.054,2.982),4,(0,0,.017))
        a.box((s*.379,.783,2.979),(.073,.264,.329),c*.772,.013)
    for i in range(2):
        a.box((.0,.836-.233*i,3.021+i*.108),(.801,.062,.196),c*.733,.011)
        for j in range(18):
            a.box(((j-8.5)*.042,.871-.233*i,3.021+i*.108),(.021,.01,.163),DULL,.001)
    grab(a,(-.262,1.728,2.956),(.217,.0,.0),(.0,.0,.068),DULL,.023)


def stowage(m):
    a,c=m.base,m.c
    # One side has a shallow tool rack. Two cans sit aft on both flanks.
    for s in [-1,1]:
        for z in [2.155,2.458]:
            can=rgb('86703a')*(.947+.048*s)
            m.bolted.box((s*1.246,1.665,z),(.203,.281,.292),can*.813,.019)
            m.bolted.box((s*1.246,1.843,z),(.196,.193,.278),can,.028)
            m.bolted.box((s*1.279,1.933,z-.079),(.136,.047,.087),PEAT,.019)
            grab(m.bolted,(s*1.235,1.909,z+.029),(.0,.0,.158),(.0,.081,.0),can*.94,.019)
            for d in [-1,1]:
                m.bolted.box((s*1.352,1.715,z),(.016,.277,.023),can*.794,.004,spin('x',d*.61))
            m.bolted.box((s*1.359,1.712,z),(.024,.447,.047),DULL,.004)
        for y in [1.53,1.743]:
            m.bolted.box((s*1.363,y,2.293),(.032,.042,.751),c*.72)
        m.bolted.box((1.222*s,1.497,2.297),(.305,.047,.737),c)
        grab(a,(1.014*s,2.407,.176),(.0,.0,.153),(.057*s,.114,.0),c,.022)
        for z in [.264,1.876]:
            grab(a,(.756*s,2.517,z),(.0,.0,.211),(.0,.066,.0),c,.022)
        for x in [.574,.752]:
            a.pin((s*x,2.518,1.239),(s*x,2.518,2.596),.026,c,9)
        for j in range(2):
            x=s*1.201
            y=1.595+.127*j
            m.bolted.pin((x,y,.352),(x,y,1.586),.027,rgb('755534'),9)
            m.bolted.pin((x,y,.297),(x,y,.61),.043,c*.871,9,COAT)
            if j==0:
                m.bolted.box((x,y,1.545),(.092,.103,.199),DULL,.023)
            else:
                m.bolted.pin((x,1.62,1.505),(x,1.824,1.505),.069,PIN*.7,9)
        for z in [.73,1.313]:
            grab(m.bolted,(1.119*s,1.677,z),(.0,.358,.0),(.132*s,.0,.0),c,.025)
    a.box((0.,2.516,1.833),(1.073,.064,1.104),c*.812,.03)
    for z in [1.634,2.092]:
        a.box((0.,2.564,z),(.919,.064,.417),c,.025)
        for x in [-.367,.367]:
            a.box((x,2.597,z),(.047,.032,.327),c*.84)
        grab(a,(.0,2.584,z),(.183,.0,.0),(.0,.057,.0),PEAT,.012)
    # A pair of lashed kit bags and a long rolled shelter. Leave both
    # hatch leaves clear. The straps and cloth tear off independently.
    satchel(m.trim,m.cloth,(-.681,2.663,1.391),(.383,.237,.402),KHAKI,.041)
    satchel(m.trim,m.cloth,(-.677,2.689,1.917),(.386,.298,.509),WEB,-.019)
    roll(m.trim,m.cloth,(.668,2.695,1.803),1.172,.149,MOSS,np.pi*.5)
    for z in [1.36,2.204]:
        a.box((.669,2.552,z),(.301,.073,.064),c*.764,.011)


def toofan():
    m=Patrol(133)
    for part in (hull,screen,nose,fenders,rear,stowage):
        part(m)
    return m
