"""[FICTIONAL] Moving materials and the extra bay on three work sites.

The origin is on the ground below the front cradle. A positive local Z
points toward the wall. The separate meshes use the same surface library,
irradiance bake, timeline tags and local metres as fieldwork.py.
"""
from math import pi, sin, cos

from fieldwork import (Batch, BLACK, CANVAS, CREAM, GOLD, METAL, OAK, ORANGE,
                       PAINT, RED, ROPE, SHALE, STEEL, WOOD, ZINC, rgb)


OIL=rgb('383936')
RUST=rgb('874733')
YELLOW=rgb('c99736')
GREEN=rgb('546c69')


def stud(a,x,y,z,d=.015,shade=STEEL):
    a.rod((x,y,z+.001),(x,y,z-.013),d,shade,6)


def striped(a,x,y,z,w,h,r=0.):
    # Diagonal paint on the visible side of the steel, with an even
    # margin of the base colour at both ends.
    n=round(w/h*.84)
    for j in range(n):
        left=x-w*.5+w*(j+.11)/n
        right=left+.39*w/n
        y0,y1=y-h*.5,y+h*.5
        s=.39*w/n
        u=r*(j/n-.5)
        a.face([(left,y0,z),(left+s,y1,z+u),(right+s,y1,z+u),(right,y0,z)],BLACK*.73)


