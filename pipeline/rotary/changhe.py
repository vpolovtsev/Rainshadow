"""[FICTIONAL] Original faceted Z-10 illustration, lofted from photo studies.

The projections and dimensions describe the illustration only. Photo positions
and attribution are in reference/rotary/SOURCES.txt. The curved nacelle, wing
and tail skins use individual cross sections. The tandem glazing is cut
through, so a close camera can see the crew between the two door seals.
"""
from math import pi, cos, sin
import numpy as np
from manifold3d import triangulate
from airframes import (Frame, unit, spin, axis, DARK, PIN, BOOT, RIM, PIT,
                       FRAME, BRIGHT, LENS, rgb)
from metalwork import (sided, curved, join, frame, cover, sleeves, lamp,
                       tube, pod, hose, wheel, X, UP, Z, XY, WHITE, NICKEL,
                       TYRE, BLUE, ENAMEL, RED, YELLOW, INK, FLAT, GLASS)

# Longitudinal stations. Each section runs from keel to the distinctive
# side chine. The stations below both windows form a straight, shared sill.
STATIONS=np.array([
    # z,    width, bottom, crease, shoulder, deck
    (-5.43,.315,-1.276,-.754,-.498,-.392),
    (-5.24,.424,-1.285,-.717,-.409,-.287),
    (-4.89,.495,-1.291,-.664,-.312,-.179),
    (-4.44,.568,-1.315,-.589,-.252,-.158),
    (-4.11,.612,-1.339,-.544,-.223,-.158),
    (-3.68,.662,-1.352,-.467,-.149,-.133),
    (-3.08,.698,-1.362,-.366,-.065,-.071),
    (-2.77,.718,-1.377,-.312,-.023,-.039),
    (-2.14,.771,-1.399,-.207, .082, .076),
    (-1.54,.815,-1.392,-.127, .252, .334),
    (-.92,.896,-1.366,-.074, .398, .552),
    (-.40,.934,-1.328,-.066, .514, .707),
    (.61,.945,-1.238,-.071, .515, .743),
    (1.41,.865,-1.113,-.093, .481, .684),
    (1.94,.778,-.975,-.107, .418, .612),
    (2.38,.697,-.860,-.123, .354, .542),
    (3.93,.517,-.643,-.127, .265, .381),
    (5.31,.372,-.433,-.105, .229, .295),
    (6.14,.302,-.371,-.061, .182, .267),
    (6.52,.261,-.297, .003, .181, .237),
    (6.81,.218,-.237, .034, .166, .217),
    (7.02,.123,-.139, .054, .122, .177),
    (7.081,.044,-.03,.061,.086,.111)
])


def bulkhead(z):
    x,b,y,r,t=[np.interp(z,STATIONS[:,0],col) for col in STATIONS[:,1:].T]
    arc=np.array([(x*.586,b),(x*.744,b+.019),(x*.822,b+(y-b)*.144),
                  (x*.989,y-.047),(x,y),(x*.996,y+.031)])
    return np.array([(xx,yy,z) for xx,yy in arc])


def sill(z,s):
    return bulkhead(z)[-1]*[s,1.,1.]


def body(m):
    rail=[]
    deck=[]
    for z,x,b,y,r,t in STATIONS:
        side=bulkhead(z)
        rail.append(np.vstack([side[::-1]*[-1.,1.,1.],side]))
        if z<=-4.89 or z>=-1.54:
            row=np.array([side[-1],(x*.858,r,z),(x*.53,t,z),(-x*.53,t,z),
                          (-x*.858,r,z),side[-1]*[-1,1,1]])
            if (deck and deck[-1][0,2]>=-1.54) or -5.43<z<=-4.89:
                join(m.skin,deck[-1],row,WHITE)
            deck.append(row)
    for a,b in zip(rail,rail[1:]):
        join(m.skin,a,b,WHITE)
    sided(m.skin,np.vstack([rail[0],deck[0][1:-1]]),-Z,WHITE)
    sided(m.skin,np.vstack([rail[-1],deck[-1][1:-1]]),Z,WHITE)
    # The top of the gearbox rises into a soft-edged cowl behind the second seat.
    def ring(z,x,top,base):
        side=[(x*.716,base,z),(x,base+.141,z),(x,top-.52,z),
              (x*.815,top-.148,z),(x*.785,top-.066,z),(x*.71,top-.016,z),
              (x*.614,top,z)]
        return np.vstack((side,np.asarray(side)[::-1]*[-1,1,1]))
    shapes=[ring(*v) for v in (
        (-1.644,.577,1.418,.007),(-1.475,.634,1.686,.042),
        (-1.403,.672,1.744,.108),(-1.274,.708,1.775,.183),
        (-.611,.712,1.799,.254),(-.144,.676,1.817,.247),
        (.358,.62,1.673,.251),(1.165,.547,1.276,.282),
        (2.072,.372,.813,.216),(2.582,.271,.534,.069))]
    for a,b in zip(shapes,shapes[1:]):
        m.skin.loft(a,b,WHITE)
    sided(m.skin,shapes[0],-Z,WHITE)
    sided(m.skin,shapes[-1],Z,WHITE)
    m.trim.pin([0.,1.742,-.83],[0.,1.832,-.83],.346,FRAME,32)
    tube(m.trim,[0,1.717,-.83],spin('z',pi/2.),[(.05,.34),(.11,.32),(.146,.27),
         (.175,.263),(.19,.162),(.192,.104)],RIM)
    m.trim.pin([0.,1.856,-.83],[0.,2.165,-.83],.118,BOOT,24)


