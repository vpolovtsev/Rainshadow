"""[FICTIONAL] Exterior bodywork for the two forward-control road vehicles.

Separate stamping, window rebate, rain glass and interior allow a moving
driver and real sight through the cab without a second painted windshield.
"""
from math import pi, tau
import numpy as np

from foundry import (BOOT, DARK, PIN, LENS, AMBER, RED, DULL, COAT, FIXED,
                     CASTING, PRISM, RUBBER, rgb, unit, spin)
from motor import (Carrier, PITCH, PEAT, CHROME, IVORY, RED_OXIDE, BRASS,
                   grab, ring, cable, clasp, aperture, stud, locker, step, axles, tail,
                   hood, pads, barrel, band)
from roadstudies import blades


def outline(w,front,rear,bevel=.113):
    b = bevel
    return [(w-b,front),(-w+b,front),(-w,front+b),(-w,rear-b),
            (-w+b,rear),(w-b,rear),(w,rear-b),(w,front+b)]


def weatherstrip(m,corners,front=False):
    # Corners in front-face order, lower right to lower left for the screen.
    m.glass(corners,front)
    p = np.array(corners)
    outward = unit(np.cross(p[1]-p[0],p[3]-p[0]))
    for i in range(4):
        a,b = p[i-1],p[i]
        m.base.pin(a,b,.023,BOOT,8,RUBBER)
        m.base.pin(a-outward*.033,b-outward*.033,.037,m.c*.91,7)
        m.base.pin(a+outward*.018,b+outward*.018,.0065,PEAT,7,RUBBER)
        # Small rubber radius at the inner corners.
        m.base.pin(a+unit(b-a)*.046,a+unit(p[i-2]-a)*.046,.017,DARK,7,RUBBER)


def cab(m,front,rear,half,bottom,sill,crown,lean,spread,*,split,extra):
    a,c = m.base,m.c
    # Slopes differ between the crown and the window. The beltline wraps
    # over three stamped sections. Join the glazing to real corner posts.
    upper = half-.052
    fw = half-.133
    rake = (crown-sill)*lean
    shoulder = outline(half,front,rear)
    top = outline(upper,front+rake,rear)
    a.shell([(bottom,outline(half-.074,front+.036,rear-.028)),
             (bottom+.086,shoulder),(sill-.041,shoulder),
             (sill,outline(half-.006,front+.012,rear))],c)
    # Leave the cabin open. Its dashboard and seat backs must remain visible.
    for values in (a.parts,a.colours,a.styles):
        values.pop()
    a.shell([(crown,top),
             (crown+.098,outline(upper-.028,front+rake+.026,rear-.013)),
             (crown+.141,outline(upper-.067,front+rake+.078,rear-.065))],c*1.064)
    a.box((0,crown+.018,.5*(front+rear+rake)),(2*upper+.037,.043,rear-front-rake+.047),c*.854,.013)
    # Back wall in the cab stays dark even if light reaches the other side.
    a.box((0,(crown+sill)/2,rear-.059),(2*upper-.077,crown-sill+.11,.138),c*.72)
    a.box((0,(crown+sill)/2,rear-.144),(2*upper-.112,crown-sill,.052),PEAT)
    for s in (-1.,1.):
        def face(x,dy):
            return (s*(x-.053*dy),sill+(crown-sill)*dy,front+rake*dy+.011)
        def edge(z,dy):
            return (s*(half-.052*dy),sill+(crown-sill)*dy,z)
        for i,j in [(0,1),(1,2)]:
            sloped = [face(fw,.0),edge(front+.147,.0),edge(front+.243,.0)]
            raised = [face(fw,1.),edge(front+rake+.147,1.),edge(front+rake+.243,1.)]
            a.face([sloped[i],sloped[j],raised[j],raised[i]][::-int(s)],c)
        a.pin(face(fw,0.),face(fw,1.),.057,c,9,COAT)
        a.pin(edge(front+.142,0.),edge(front+rake+.142,1.),.059,c,9,COAT)
        a.pin(edge(front+.241,0.),edge(front+rake+.241,1.),.048,c,9,COAT)
        if split:
            f = [face(fw-.012,0.),face(.036,0.),face(.089,1.),face(fw-.012,1.)]
            if s<0: f=[f[1],f[0],f[3],f[2]]
            weatherstrip(m,f,True)
        z = rear-.225
        cut = front+spread
        panes = [(front+.234,front+rake+.234,cut)]
        if extra:
            panes.append((cut+.112,cut+.112,z))
            a.box(((half-.026)*s,(crown+sill)*.5,cut+.048),
                  (.102,crown-sill+.054,.142),c,.017,spin('z',s*.057))
        for zz,zt,end in panes:
            f = [edge(zz,0.),edge(end,0.),edge(end,1.),edge(zt,1.)]
            if s>0: f=[f[1],f[0],f[3],f[2]]
            weatherstrip(m,f)
            for t in [zz,end]:
                a.box(((half+.003)*s,.5*(bottom+sill),t),
                      (.019,sill-bottom-.178,.011),BOOT)
        a.box((s*(half-.073),.5*(sill+crown),.5*(rear+panes[-1][2])),
              (.184,crown-sill+.016,rear-panes[-1][2]+.046),c,.029,spin('z',.058*s))
        a.box((s*(half-.014),sill-.047,.5*(front+rear)+.027),(.063,.057,rear-front-.193),c*1.05)
        a.box((s*(half+.011),sill-.224,cut-.171),(.031,.124,.273),c*.675)
        grab(a,(s*(half+.027),sill-.214,cut-.171),(0.,0.,.206),(.042*s,.0,.0),PIN*.66,.017)
        if extra:
            grab(a,(s*(half+.009),sill-.214,z-.186),(0.,0.,.18),(.054*s,.0,.0),DULL,.016)
        for y in [bottom+.189,sill-.142]:
            a.pin((s*half,y,front+.244),(s*half,y+.119,front+.244),.027,c*.84,8)
    if split:
        a.pin((0,sill,front),(0,crown,front+rake),.052,c*.761,9)
    else:
        weatherstrip(m,[(fw,sill,front),(-fw,sill,front),
                        (-fw+.054,crown,front+rake),(fw-.054,crown,front+rake)],True)