def tower():
    a=Batch()
    # [FICTIONAL] The removable bay reaches the existing deck at 1.853.
    # Timber pads show under the feet. Keep their contact surfaces at zero.
    for sx in (-1,1):
        x=sx*1.143
        for z in (.189,1.421):
            a.case((x,.046,z),(.309,.092,.327),WOOD*.807,.012)
            a.mark(OAK,.061,.934)
            a.case((x,.096,z),(.196,.02,.199),ZINC,.006)
            a.rod((x,.104,z),(x,.446,z),.044,STEEL,10)
            for i in range(6):
                y=.112+.022*i
                a.rod((x,y,z),(x,y+.01,z),.048,ZINC,10)
            a.rod((x,.289,z),(x,4.19,z),.036,ZINC,12)
            for h in (.276,1.755,2.368,3.022,3.851,4.143):
                a.rod((x,h-.045,z),(x,h+.045,z),.055,OIL)
                a.rod((x-.056,h,z),(x+.069,h,z),.015,GOLD,6)
            a.mark(METAL,.094,.912)
        for h in ((.24,1.731,2.403,3.012,4.122) if sx==1 else (.24,1.731,4.122)):
            a.rod((x,h,.076),(x,h,1.517),.029,ZINC,10)
        a.rod((x,.244,.187),(x,1.759,1.415),.025,STEEL)
        a.rod((x+sx*.052,.253,1.41),(x+sx*.052,1.776,.19),.023,ZINC)
        a.rod((x,3.381,.194),(x,4.143,1.416),.023,STEEL)
        a.mark(METAL,.116,.896)
        if sx==1:
            a.case((x,1.944,.846),(.043,.172,1.38),ORANGE*.773,.006)
            a.mark(PAINT,.153,.865)
    # Hinge ears stand clear of the vertical ladder posts. The open leaf
    # stays ahead of the original scaffold's fabric and horizontal rails.
    for h in (2.401,3.009):
        a.rod((-1.323,h,1.421),(-1.143,h,1.421),.019,STEEL)
        a.rod((-1.311,h,.179),(-1.311,h,.285),.014,ZINC)
        a.rod((-1.311,h,.183),(-1.143,h,.183),.019,STEEL)
        a.rod((-1.311,h-.043,.276),(-1.311,h+.043,.276),.02,OIL)
    a.mark(METAL,.159,.864)
    # The left opening has its own hinged gate. The top of each rung
    # agrees with the climbing pose in code/hamlet/deck_hand.gd.
    for z in (.559,1.143):
        a.rod((-1.428,.0,z),(-1.225,1.853,z),.026,STEEL,12)
        a.rod((-1.225,1.853,z),(-1.225,2.72,z),.026,ZINC,12)
        a.case((-1.428,.021,z),(.114,.042,.104),OIL,.005)
        for i in (0,1,2):
            y=.249+i*.786
            a.rod((-1.428+y*.203/1.853,y,z),(-1.126,y,z),.021,STEEL)
        a.rod((-1.225,2.684,z),(-1.225,2.725,z),.029,ORANGE)
    for i in range(1,8):
        x=-1.428+.203*i/7.
        y=1.853*i/7.-.018
        a.rod((x,y,.554),(x,y,1.149),.018,ZINC,10)
        for z in (.56,1.143):
            a.rod((x,y,z-.021),(x,y,z+.021),.034,STEEL)
    a.mark(METAL,.064,.951)
    for z in (.217,1.398):
        for h in (.233,1.743):
            a.rod((-1.217,h,z),(1.217,h,z),.038,ZINC,10)
        a.rod((-1.145,.257,z), (1.145,1.784,z),.024,STEEL)
        a.rod((1.145,.257,z+.051),(-1.145,1.784,z+.051),.024,ZINC)
        a.mark(METAL,.107,.901)
    # Underside bearers, uneven board ends and a visible row of nails.
    for x in (-.81,.0,.81):
        a.case((x,1.742,.829),(.071,.119,1.521),RUST,.006)
    a.mark(METAL,.133,.878)
    for i in range(8):
        z=.215+i*.18
        a.case((.018*sin(i*1.74),1.826,z),(2.237,.054,.171),WOOD*(.72+.19*sin(1.46*i)),.005)
        a.mark(OAK,.132+i*.007,.874-i*.005)
        for x in (-.794,.824):
            a.rod((x,1.852,z),(x,1.856,z),.01,STEEL,6)
        a.mark(METAL,.132+i*.007,.874-i*.005)
    for h in (2.421,2.723):
        a.rod((-1.178,h,.236),(1.178,h,.236),.025,ZINC,10)
    a.case((0.,1.948,.138),(2.271,.187,.038),ORANGE*.707,.004)
    a.mark(PAINT,.172,.841)
    for s in (-1,1):
        x=s*.827
        a.beam((x,2.352,.191),(x,2.719,-.169),.043,.052,STEEL)
        a.case((x,2.747,.026),(.11,.054,.558),ZINC,.006)
        a.case((x,2.779,.014),(.114,.01,.406),OIL,.001)
        a.case((x,2.721,.28),(.126,.218,.021),RUST,.005)
        stud(a,x,2.77,-.25,.008)
        a.mark(METAL,.183,.833)
    # Rolled upper return, truss, stops, weather marks and a faded stripe.
    for z in (.17,1.427):
        a.case((0.,4.167,z),(2.424,.114,.101),STEEL,.007)
        for x in (-1.142,1.142):
            a.beam((x,3.63,z),(x*.55,4.136,z),.05,.05,ZINC)
            a.case((x,4.141,z-.052),(.123,.192,.021),OIL,.005)
            for y in (4.082,4.172):
                stud(a,x,y,z-.061,.016,ZINC)
    a.mark(METAL,.141,.891)
    for y in (4.266,4.462):
        a.case((0.,y,-.022),(.179,.021,3.101),YELLOW*.884,.004)
    a.case((0.,4.365,-.022),(.049,.177,3.089),YELLOW,.005)
    a.case((0.,4.307,-1.547),(.237,.305,.053),YELLOW,.006)
    striped(a,0.,4.316,-1.575,.23,.076)
    for s in (-1,1):
        for h in (4.214,4.393):
            stud(a,s*.061,h,-1.574,.014)
        a.beam((s*1.091,3.738,.168),(s*.296,4.479,-1.228),.053,.056,STEEL)
    a.case((.0,4.491,-1.228),(.673,.045,.064),STEEL,.005)
    a.mark(PAINT,.16,.859)
    # Cradle on the ground under the outward end of the rail.
    for x in (-.82,.0,.82):
        a.case((x,.072,-1.061),(.126,.144,.619),WOOD*.75,.01)
        a.case((x,.226,-1.061),(.117,.07,.431),WOOD,.008)
    for z in (-1.274,-1.061,-.848):
        a.case((.0,.168,z),(1.879,.048,.201),WOOD*(1.+.18*z),.003)
    a.mark(OAK,.061,.859)
    a.save('loading_bay')
    a=Batch()
    for y in (2.401,3.009):
        a.rod((0.,y,-1.099),(.0,y,.032),.022,YELLOW)
        a.rod((0.,y-.071,.0),(.0,y+.076,.0),.048,OIL)
        a.rod((0.,y-.023,-1.113),(.0,y+.021,-1.113),.036,ORANGE)
    a.rod((.0,2.397,-1.081),(.0,3.012,-1.081),.023,YELLOW)
    a.rod((.0,2.397,-1.039),(.0,3.012,-.061),.018,STEEL)
    a.mark(METAL,.179,.841)
    a.save('swing_gate')