def cabin(m):
    # Each shell strip is wound with respect to the outside face. The side
    # light and the front pane share the upper windshield post.
    sides=[
        # outer posts meet the rail in sequence
        [(-4.89,-.179,.263),(-4.195,.566,.318),(-4.076,.611,.345),
         (-3.242,.723,.382),(-3.085,.719,.405),(-2.424,1.276,.354),
         (-2.266,1.321,.37),(-1.636,1.416,.423),(-1.539,1.386,.441)],
        # sections where solid roof replaces the windscreen
        [1,2,3,5,6,7]]
    edge=np.array([[x,y,z] for z,y,x in sides[0]])
    def facade(q,dir):
        sided(m.skin,q,dir,WHITE)
        sided(m.cabin,np.asarray(q)-.024*dir,-dir,PIT)
    for i in range(len(edge)-1):
        a,b=edge[i:i+2]
        corners=np.array([a,a*[-1,1,1],b*[-1,1,1],b])
        if i in sides[1]:
            facade(corners,UP)
        else:
            d=unit(np.cross(b-a,X))
            q=corners*.91+corners.mean(0)*.09
            for j in range(4):
                facade([corners[j-1],corners[j],q[j],q[j-1]],d)
            frame(m.trim,m.glass,q,d,.028)
            if i in (0,4):
                # Pivot at the top, a narrow blade parked on the port side.
                corner=b-X*.047
                upper=corner+d*.034
                centre=b*.60+a*.40-X*.371
                contact=centre+d*.015
                m.trim.pin(corner-d*.019,upper,.024,FLAT,10)
                m.trim.pin(upper,contact+d*.009,.0095,FRAME,8)
                m.trim.pin(upper-X*.014,contact-X*.017,.006,BOOT,7)
                span=(b-a)*.291+X*.039
                m.trim.pin(contact-span,contact+span,.009,INK,7)
                for sign in (-1.,1.):
                    m.trim.pin(contact+.014*d,contact+span*.704*sign,.006,RIM,6)
    for s in (-1.,1.):
        p=edge*[s,1.,1.]
        # First and second door frames. Taper each opening forward and
        # rake the near edge towards the back of the cockpit.
        front=np.array([(.511,.112,-4.446),(.398,.505,-4.109),
            (.44,.616,-3.354),(.581,.141,-3.152),(.613,.072,-3.216),
            (.581,-.168,-4.078),(.546,-.124,-4.201)])*[s,1.,1.]
        back=np.array([(.5,.936,-2.749),(.407,1.218,-2.381),
            (.464,1.331,-1.683),(.619,.667,-1.699),(.626,.546,-1.777),
            (.617,.382,-2.344),(.572,.416,-2.512)])*[s,1.,1.]
        # Cut both openings from the same wall. Triangulate the elevation
        # using the unmodified XYZ positions at every window corner.
        sill_row=[sill(z,s) for z in STATIONS[::-1,0] if -4.89<=z<=-1.54]
        bank=np.vstack((p,[s*.692,.272,-1.54],sill_row,[s*.425,-.312,-4.89]))
        outlines=[bank[::-1],front,back]
        flat=np.vstack(outlines)
        for tri in triangulate([path[:,[2,1]] for path in outlines],allow_convex=False):
            facade(flat[tri],s*X)
        for q,endside in ((front,s*X+.261*UP),(back,s*X+.29*UP)):
            frame(m.trim,m.glass,q,endside,.035)
            for j in (0,2,3,5):
                pt=q[j]+s*X*.022
                m.trim.pin(pt,pt+s*X*.012,.0074,PIN,6)
            midrail=(q[3]+q[4])*.5
            m.trim.pin(midrail-s*X*.016,midrail+s*X*.054,.016,FRAME)
            m.trim.pin(midrail+s*X*.051,midrail+s*X*.051+Z*.122,.012,PIN)
        # Brow sensors and a sculpted leading edge on the side-post rail.
        for j in (1,5):
            a=p[j]
            m.trim.pin(a-X*.026,a+X*.028,.021,FRAME,10)
            m.trim.pin(a-X*.014,a+X*.018,.023,RIM,10)
        for y,z in ((-.271,-4.678),(.139,-2.817),(.653,-1.579)):
            pt=[s*(.494 if z<-4 else .635),y,z]
            m.trim.box(pt,(.108,.042,.088),RIM)
    m.cabin.box([0.,-.904,-3.26],(.938,.077,3.31),PIT)
    m.cabin.box([0.,.31,-1.564],(.947,1.986,.087),PIT)