def mirrors(m,w,h,z,offset,small=True):
    a,c = m.base,m.c
    for s in [-1.,1.]:
        x = (w+offset)*s
        anchor = (w-.028)*s
        for t in [-1.,1.]:
            y = h+t*.297
            a.box((anchor,y,z+.165),(.086,.092,.149),c*.83,.014)
            cable(a,[(anchor,y,z+.166),(x*.966,y,z+.163),(x,y,z+.125),(x,y,z)],.015,PEAT)
            stud(a,(anchor+s*.044,y,z+.181),(.016*s,0,0),.019,PIN)
        a.pin((x,h-.32,z),(x,h+.317,z),.017,DULL,10)
        for y,height in ([(h+.105,.351),(h-.182,.167)] if small else [(h,.483)]):
            basis = spin('y',-.254*s)
            pos = np.array([x,y,z])
            a.box(pos,(.216,height,.116),BOOT,.037,basis,RUBBER)
            a.box(pos+basis[:,2]*.058,(.184,height-.031,.012),LENS*1.62,basis=basis,style=PRISM)
            a.box(pos-basis[:,2]*.059,(.165,height-.067,.009),PEAT,basis=basis,style=RUBBER)


def ladder(a,x,y,z,w,n,c):
    for s in [-1.,1.]:
        end = z+s*w*.5
        a.pin((x,y,end),(x,y-.314*n,end),.019,c,8)
        a.pin((x,y,end),(x*.881,y,end),.024,PEAT,8)
    for j in range(n):
        q = y-(j+1)*.314
        a.box((x,q,z),(.115,.032,w+.046),c*.891)
        for i in range(5):
            a.box((x,q+.02,z+w*.176*(i-2)),(.095,.011,.032),DULL)


def deck(m,half,w,r,axles_z,front,rear,y,width):
    a,c = m.base,m.c
    axles(a,half,axles_z,r,y-.373,c)
    a.box((0,y-.133,(front+rear)*.5),(width*2,.213,rear-front),c*.851,.039)
    a.box((0,y-.031,(front+rear)*.5),(2*width+.078,.059,rear-front+.059),c*1.01,.011)
    a.box((0,y-.337,(front+rear)*.5),(.935,.259,rear-front+.048),PEAT,.035)
    for s in [-1.,1.]:
        for h in [-.59,-.307]:
            a.box((s*.534,y+h,(front+rear)*.5),(.141,.065,rear-front),DULL)
        a.box((s*.571,y-.458,(front+rear)*.5),(.053,.299,rear-front),c*.648)
        a.box((s*width,y-.197,(front+rear)*.5),(.068,.046,rear-front-.021),c)
        for z in np.linspace(front+.217,rear-.18,15):
            a.box((s*(width-.002),y-.137,z),(.089,.219,.045),c*.974)
            stud(a,(s*(width+.042),y-.103,z),(s*.016,0,0),.013,DULL)
            a.pin((s*.588,y-.538,z),(s*.59,y-.36,z),.022,PEAT,8)
        for z in axles_z:
            a.pin((s*.614,r,z+.234),(s*.675,y-.244,z-.281),.053,DULL,9)
        for z in [front+1.532,rear-.576]:
            a.box((s*.684,y-.388,z),(.336,.143,.112),PEAT)
            a.pin((s*.681,r+.1,z),(s*.681,y-.278,z),.045,PIN,10)
    hood(a,y-.066,r,axles_z[-2]-r*1.17,axles_z[-1]+r*1.14,half,w+.146,c)
    tail(a,width-.046,y-.427,rear-.062,c)