def runner():
    # [FICTIONAL] The wheel carriage and the upper ends of the two moving lines.
    a=Batch()
    for s in (-1,1):
        x=s*.112
        a.case((x,-.036,.0),(.028,.224,.368),GREEN,.009)
        for z in (-.125,.125):
            a.rod((s*.041,.083,z),(s*.114,.083,z),.046,OIL,14)
            a.rod((s*.113,.083,z),(s*.136,.083,z),.032,STEEL,12)
            a.rod((s*.131,.083,z),(s*.147,.083,z),.016,ZINC,6)
    a.case((0.,-.119,.0),(.376,.058,.38),STEEL,.011)
    a.rod((-.165,-.209,.0),(.15,-.209,.0),.096,OIL,20)
    for i in range(11):
        x=-.104+.021*i
        a.rod((x,-.209,.0),(x+.013,-.209,.0),.098,STEEL if i%3 else ROPE,16)
    for s in (-1,1):
        a.rod((s*.132,-.209,.0),(s*.166,-.209,.0),.124,GREEN,16)
        a.rod((s*.156,-.209,.0),(s*.177,-.209,.0),.07,OIL,12)
        a.rod((s*.171,-.209,.0),(s*.185,-.209,.0),.026,ZINC,8)
    a.mark(METAL)
    a.case((0.,-.121,-.199),(.324,.074,.025),YELLOW,.006)
    striped(a,0.,-.122,-.213,.313,.056)
    a.mark(PAINT)
    a.save('traveller',2.)
    a=Batch()
    a.rod((0.,0.,0.),(0.,1.,0.),.0095,OIL,9)
    for i in range(3):
        angle=2*pi*i/3
        for j in range(27):
            def wire(k):
                u=angle+k*.811
                return (.00771*sin(u),k/27.,.00771*cos(u))
            a.rod(wire(j),wire(j+1),.0031,STEEL,5)
    a.save('drop_line',4.)

def sling():
    # Raised assembly. The rear shoes move away from the receiver's hands.
    a=Batch()
    a.case((0.,.197,0.),(1.376,.067,.094),YELLOW,.008)
    for s in (-1,1):
        for x in (-.592,.592):
            a.case((x,.134,.096*s),(.098,.073,.241),YELLOW,.009)
            a.case((x,.2,.076*s),(.077,.143,.021),OIL,.006)
        for x in (-.509,-.084,.084,.509):
            stud(a,x,.20,s*.046,.011)
    striped(a,.0,.197,-.049,.714,.059)
    a.mark(PAINT)
    for x in (-.592,.592):
        a.rod((x,.232,-.096),(x,.232,.096),.022,ZINC,10)
        for side in (-1,1):
            tie=(x,.233,side*.023)
            anchor=(x*.043,.477,side*.023)
            a.rod(tie,anchor,.011,OIL,9)
            a.rod(tie,(x*.866,.267,side*.023),.016,STEEL,10)
            a.rod((x,.233,.083*side),(x,.233,.107*side),.014,OIL,6)
    a.mark(METAL)
    a.rod((0.,.494,-.078),(0.,.494,.078),.078,STEEL,16)
    for s in (-1,1):
        a.case((0.,.493,.076*s),(.143,.186,.028),RED*.83,.014)
        a.rod((0.,.495,.076*s),(0.,.495,.101*s),.025,ZINC,8)
    a.rod((0.,.494,-.109),(0.,.494,.109),.011,BLACK,7)
    a.mark(METAL)
    a.save('lifting_bar',2.)
    # Two sliding cheeks. Each is shared across both sides of the panel.
    a=Batch()
    for x in (-.592,.592):
        a.case((x,-.019,0.),(.074,.336,.031),YELLOW,.006)
        a.case((x,-.019,.021),(.049,.254,.026),GREEN,.005)
        for y in (-.129,.008,.125):
            stud(a,x,y,-.017,.012)
        a.case((x,-.19,.006),(.094,.057,.053),OIL,.007)
        a.case((x,-.221,.035),(.092,.026,.112),ZINC,.006)
        a.case((x,.123,.074),(.058,.037,.178),STEEL,.005)
    a.mark(METAL)
    a.save('cheek',3.)