def engine(m):
    # Two separate fairings. The oval intake screen is recessed into a
    # band just aft of the pointed lip. Exit lips face slightly outboard.
    profile=np.array([
      (-1.405,.729,.704,.012,.012),(-1.343,.761,.714,.123,.132),
      (-1.206,.805,.735,.261,.256),(-1.027,.868,.735,.37,.343),
      (-.818,.896,.742,.448,.419),(-.487,.919,.75,.493,.468),
      (-.332,.923,.752,.501,.483),(.067,.926,.751,.51,.49),
      (.753,.917,.744,.486,.477),(1.229,.897,.729,.453,.445),
      (1.624,.863,.698,.413,.394),(1.946,.845,.663,.362,.343),
      (2.024,.858,.66,.347,.33)])
    for s in (-1.,1.):
        def map_skin(z,t,offset=0):
            u,h,w,r=(np.interp(z,profile[:,0],c) for c in profile[:,1:].T)
            return np.stack([s*(u+np.cos(t)*(w+offset)),h+np.sin(t)*(r+offset),
                             np.broadcast_to(z,np.broadcast(z,t).shape)],axis=-1)
        t=np.arange(48)*pi/24
        rings=np.array([map_skin(z,t) for z in profile[:,0]])
        curved(m.skin,rings,WHITE,invert=s<0)
        sided(m.skin,rings[0],-Z,WHITE)
        # Thin dark return, clamp band and separate metal exhaust throat.
        exit=np.array([.858*s,.66,2.013])
        tilt=spin('y',s*.376)@spin('y',-pi*.5)
        tube(m.trim,exit,spin('y',-pi*.5),[(-.059,.341),(.003,.36),(.069,.34),
             (.097,.318),(.1,.239),(.053,.199)],FRAME,36)
        tube(m.trim,exit,tilt,[(-.07,.207),(.046,.294),(.194,.307),(.296,.313),
             (.306,.304),(.304,.289),(.213,.285)],rgb('8b8474'),36)
        tube(m.trim,exit,tilt,[(.243,.294),(.05,.263),(-.146,.196),(-.192,.012)],DARK,36)
        m.trim.pin(exit+tilt[:,0]*.096,exit+tilt[:,0]*.108,.263,INK,32)
        for off in (0.,.191):
            tube(m.trim,exit,tilt,[(off,.323),(off+.01,.325),
                                  (off+.017,.315)],PIN,36)
        # Honeycomb guard. Follow the cowl curvature on all three axes.
        c=-.536
        def oval(rad,h):
            t=np.arange(44)*pi/22.
            return map_skin(c+rad*.283*np.cos(t),rad*.824*np.sin(t),h)
        disc=oval(.998,.017)
        for i,point in enumerate(disc):
            sided(m.trim,[map_skin(c,0.,.023),disc[i-1],point],s*X,INK)
        for r0,r1,h0,h1,col in ((1.19,1.13,.004,.025,m.base),(1.13,1.07,.025,.048,m.base*1.48),
                    (1.07,1.,.048,.052,RIM),(1.,.94,.052,.043,BOOT),(.94,.923,.043,.008,FLAT)):
            a,b=oval(r0,h0),oval(r1,h1)
            if s>0:a,b=a[::-1],b[::-1]
            m.trim.loft(a,b,col)
        for i in range(-11,12):
            frac=i/12.
            z=c+.262*frac
            limit=.76*np.sqrt(1.-frac**2)
            ang=np.linspace(-limit,limit,8)
            rows=np.stack([map_skin(z+u,ang,h) for u,h in ((-.006,.019),(-.003,.031),(.006,.02))])
            curved(m.trim,rows,FLAT*1.36,invert=s<0,loop=False)
        for i in range(-12,13):
            ang=i*.0594
            limit=.263*np.sqrt(1.-(ang/.759)**2)
            zs=c+np.linspace(-limit,limit,6)
            rows=np.stack([map_skin(zs,ang+u,.033) for u in (-.007,.007)])
            curved(m.trim,rows,FRAME,invert=s>0,loop=False)
        for i in range(12):
            a=i*pi/6.
            p=map_skin(c+.311*sin(a),.92*cos(a),.037)
            m.trim.pin(p,p+[s*.016,0,0],.0084,PIN,6)
        for z in (-.937,-.152,.413,1.596):
            lip=np.stack([map_skin(z+u,t,h) for u,h in
                         ((-.013,.003),(-.009,.014),(.009,.014),(.013,.003))])
            curved(m.trim,lip,RIM,invert=s<0)
        # Secondary air apertures, inspection covers and rows of cooling ribs.
        lamp(m.trim,map_skin(-.013,.637,.015),[s,.6,0],.069,DARK)
        lamp(m.trim,map_skin(.26,1.011,.011),[s,.92,.0],.043,INK)
        for i in range(11):
            a=.825-.073*i
            qt=[map_skin(z,u,.007) for z,u in
                ((1.252,a-.061),(1.543,a-.061),(1.543,a),(1.252,a))]
            sided(m.trim,qt,s*X,INK)
            m.trim.pin(map_skin(1.254,a,.019),map_skin(1.539,a,.019),.0097,
                       rgb('504f45'),7)
        lamp(m.trim,map_skin(1.028,.63,.015),[s,.6,.18],.031,BRIGHT)