def lights(a,x,y,z,w,h,n,s,c):
    # A pair of plated reflectors behind the guard, the smaller amber
    # marker and individual metal flutes still catch light with lamps off.
    a.box((x,y,z),(w+.082,h+.091,.125),c*.671,.023)
    a.box((x,y,z-.055),(w+.012,h+.034,.058),PITCH,.011)
    for j in range(n):
        light = x+((j+.5)/n-.5)*w
        a.box((light,y,z-.087),(.936*w/n,h,.056),PIN,.011,style=PRISM)
        a.box((light,y,z-.113),(.861*w/n,h*.889,.025),IVORY*.766,style=PRISM)
        for i in [-1,0,1]:
            a.box((light+i*w*.221/n,y,z-.128),(.012,h*.81,.009),CHROME*.878,style=PRISM)
    for q in [-1.,1.]:
        a.pin((x-w*.56,y+h*.639*q,z-.139),(x+w*.56,y+h*.639*q,z-.139),.011,DULL)
    for f in np.linspace(-.528,.528,6):
        cable(a,[(x+f*w,y-h*.79,z-.06),(x+f*w,y-h*.644,z-.153),
                 (x+f*w,y+h*.644,z-.153),(x+f*w,y+h*.79,z-.056)],.007,c*.66,6)
    xx = x+s*(w*.5+.159)
    a.box((xx,y,z-.039),(.164,h*.833,.104),DARK,.011)
    a.box((xx,y,z-.096),(.139,h*.659,.031),AMBER,style=PRISM)
    a.box((xx,y+.007,z-.115),(.134,.026,.011),AMBER*1.537,style=PRISM)


def insignia(a,s,y,z,size):
    # Painted star and small yellow bars applied over the digital pattern.
    for i,(radius,tint) in enumerate([(1.,rgb("f7c049")),(.849,rgb("bf2b20"))]):
        p = np.array([(1.489+i*.002)*s,y,z])
        th = np.arange(10)*pi/5.
        r = radius*size*np.tile([1.,.404],5)
        verts = p+np.c_[np.zeros(10),r*np.cos(th),r*np.sin(th)]
        a.mode = FIXED
        for j in range(10):
            a.face([p,verts[j-1],verts[j]][::s],tint)
    for i in [-1,1]:
        a.box((1.495*s,y,z+.036*i),(.004,.014,.044),rgb("efb039"),style=FIXED)
        a.box((1.495*s,y-.017,z+.041*i),(.004,.041,.009),rgb("efb039"),style=FIXED)