def cladding():
    # [FICTIONAL] One strapped bundle. The underside rests 208 mm below
    # the local origin until the smaller shoes slide out of its grooves.
    a=Batch()
    for i in range(3):
        y=-.174+i*.067
        paint=(CREAM*.743,GREEN*.987,CREAM*.982)[i]
        a.case((0.,y-.016,.0),(1.882,.033,.39),paint,.004)
        for j in range(5):
            z=(j-2)*.078
            a.case((.0,y+.011,z),(1.89,.025,.031),paint*.91,.003)
        for s in (-1,1):
            a.case((s*.939,y,.0),(.014,.062,.381),ZINC*.841,.003)
            a.case((0.,y,s*.191),(1.868,.063,.013),paint*.844,.003)
            for x in (-.768,-.267,.267,.768):
                a.rod((x,y,s*.191),(x,y,s*.201),.006,STEEL,7)
    a.mark(PAINT)
    for x in (-.413,.413):
        # Hidden green bands, metal catches and the scuffed underside.
        a.case((x,-.1,-.2),(.031,.211,.007),GREEN,.001)
        a.case((x,-.112,.198),(.031,.18,.006),GREEN,.001)
        a.case((x,-.101,-.209),(.057,.034,.014),OIL,.003)
        a.case((x,-.1,-.218),(.034,.009,.007),ZINC,.002)
        a.case((x,-.01,0.),(.031,.017,.399),GREEN,.003)
        a.case((x,-.204,.0),(.031,.008,.399),GREEN,.001)
    a.case((.367,-.102,-.199),(.183,.044,.004),CREAM*.967,.001)
    for i in range(11):
        a.case((.295+.0077*i,-.102,-.202),(.002+.002*(i%3),.026,.002),BLACK,.0006)
    a.mark(CANVAS)
    a.save('cladding',2.)


def badge():
    # Chest-space seams of the receiver's sling. The face plate folds
    # around the straps of the orange vest, leaving both arms free.
    a=Batch()
    for s in (-1,1):
        a.beam((s*.121,.143,-.254),(s*.066,-.139,-.25),.041,.026,SHALE)
        a.beam((s*.122,.143,-.254),(s*.113,.2,-.135),.036,.024,BLACK)
        a.case((s*.087,-.021,-.28),(.049,.054,.018),STEEL,.005)
        a.case((s*.087,-.021,-.291),(.029,.024,.004),GOLD,.002)
    a.mark(CANVAS)
    a.case((.0,-.12,-.263),(.136,.067,.02),ROPE,.007)
    a.rod((-.04,-.098,-.291),(.04,-.098,-.291),.009,ZINC)
    for x in (-.04,.04):
        a.rod((x,-.098,-.291),(x,-.141,-.291),.008,ZINC)
    a.rod((-.04,-.141,-.291),(.04,-.141,-.291),.008,STEEL)
    a.save('rigging_vest',4.)


if __name__=='__main__':
    tower()
    runner()
    sling()
    cladding()
    badge()