def skid(m):
    # Exposed landing gear and brake lines. Left/right sidewall and hub
    # trim are reversed, so the axle heads face outwards on both wheels.
    for s in (-1.,1.):
        seat=np.array([s*.643,-.402,-3.149])
        leg=np.array([s*.57,-1.096,-3.304])
        axle=np.array([s*1.341,-1.827,-2.43])
        lamp(m.trim,seat,[s*.95,-.28,0],.141,INK)
        sleeves(m.trim,leg,axle,.062,RIM,14)
        m.trim.pin(leg,leg*.74+axle*.26,.073,FLAT,14)
        a=seat*.38+axle*.62
        b=seat*.214+axle*.786
        sleeves(m.trim,seat,a,.054,FRAME,16)
        m.trim.pin(a,b,.041,BRIGHT,14)
        sleeves(m.trim,b,axle,.054,FRAME,12)
        for n,h in enumerate([.724,.846]):
            c=seat*(1.-h)+axle*h
            m.trim.pin(c,c-Z*.112,.024,PIN,6)
        hose(m.trim,[seat+[s*.049,0,-.048],a+(.032*s,.095,-.071),
                     b+(.053*s,.052,-.122),axle-(0,0,.097),axle],.0097,DARK)
        for h in (.42,.65):
            f=leg*(1.-h)+axle*h
            g=seat*(1.-h)+axle*h
            m.trim.pin(f,f*(1.-.418)+g*.418,.022,BOOT,8)
        wheel(m.trim,[s*1.512,axle[1],axle[2]],.334,.217,s)
        m.trim.pin(axle,axle+[s*.165,0,0],.113,FRAME,16)
        m.trim.pin(axle+[s*.04,0,0],axle+[s*.073,0,0],.131,BOOT,18)
    tail=np.array([0.,-1.238,6.239])
    A=np.array([0.,-.458,5.462])
    B=np.array([0.,-.411,6.177])
    bar=A*.29+tail*.71
    wheel(m.trim,tail,.205,.128,1,24)
    m.trim.pin(A,A+.37*(tail-A),.069,FRAME,16)
    sleeves(m.trim,A+.33*(tail-A),bar,.042,BRIGHT,14)
    sleeves(m.trim,B,bar,.031,FLAT)
    for s in (-1.,1.):
        m.trim.pin(A,A+[s*.114,0.,0.],.082,FLAT)
        m.trim.pin(A+s*.094*X,bar+s*.045*X,.028,RIM,8)
        m.trim.pin(B+s*.077*X,bar+s*.028*X,.023,FRAME,8)
        cover(m.trim,[bar+(s*.082,.066,-.094),bar+(s*.082,-.079,-.059),
                      tail+(s*.081,-.068,-.032),tail+(s*.081,-.021,.091),
                      bar+(s*.082,.091,.073)],s*X,.024,FLAT)
        m.trim.pin(tail+s*.069*X,tail+s*.103*X,.036,PIN,8)