def wide_nose(m):
    a,c = m.base,m.c
    cab(m,-6.029,-3.373,1.484,1.462,2.226,3.136,.19,1.191,split=True,extra=True)
    blades(m.trim,2.226,-6.037,.19,1.357,scale=1.304)
    mirrors(m,1.453,2.682,-5.711,.234,False)
    a.box((0,1.185,-5.441),(2.636,.253,1.246),c,.074)
    a.box((0,.968,-5.284),(2.019,.071,1.725),c*.74,basis=spin('x',.253))
    for j in range(6):
        z = -5.052-j*.157
        for i in range(12):
            x = (i-5.5)*.157
            a.box((x,.869+j*.041,z),(.083,.028,.114),PITCH,basis=spin('x',.253))
    # Open V grille visible through a folded guard with vertical ribs.
    a.box((0,1.824,-6.052),(1.16,.498,.074),DARK,.043)
    for s in [-1,1]:
        for j in range(6):
            a.box((.27*s,1.652+.065*j,-6.098),(.571,.031,.07),c*.738,
                  basis=spin('z',s*.144),style=FIXED)
        for j in range(2):
            a.box((s*.685,1.698+j*.259,-6.117),(.168,.041,.193),c*.791)
        x = s*1.48
        ladder(a,x,1.441,-5.278,.888,2,c)
        for y in [1.477,1.099]:
            a.box((1.414*s,y,-5.247),(.272,.046,1.067),c,.011)
        a.box((x,.938,-5.279),(.042,.372,.041),c)
        a.box((1.424*s,1.506,-5.244),(.159,.091,1.033),c)
        # The bottom step tapers up into the leading tyre cutout.
        a.box((s*1.366,1.307,-5.279),(.156,.119,1.109),c*.7)
        a.box((s*1.414,1.492,-4.723),(.245,.349,.349),c,.067,spin('x',-.49))
        a.box((s*.811,1.318,-6.161),(1.421,.328,.239),c,.045)
        a.box((s*.795,1.153,-6.173),(1.489,.051,.297),c*.83)
        a.box((s*.242,1.318,-6.286),(.241,.293,.033),c*.877)
        for j in range(3):
            stud(a,(.228*s,1.224+.086*j,-6.306),(0.,0.,-.022),.017,DULL)
        lights(a,s*1.032,1.331,-6.296,.384,.166,3,-s,c*.747)
        a.pin((s*1.341,1.337,-6.281),(s*1.341,1.337,-6.338),.075,PEAT,18)
        a.pin((s*1.341,1.337,-6.33),(s*1.341,1.337,-6.349),.058,c*.878,18)
        a.box((s*1.404,1.666,-5.965),(.135,.245,.111),DULL,.016,spin('y',s*-.8))
        a.box((s*1.44,1.695,-6.018),(.146,.117,.024),AMBER,basis=spin('y',s*-.71),style=PRISM)
        a.box((s*1.44,1.595,-6.018),(.146,.056,.024),PIN,basis=spin('y',s*-.71),style=PRISM)
        insignia(a,s,1.928,-5.361,.25)
        # Discrete pale metal window latches over the black seals.
        for z in [-5.343,-4.186]:
            a.box((s*1.504,2.293,z),(.042,.056,.123),PIN)
            a.box((s*1.493,2.253,z),(.057,.121,.074),PEAT)
        a.box((s*1.382,2.917,-4.125),(.051,.037,1.048),BOOT)
    for y in [1.574,2.087]:
        a.pin((-.921,y,-6.243),(.921,y,-6.243),.03,c*1.029,10,COAT)
    for x in np.linspace(-.826,.826,7):
        a.pin((x,1.572,-6.24),(x,2.093,-6.24),.021,c,8,COAT)
    grab(a,(.0,1.14,-6.114),(.18,0.,0.),(0.,-.054,-.207),c*.78,.034)
    # Ribbed cap and intake mesh over the windscreen.
    a.box((0.,3.368,-4.967),(1.409,.245,1.017),c,.041)
    a.box((0.,3.396,-5.474),(1.32,.184,.062),BOOT,.014,spin('x',.571))
    for j in range(17):
        a.box(((j-8)*.075,3.393,-5.522),(.024,.186,.033),DULL,basis=spin('x',.571))
    for j in range(4):
        a.box(((j-1.5)*.43,3.391,-5.537),(.042,.221,.072),c,basis=spin('x',.571))
    for s in [-1,1]:
        x = s*.993
        a.box((x,3.347,-5.36),(.272,.155,.424),c*.913,.025)
        a.pin((x,3.378,-5.37),(x,3.556,-5.37),.091,LENS*2.32,16,PRISM)
        for j in range(4):
            theta = j*pi/4.
            offset = np.array([.109*np.cos(theta),0.,.109*np.sin(theta)])
            at = np.array([x,3.416,-5.37])
            cable(a,[at-offset,at-offset+[0,.121,0],at-offset*.736+[0,.163,0],
                     at+[0,.184,0],at+offset*.736+[0,.163,0],at+offset+[0,.121,0],at+offset],.006,PIN,6)
    for z in [-4.321,-4.062,-3.771]:
        a.box((0,3.284,z),(2.474,.031,.087),c*.939)


def crew_box(m):
    a,c = m.base,m.c
    low = outline(1.416,-3.316,-1.706,.078)
    top = outline(1.277,-3.264,-1.752,.109)
    a.shell([(1.782,low),(2.506,low),(3.136,top),
             (3.193,outline(1.219,-3.206,-1.811,.097))],c)
    for s in [-1.,1.]:
        x = s*1.424
        a.box((x,2.188,-2.515),(.059,.583,1.377),c*.854,.014)
        a.box((x+s*.026,2.188,-2.515),(.044,.534,1.317),c)
        for j in range(2):
            a.pin((x+s*.054,1.947,-2.975+j*.701),(x+s*.054,1.946,-2.819+j*.701),.022,PIN*.53)
        a.box((1.344*s,2.831,-2.493),(.081,.516,.688),c*.779,.023,spin('z',.21*s))
        a.box((1.389*s,2.834,-2.493),(.042,.457,.61),BOOT,.014,spin('z',.21*s))
        a.box((1.411*s,2.837,-2.493),(.018,.414,.561),LENS*1.42,basis=spin('z',.21*s),style=PRISM)
        grab(a,(s*1.387,2.716,-1.916),(.0,.373,.0),(.086*s,0.,0.),DULL,.019)
        grab(a,(s*1.412,2.373,-2.765),(.0,.0,.216),(.08*s,0.,0.),c*.69,.019)
        ladder(a,s*1.478,1.737,-2.447,.37,3,c)
        for j in range(4):
            a.box((s*1.438,2.142+j*.047,-2.284),(.051,.028,.382),c*.768)
        a.pin((s*1.065,3.174,-2.437),(s*1.065,3.314,-2.437),.08,c,10)
    a.box((0,3.228,-2.37),(.916,.078,.838),c*.959,.034)
    for j in range(7):
        a.box((0,3.276,-2.707+j*.104),(.768,.026,.039),c*.73)
    for x in [-1.,1.]:
        grab(a,(x,3.19,-2.912),(.208,0.,0.),(0.,.083,.0),PIN*.62,.013)


def wide_rack(m):
    c,u,b = m.c,m.upper,m.rack
    ring(m.base,(0,1.771,2.54),1.107,c*.676,.106)
    ring(u,(0,1.946,2.54),1.04,PEAT,.074)
    u.box((0,1.962,2.713),(1.668,.142,4.398),c,.061)
    u.box((0,2.077,2.587),(1.115,.147,2.869),c*.823,.034)
    for s in [-1.,1.]:
        x = s*.624
        u.box((x,2.206,2.69),(.232,.386,3.18),c*.91,.024)
        for z in [1.465,2.918,3.765]:
            u.box((x+s*.117,2.209,z),(.036,.204,.478),c*.784)
            a = s*.771
            for j in [-1,1]:
                stud(u,(a,2.22,z+.183*j),(s*.039,0,0),.028)
        u.box((s*.738,2.146,4.717),(.168,.377,.476),c*.939)
        u.pin((s*.613,2.207,4.818),(s*.921,2.207,4.818),.157,c*.777,20)
        stud(u,(s*.901,2.207,4.818),(s*.059,0.,0.),.101,PIN*.6)
        b.box((s*.65,2.397,2.059),(.199,.201,6.376),c*.848,.041)
        b.box((s*.453,2.653,1.833),(.082,.582,5.157),c*.92)
        b.box((s*.793,2.434,2.04),(1.057,.081,6.272),c)
        for z in [-.806,1.118,2.969,4.433]:
            b.box((s*.759,2.394,z),(1.07,.12,.108),c*.858,.018)
        b.box((s*.771,2.811,4.592),(1.063,1.004,.286),c*.682,.024)
    for j,(y,line) in enumerate([(2.682,[1.5,2.5]),(3.107,[1.5,2.5]),(3.532,[.5,1.5])]):
        for s in [-1,1]:
            for column,i in enumerate(line):
                x = i*.43*s
                tone = c*(.766+.027*j+.043*s+.041*i)
                barrel(b,x,y,.208,-1.471,5.671,tone,24,port=4*j+(2 if s>0 else 0)+column,
                       covered=True,style=FIXED)
                for z in [-.616,1.197,2.116,4.016,5.536]:
                    band(b,x,y,z,.208,.073,tone*1.025,24)
                if i>2.:
                    for z in [.442,2.668,3.668]:
                        band(b,x,y,z,.208,.115,c*1.12)
    # Distributed stiffeners under the top row. The sky remains visible
    # in the central slot when looking along the two lower banks.
    for z in [-.46,.993,3.128,4.94]:
        b.box((0,3.287,z),(1.237,.09,.146),c*.89)
        for s in [-1.,1.]:
            b.box((s*.868,3.37,z),(.064,.508,.096),c)
            b.box((s*1.309,2.913,z),(.053,.989,.127),c*.92)
            b.box((s*1.125,3.366,z),(.418,.067,.13),c)
            for i in range(3):
                stud(b,(s*1.344,2.611+.303*i,z),(s*.024,0.,0.),.022,DULL)
        b.box((0.,3.745,z),(1.752,.033,.117),c*.886)
        b.box((0.,2.376,z),(2.643,.081,.114),c)
    for s in [-1.,1.]:
        b.box((s*.751,2.352,5.384),(1.231,.094,.732),c)
        for i in range(8):
            x = s*(.137+.165*i)
            b.pin((x,2.411,5.68),(x,2.767,5.882),.016,c,7)
        b.pin((s*.118,2.767,5.882),(s*1.338,2.767,5.882),.024,c)
        b.pin((s*.118,2.431,5.712),(s*1.338,2.431,5.712),.024,c)
        cable(b,[(s*1.229,2.361,4.648),(s*1.269,2.317,4.779),
                 (s*1.269,2.235,5.132),(s*1.146,2.301,5.374),
                 (s*1.081,2.418,5.336)],.026,BOOT)