def section(s,x,y,z,chord,h):
    # Section in YZ. Leading edge radius, high point and a thin aft seam.
    yz=[(-.426,.09),(-.404,.29),(-.33,.446),(-.163,.509),(.201,.361),
        (.52,.122),(.574,.089),(.574,-.095),(.164,-.282),(-.231,-.418),
        (-.356,-.36),(-.416,-.212)]
    return np.array([[x*s,y+b*h,z+a*chord] for a,b in yz][::int(s)])


def foil(m,s,rows):
    shapes=[section(s,*row) for row in rows]
    for a,b in zip(shapes,shapes[1:]):
        m.skin.loft(a,b,WHITE)
    sided(m.skin,shapes[-1],s*X,WHITE)
    sided(m.skin,shapes[0],-s*X,WHITE)


def stingers(m):
    for s in (-1.,1.):
        foil(m,s,[(.781,-.157,-.617,1.938,.311),(.957,-.118,-.572,1.771,.241),
                  (1.265,-.117,-.453,1.52,.197),(2.634,-.057,-.236,1.053,.127),
                  (2.996,-.034,-.197,.956,.119),(3.129,-.027,-.163,.957,.102)])
        # A teardrop-shaped fairing sits on each wing tip.
        base=np.array([3.103*s,.007,-.142])
        pod(m.trim,base,(.663,.133,.111),m.base,spin('y',-pi/2.),24,14)
        lamp(m.trim,base+[0,.009,-.628],-Z,.057,RED if s<0 else BLUE)
        lamp(m.trim,base+[s*.094,0.,.268],s*X,.038,BRIGHT)
        m.trim.pin(base+[s*.018,.119,.114],base+[s*.018,.477,.156],.005,BOOT,6)
        m.trim.pin(base-X*s*.052+Z*.62,base-X*s*.052+Z*.839,.003,PIN,5)
        # Twin external carriers. Brackets, braces and bolts follow the rake
        # of the short wing, including the warm bare-metal contact pads.
        for x,y,z in ((1.685,-.184,-.441),(2.648,-.137,-.226)):
            origin=np.array([s*x,y,z])
            m.trim.box(origin,(.194,.102,.668),FRAME,.023)
            m.trim.box(origin+[0,-.064,0.],(.147,.085,.841),RIM,.018)
            m.trim.box(origin+[0,-.111,0.],(.166,.031,.734),BOOT)
            for h in (-1.,1.):
                for a in (-.248,.248):
                    p=origin+[h*.078,-.038,a]
                    m.trim.box(p,(.039,.12,.107),PIN,.009)
                    m.trim.pin(p-[h*.024,0,0],p+[h*.032,0,0],.021,BRIGHT,8)
                    q=p+[h*.108,-.159,0]
                    m.trim.pin(p,q,.016,FLAT,8)
                    m.trim.pin(q+.014*UP,q-.021*UP,.034,RIM,8)
                    m.trim.pin(q+.033*UP,p+[h*.039,-.038,.092],.013,NICKEL,6)
            hose(m.trim,[origin-Z*.224+X*.078,origin-Z*.287+X*.119-UP*.102,
                         origin+X*.097-UP*.154,origin+Z*.116+X*.072],.012,DARK)
        foil(m,s,[(.208,.039,5.963,.824,.141),(.437,.057,6.028,.797,.083),
                  (1.501,.112,6.21,.528,.054),(1.667,.121,6.258,.485,.051),
                  (1.726,.137,6.264,.431,.031)])
        lamp(m.trim,[1.725*s,.124,6.221],s*X,.029,FRAME)
        for q in (-.057,.073):
            m.trim.pin([s*1.67,.122,6.454+q],[s*1.67,.128,6.731+q],.0038,PIN,6)