def china():
    m = Carrier(141,"777e49")
    a,c = m.base,m.c
    wide_nose(m)
    deck(m,1.214,.513,.69,[-3.441,-1.477,2.252,4.207],-3.373,5.488,1.768,1.442)
    a.box((0.,1.354,-4.524),(1.381,.384,2.413),PEAT,.041)
    for s in [-1.,1.]:
        a.box((s*.578,.998,-3.627),(.267,.363,3.244),c*.756)
        a.box((s*1.209,1.478,-3.512),(.553,.072,2.089),c*.787)
        a.box((s*1.212,1.461,-1.367),(.658,.062,1.786),c*.777)
        a.box((s*1.212,1.082,-.443),(.621,.789,.056),BOOT,style=RUBBER)
        locker(a,s*1.019,.928,.549,.739,.846,1.326,c*.91)
        locker(a,s*1.294,1.38,1.239,.227,.341,.399,c*.828,False)
        for z in [.129,.978]:
            a.box((s*1.432,.921,z),(.041,.841,.077),DULL)
        a.pin((s*1.023,.565,3.228),(s*1.023,1.53,3.228),.141,c*.691,12)
        a.pin((s*1.023,.503,3.228),(s*1.023,.629,3.228),.247,PEAT,14)
        for z in [-.11,.915,1.596,2.66]:
            grab(a,(s*1.352,1.771,z),(.0,.0,.161),(.0,.081,.0),c*.912,.018)
        for z in [3.641,4.031]:
            a.box((s*1.446,1.587,z),(.078,.201,.331),c)
        step(a,s*1.091,.724,5.374,.552,c)
    crew_box(m)
    wide_rack(m)
    return m


def high_cab(m):
    a = m.base
    green = m.c
    m.c = c = rgb("dcdeda")
    cab(m,-4.809,-2.443,1.237,1.209,2.093,3.031,.117,1.518,split=False,extra=False)
    mirrors(m,1.223,2.563,-4.577,.203)
    blades(m.trim,2.093,-4.817,.117,1.098,scale=1.324)
    # The brow, caps, wind guides and unpainted grille interrupt a single
    # warm white finish. Leave the broad centre pane clear of a pillar.
    a.box((0.,3.048,-4.698),(2.164,.064,.116),BOOT,.025)
    a.box((0.,3.117,-4.633),(2.209,.072,.156),c*.993,.029)
    for j in range(6):
        a.box(((j-2.5)*.337,3.178,-3.428),(.083,.026,1.347),c*.88)
    a.box((0.,3.174,-4.149),(.733,.052,.492),c*.779)
    a.box((0.,3.207,-4.136),(.649,.043,.43),c*.981)
    a.box((0.,1.549,-4.84),(2.447,.576,.157),BOOT,.067,style=RUBBER)
    a.box((0.,1.52,-4.875),(2.321,.478,.103),PITCH,.049,style=RUBBER)
    a.box((0.,1.805,-4.916),(2.29,.032,.023),PEAT)
    for j in range(9):
        y = 1.301+.055*j
        a.box((0.,y,-4.927),(2.238-.031*abs(j-4),.023,.029),PEAT,style=FIXED)
    for x in np.linspace(-.967,.967,19):
        a.box((x,1.523,-4.929),(.012,.425,.019),BOOT)
    a.box((0.,1.539,-4.967),(2.192,.056,.084),DARK)
    for x in [-.377,.377]:
        a.box((x,1.521,-4.956),(.057,.448,.024),BOOT)
    a.box((0.,1.992,-4.819),(2.124,.022,.022),c*1.091)
    # Three-spoke trim on the civilian cab in the photograph.
    aperture(a,(0,1.548,-5.006),.202,[(.0,1.,PIN),(.021,1.,CHROME),
                                      (.028,.966,IVORY),(.027,.887,CHROME),(.0,.887,PIN)],
             (0.,0.,-1.),36,FIXED)
    for j in range(3):
        rot = spin('z',j*tau/3)
        loc = rot@np.array([0,.089,.0])+[0.,1.548,-5.026]
        a.box(loc,(.024,.195,.036),CHROME,basis=rot,style=FIXED)
    a.pin((0,1.548,-5.006),(0,1.548,-5.051),.029,IVORY,12)
    a.pin((0,1.905,-4.826),(0,1.905,-4.842),.053,BOOT,20)
    a.pin((0,1.905,-4.84),(0,1.905,-4.849),.038,PIN,20)
    a.box((0.,.845,-4.793),(2.413,.432,.226),BOOT,.044)
    a.box((0.,.651,-4.805),(2.187,.093,.269),PEAT,.027)
    a.box((0.,.988,-4.871),(2.312,.069,.193),DARK)
    a.box((0.,.793,-4.52),(1.569,.529,.413),PEAT)
    for j in [0,1]:
        a.box((0.,.751+.139*j,-4.904),(1.019,.083,.142),PITCH,.024)
    a.box((.0,.617,-4.875),(.447,.139,.073),DULL,.019)
    for s in [-1.,1.]:
        for k in range(3):
            a.box((s*(.046+.053*k),.618,-4.916),(.023,.067,.014),PIN)
        a.box((s*.846,.852,-4.856),(.573,.279,.283),BOOT,.033)
        lights(a,s*.846,.853,-4.98,.267,.141,2,s,DULL*.61)
        grab(a,(s*.326,.74,-4.958),(.227,.0,.0),(.0,-.088,-.104),PIN*.857,.027)
        a.pin((s*.503,.769,-4.91),(s*.503,.769,-4.988),.046,PEAT,10)
        x = s*1.221
        a.box((x,1.549,-4.513),(.088,.57,.628),BOOT,.034,style=RUBBER)
        a.box((x,1.78,-3.604),(.062,.116,1.397),PEAT)
        a.box((x,1.78,-2.764),(.057,.121,.254),BOOT)
        a.box((s*1.242,1.902,-3.545),(.031,.168,.267),BOOT)
        a.box((s*1.262,1.922,-3.545),(.019,.032,.198),DULL)
        # Dark rubber wheel arch with a narrow rolled return on the lip.
        path = [(s*1.188,1.193,-3.806),(s*1.188,1.256,-3.573),
                (s*1.188,1.315,-3.296),(s*1.188,1.36,-2.935),
                (s*1.188,1.317,-2.602),(s*1.188,1.163,-2.286),
                (s*1.188,.997,-2.218)]
        cable(a,path,.089,BOOT,12)
        cable(a,np.array(path)+[.081*s,.027,.0],.018,PEAT,8)
        a.box((s*1.021,.68,-2.219),(.486,.847,.046),DARK,style=RUBBER)
        for j in range(3):
            y = .534+.262*j
            a.box((s*1.062,y,-4.179),(.337,.046,.728),PIN*.723)
            for z in np.linspace(-4.51,-3.838,9):
                a.box((s*1.066,y+.023,z),(.254,.013,.028),DARK)
        a.box((s*1.03,.827,-4.582),(.298,.697,.124),PEAT,.046)
        a.box((s*1.052,.8,-3.808),(.221,.763,.062),DULL)
        a.box((s*1.13,2.558,-4.668),(.086,.965,.085),BOOT,basis=spin('x',.117))
        a.box((s*1.075,3.114,-4.727),(.146,.048,.068),AMBER,style=PRISM)
        # Quarter panel in the pressed steel behind the side window.
        for j in range(4):
            a.box((s*1.224,2.459+.068*j,-2.822),(.038,.027,.536),c*.843)
        a.box((s*1.251,2.399,-2.853),(.042,.447,.531),c*.887,.014)
        a.box((s*1.274,2.413,-2.853),(.021,.382,.484),c*.932)
        for j in range(5):
            a.box((s*1.288,2.324+.046*j,-2.838),(.013,.02,.385),c*.747)
        a.pin((s*1.253,1.277,-3.274),(s*1.253,2.862,-3.274),.012,PEAT,8)
        grab(a,(s*1.247,1.759,-2.584),(.0,.782,.0),(.058*s,.0,.0),DULL,.018)
        for y in [1.591,2.916]:
            stud(a,(s*1.255,y,-2.595),(s*.025,0.,0.),.016)
    m.c = green