def boom(m):
    def trace(y,stem,aft,x):
        return np.array([(a*x,y,stem+(aft-stem)*b) for a,b in [
            (0,.0),(-.347,.015),(-.865,.105),(-1.,.242),
            (-.516,.805),(-.17,1.),(.17,1.),(.516,.805),
            (1.,.242),(.865,.105),(.347,.015)]])
    for rows in (
        [(-.798,5.389,6.892,.118),(-.743,5.284,6.903,.146),
         (-.432,4.918,6.839,.221),(-.23,4.785,6.789,.253),(.013,5.021,6.709,.245)],
        [(.096,4.617,6.604,.307),(.258,5.015,6.596,.274),
         (.367,5.315,6.656,.252),(.593,5.561,6.811,.214),
         (1.416,6.383,7.167,.144),(1.807,6.756,7.326,.121),
         (1.961,6.879,7.404,.108)]):
        rings=[trace(*row) for row in rows]
        for a,b in zip(rings,rings[1:]):
            m.skin.loft(a,b,WHITE)
        sided(m.skin,rings[-1],UP,WHITE)
        sided(m.skin,rings[0],-UP,WHITE)
    base=np.array([0,1.806,7.079])
    pod(m.trim,base,(.429,.211,.204),m.base,spin('y',-pi/2.),24,12)
    sleeves(m.trim,base,base+.275*X,.125,RIM,18)
    m.trim.pin(base+.231*X,m.axis,.062,BRIGHT,16)
    lamp(m.trim,[0.,1.977,7.242],UP,.044,RED)
    m.trim.pin([0,1.95,7.284],[0,2.322,7.302],.0067,BOOT,6)
    m.trim.pin([0,1.916,7.33],[0,1.953,7.918],.0047,PIN,6)
    for i in range(6):
        y=.549+i*.205
        a=[-.059,y,6.402+y*.465]
        m.trim.pin(a,np.array(a)+[0,.072,.037],.017,FRAME,8)
    m.trim.pin([0.,.241,4.65],[0.,1.403,4.849],.0056,BOOT,7)
    for c,y,z,h,w in ((.384,.336,4.291,.469,.172),(-.463,-.52,3.004,.654,.144)):
        a=np.array([0.,y,z])
        b=a+np.array([0.,c,.19*c])
        cover(m.trim,[a-Z*w*.6,b-Z*w*.48,b+Z*w*.62,a+Z*w*.6],X,.031,m.base)
        m.trim.box(a,(.137,.088,.268),RIM)
    m.trim.pin([0.,-.828,2.224],[0.,-1.52,2.422],.0056,DARK,6)