def four(m):
    c,u,b = m.c,m.upper,m.rack
    ring(m.base,(0,1.486,2.182),.952,c*.678,.085)
    ring(u,(0,1.616,1.791),.872,BOOT,.077)
    ring(u,(0,1.707,1.791),.89,c*.872,.106)
    u.box((0,1.853,1.985),(1.492,.164,4.338),c*.906,.048)
    for s in [-1.,1.]:
        u.box((s*.635,1.932,2.399),(.154,.224,3.402),c*.951)
        u.pin((s*.667,2.052,3.98),(s*.867,2.052,3.98),.153,DULL,18)
        u.box((s*.729,2.014,3.924),(.171,.249,.374),c,.024)
        stud(u,(s*.866,2.052,3.98),(s*.057,0.,0.),.092,PIN*.596)
        b.box((s*.562,2.086,1.37),(.123,.198,5.192),c*.86)
        b.box((s*.562,2.147,1.37),(.216,.038,5.271),c)
        for j in range(2):
            x = s*(.303+.54*j)
            tone = c*(.859+.079*j+.056*s)
            barrel(b,x,2.554,.252,-1.564,4.317,tone,32,port=j+(2 if s>0 else 0),style=FIXED)
            for z in [-1.352,-.056,.186,1.625,3.44,4.024]:
                band(b,x,2.554,z,.252,.089,c*.861,28)
            for z in [-1.497,2.977]:
                band(b,x,2.554,z,.252,.06,c*1.22,28)
            for z in [-1.197,.834,2.665]:
                b.box((x,2.255,z),(.349,.163,.14),c*.944,.023)
                stud(b,(x+s*.15,2.277,z),(s*.058,.0,.0),.03)
        for z in [-1.081,.841,2.682,4.102]:
            b.box((.568*s,2.14,z),(1.141,.088,.151),c)
            b.box((1.118*s,2.364,z),(.067,.452,.127),c)
            b.box((1.151*s,2.509,z),(.05,.173,.086),DULL)
            stud(b,(1.181*s,2.529,z),(s*.028,0.,0.),.024)
        # Individual metal hoods over the two pairs at the back.
        b.box((s*.567,2.856,4.084),(1.107,.056,.545),c*.861,.012)
        for x in [.022,1.137]:
            b.box((s*x,2.559,4.078),(.041,.641,.557),c*.873)
        b.box((s*.562,2.236,4.131),(1.096,.047,.421),c)
        grab(b,(s*.562,2.863,4.14),(.245,.0,.0),(.0,.054,.0),DULL,.019)
        cable(b,[(s*.512,2.171,4.213),(s*.576,2.065,4.283),
                 (s*.838,2.095,4.317),(s*.816,2.22,4.236)],.019,BOOT)
        for x in [.156,.416,.706,.951]:
            stud(b,(x*s,2.137,4.177),(.0,.0,.024),.019,PIN*.732)


def iran():
    m = Carrier(143,"6d7153")
    high_cab(m)
    a,c = m.base,m.c
    deck(m,.993,.398,.553,[-2.901,1.903,3.303],-2.401,4.525,1.491,1.169)
    a.box((0.,1.036,-3.511),(1.531,.271,2.366),PEAT)
    hood(a,1.177,.553,-3.578,-2.349,.98,.421,DULL)
    for s in [-1.,1.]:
        a.box((s*.485,.886,-2.706),(.19,.316,2.443),DULL)
        locker(a,s*.923,.853,-.291,.498,.754,1.331,c*.883)
        locker(a,s*.837,1.929,-1.884,.617,.881,.938,c*.866)
        a.box((s*1.142,1.965,-1.914),(.047,.767,.767),c)
        for z in [-1.257,-.782,.498]:
            a.box((s*1.156,.84,z),(.054,.711,.073),DULL)
        for z in [-1.19,.512]:
            a.box((s*.999,.662,z),(.227,.323,.417),DULL)
        for z in [.254,.993,1.852,2.669,3.568]:
            grab(a,(s*1.119,1.486,z),(.0,.0,.206),(.0,.066,.0),c*.911,.017)
        for j in range(6):
            a.box((s*1.199,1.391,.063+.753*j),(.019,.075,.394),IVORY*.717,style=FIXED)
            a.box((s*1.199,1.391,.41+.753*j),(.019,.072,.251),RED_OXIDE,style=FIXED)
        # Sloped rear corner, strut covers and folded end plate.
        a.box((s*.814,.899,4.452),(.726,.25,.338),c*.84,.018,spin('z',-.72*s))
        a.pin((s*.94,.529,4.266),(s*.94,1.264,4.266),.078,PIN*.612,12)
        a.pin((s*.94,.501,4.266),(s*.94,.563,4.266),.153,c*.881,16)
        a.box((s*1.117,.954,4.229),(.087,.554,.336),c*.759,.03)
        for j in range(3):
            stud(a,(s*1.161,.742+.163*j,4.187),(s*.023,0.,0.),.024)
        ladder(a,s*1.175,1.523,.76,.347,3,c)
    a.box((0.,1.838,-2.116),(.91,.668,.517),PEAT)
    a.pin((-.951,1.099,-1.929),(-.951,2.981,-1.929),.086,BOOT,14)
    a.pin((-.951,1.959,-1.929),(-.951,2.664,-1.929),.121,PIN*.7,18)
    for j in range(9):
        a.pin((-.951,2.001+.075*j,-1.929),(-.951,2.029+.075*j,-1.929),.124,PEAT,14)
    cable(a,[(-.951,2.894,-1.929),(-.951,3.031,-1.899),(-.951,3.074,-1.794)],.086,BOOT,14)
    for j in range(7):
        a.box((.0,1.784+.077*j,-1.844),(.518,.041,.044),DULL)
    for s in [-1.,1.]:
        a.pin((s*.352,1.68,-1.824),(s*.352,2.832,-1.824),.034,BOOT)
        grab(a,(s*.372,2.701,-1.824),(.0,.198,.0),(.0,.0,.117),DULL,.018)
    four(m)
    m.move_bed(.391)
    return m