def chin(m):
    # Sculpted nose extension, split glass ball and short underslung fairing.
    # Cosmetic only. It shares no transforms with the game's attack logic.
    t=m.trim
    lamp_c=np.array([0.,-.931,-5.729])
    c=lamp_c
    t.box([0.,-.696,-5.466],(.595,.578,.335),m.base*.78,.074)
    t.box([0.,-.558,-5.611],(.512,.223,.357),m.base,.062)
    tube(t,c,spin('z',pi/2),[(.246,.339),(.254,.376),(.297,.381),(.328,.382),
         (.35,.374),(.424,.355),(.506,.312),(.543,.278),(.547,0)],m.base*.661,36)
    t.pin(c+.52*UP,c+.59*UP,.181,FLAT,24)
    pod(t,c+.58*UP,(.168,.104,.157),m.base,XY,18,10)
    t.pin(c+.297*UP,c+.305*UP,.386,RIM,36)
    t.pin(c+.233*UP,c+.262*UP,.36,INK,32)
    pod(t,c,(.343,.336,.317),BOOT,XY,28,16)
    tube(t,c,spin('z',pi/2),[(-.159,.298),(-.142,.309),(-.133,.306)],FRAME,32)
    for s in (1.,-1.):
        pod(t,c+s*.319*X+.104*UP,(.058,.248,.174),m.base*.691,
            spin('x',s*.019),18,8)
        t.pin(c+s*.323*X,c+s*.381*X,.121,RIM,18)
        t.pin(c+s*.372*X,c+s*.386*X,.113,FRAME,18)
        for k in range(6):
            q=c+.375*s*X+np.array([0.,.099*cos(k*pi/3),.099*sin(k*pi/3)])
            t.pin(q,q+s*.015*X,.006,PIN,6)
    for x,y,z,r in [(-.119,.045,-.273,.117),(.105,.073,-.284,.086),
                    (.078,-.071,-.301,.043),(-.078,-.137,-.271,.032)]:
        dest=c+(x,y,z)
        normal=unit(np.array([x*.4,y*.4,-.297]))
        lamp(t,dest,normal,r,BLUE)
        lamp(t,dest+normal*r*.331,normal,r*.463,INK)
        lamp(t,dest+normal*r*.578+UP*r*.176-X*r*.113,normal,r*.107,BRIGHT)
    for s in (-1.,1.):
        for k in range(4):
            a=pi*(.045+.142*k)
            q=c+.375*np.array([s*cos(a),0,-sin(a)])+UP*.317
            t.pin(q,q+unit(q-c)*.02,.009,PIN,6)
    shoe=np.array([0.,-1.324,-4.98])
    t.pin(shoe+UP*.094,shoe-UP*.086,.318,FRAME,32)
    t.pin(shoe-UP*.058,shoe-UP*.092,.334,PIN,32)
    tube(t,shoe,spin('z',-pi/2.),[(.095,.313),(.137,.304),(.321,.24),(.366,.207),
              (.371,.121)],m.base,28)
    jaw=shoe-UP*.35
    t.pin(jaw-X*.214,jaw+X*.214,.144,RIM,20)
    for s in (-1.,1.):
        pt=jaw+X*s*.161
        t.pin(pt,pt+X*s*.058,.142,m.base,16)
        t.pin(pt+X*s*.042,pt+X*s*.066,.081,FRAME,16)
        for a in range(5):
            u=pt+s*X*.048+[0,.107*cos(a*pi*.4),.107*sin(a*pi*.4)]
            t.pin(u,u+s*X*.016,.0092,PIN,6)
    yoke=jaw-UP*.155-Z*.268
    t.box(yoke,(.228,.135,1.084),FRAME,.023)
    t.box(yoke+[0,-.07,.051],(.158,.047,.885),BOOT,.009)
    t.box(yoke+[0,.09,-.077],(.159,.11,.444),RIM,.027)
    t.pin(yoke-.441*Z,yoke-1.668*Z,.024,DARK,14)
    t.pin(yoke-.423*Z,yoke-.644*Z,.05,FRAME,14)
    t.pin(yoke-1.513*Z,yoke-1.671*Z,.033,FRAME,14)
    hose(t,[shoe+.279*Z,yoke+.569*Z,yoke+.075*X+.626*Z,yoke+.145*X+.531*Z,
            yoke+.123*X+.226*Z],.016,BOOT,7)
    for i in range(4):
        a=yoke+Z*(i*.176-.277)
        t.pin(a-X*.116,a+X*.116,.021,PIN,6)


def aerials(m):
    t=m.trim
    for s in (-1.,1.):
        # Shoulder pitot tubes, handles and fasteners follow each cheek.
        for loc,width,h,d in ((-4.117,.562,-.842,.443),(-1.954,.736,.093,.282),
                    (-.991,.852,-.116,.367),(1.365,.815,-.083,.466)):
            c=np.array([s*width,h,loc])
            pts=[c-Z*d*.5,c-Z*d*.424+.091*X*s,c+Z*d*.424+.091*X*s,c+Z*d*.5]
            hose(t,pts,.015,FRAME,8)
            for p in (pts[0],pts[3]):
                t.pin(p-X*s*.062,p+X*s*.022,.023,BOOT,8)
        root=np.array([s*.682,-.898,-3.908])
        pod(t,root,(.142,.104,.264),m.base*.846,XY,18,10)
        lamp(t,root-Z*.213,-Z,.042,GLASS)
        t.pin(root-Z*.207,root-Z*.512,.013,RIM)
        a=np.array([s*.457,-.272,-4.826])
        t.pin(a-Z*.151,a+Z*.075,.037,BOOT)
        t.pin(a-Z*.135,a-Z*.595,.0127,PIN)
        a=np.array([s*.386,-.757,-5.236])
        lamp(t,a,s*X,.064,BLUE)
        t.box([s*.488,-.823,-4.684],(.119,.119,.172),FLAT,.031,spin('x',.278))
        t.box([s*.525,-.836,-4.689],(.089,.111,.138),BOOT,.037,spin('x',.278))
        for z in (.607,1.744):
            t.box([s*.438,-1.204+(z-.607)*.204,z],(.209,.054,.336),FRAME)
        for z,x,y in ((1.599,.793,-.433),(1.95,.71,-.396),(3.393,.501,-.321)):
            c=np.array([s*x,y,z])
            if z>1.8:
                t.box(c,(.119,.152,.23),FRAME,.029,spin('x',.101))
                for i in range(6):
                    t.pin(c+X*s*.059+UP*(i*.021-.051)-Z*.079,
                          c+X*s*.059+UP*(i*.021-.051)+Z*.079,.0069,BOOT,6)
            else:
                lamp(t,c,s*X,.066,BRIGHT)
        for q in (0.,.101):
            p=np.array([s*(.584-q*.27),1.561+q,-1.258])
            t.pin(p-s*.074*X,p,.049,FRAME,10)
            lamp(t,p,[s,.452,-.2],.047,PIT)
        t.box([s*.57,1.544,-.897],(.074,.071,.202),PIT,.013)
    lamp(t,[0,-1.393,-2.594],-UP,.187,RIM)
    pod(t,[0,-1.161,1.09],(.268,.149,.308),BRIGHT,XY,18,8)
    for z in (-3.667,-3.097):
        c=[0.,-1.347 if z< -3.2 else -1.36,z]
        t.box(c,(.562,.032,.423),RIM)
        t.box(np.array(c)-UP*.015,(.503,.018,.351),rgb('948364'))
    for k in range(5):
        t.pin([.147+k*.029,-.209,-4.993],[.147+k*.029,-.095,-4.993],.009,DARK,7)
    t.pin([0.,.46,3.146],[0.,.756,3.221],.0167,FRAME)
    lamp(t,[0.,.451,3.322],UP,.047,RED)


def crown(m):
    hub=m.hub
    fin=m.tail
    c=m.crown
    f=m.axis
    tube(hub,c,spin('z',pi/2.),[(-.269,.126),(-.237,.166),(-.207,.261),
         (-.167,.283),(-.132,.221),(-.076,.197),(.0,.269),(.081,.273),
         (.098,.208),(.138,.131),(.166,.013)],FRAME,28)
    hub.pin(c-UP*.222,c-UP*.193,.284,PIN,28)
    hub.pin(c+UP*.113,c+UP*.133,.176,BOOT,24)
    pod(hub,c+UP*.115,(.193,.102,.193),RIM,XY,20,8)
    for i in range(5):
        R=spin('y',i*pi*.4)
        x,_,z=R.T
        sleeves(hub,c+.164*x,c+.745*x,.067,FRAME,14)
        hub.pin(c+x*.541,c+x*.731,.088,RIM,12)
        hub.box(c+x*.806,(.37,.107,.201),FRAME,.019,R)
        hub.box(c+x*.887+UP*.039,(.24,.062,.233),RIM,.023,R)
        for s in (-1.,1.):
            a=c+.634*x+.09*z*s
            b=c+.808*x+.069*z*s
            hub.pin(a- .047*UP,a+.07*UP,.039,BOOT,10)
            hub.pin(b-.047*UP,b+.099*UP,.026,PIN,8)
            sleeves(hub,c+.24*x+.073*z*s,a,.027,PIN,8)
            hub.pin(a,b,.023,RIM,8)
        p=c+.252*x+.099*z-.21*UP
        q=c+.517*x+.165*z
        r=c+.377*x+.081*z-.142*UP
        hub.pin(r,p,.025,FRAME,10)
        hub.pin(c+.456*x,q,.034,RIM,10)
        sleeves(hub,p,q,.016,NICKEL,8)
        hub.pin(c+.092*x+.128*UP,c+.156*x+.184*UP,.023,PIN,8)
    fin.pin(f-X*.127,f+X*.063,.093,RIM,16)
    pod(fin,f+.056*X,(.071,.121,.121),FRAME,XY,16,8)
    for j in range(4):
        v=spin('x',j*pi/2.)@Z
        sleeves(fin,f+.046*v,f+.271*v,.037,PIN,10)
        fin.pin(f+.237*v-X*.064,f+.237*v+X*.068,.028,FRAME,10)


def build():
    m=Frame("storm")
    for author in (body,cabin,engine,skid,stingers,boom,chin,aerials,crown):
        author(m)
    return m
