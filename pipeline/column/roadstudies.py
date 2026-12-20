"""[FICTIONAL] Road exhibits with donated PBR coachwork and removable assemblies.

Game art only. Local placement, suspension and animation are assigned by eye.
See reference/carriers for the artists, edits and source records.
"""
import numpy as np

from column import groups
from foundry import (BOOT, DARK, PIN, LENS, AMBER, RED, DULL, COAT, FIXED,
                     CASTING, PRISM, RUBBER, rgb, spin, merged)
from motor import (Carrier, mark_port, barrel, hood, pads, PITCH, PEAT, CHROME, IVORY, RED_OXIDE, BRASS,
                   grab, ring, cable, clasp, aperture, stud, locker, step, axles, tail)
from source import Original
from transfer import crop, simplify, sheet


def narrow_lights(m,p):
    # Cut each window all the way through the donor's violet paint.
    # Rim depth and rake differ on the left and right.
    a,c = m.base,m.c
    for lo,hi,b,t,z in [(-.737,-.282,2.579,2.888,-3.752),(.142,.771,2.505,2.945,-3.714)]:
        p = crop(p,[(lo,b,-4.08),(hi,t,-3.36)])
        def pane(x,y):
            return (x,y,z+.414*(y-2.71)-.017)
        corners = [pane(lo,b),pane(hi,b),pane(hi,t),pane(lo,t)]
        m.glass([corners[1],corners[0],corners[3],corners[2]],True)
        for j in range(4):
            q,r = corners[j-1],corners[j]
            a.pin(q,r,.0185,BOOT,9,RUBBER)
            v = np.array([0.,.004,-.023])
            a.pin(q+v,r+v,.013,c*.87,7)
    for s in (-1.,1.):
        p = crop(p,[(s*1.221-.271,2.492,-3.161),(s*1.221+.271,2.793,-2.657)])
        corner = [(s*(1.15-.252*(y-2.65)),y,z) for y,z in
                  [(2.492,-3.161),(2.492,-2.657),(2.793,-2.657),(2.793,-3.161)]]
        m.glass(corner if s<0 else [corner[1],corner[0],corner[3],corner[2]])
        for j in range(4):
            a.pin(corner[j-1],corner[j],.021,BOOT,8,RUBBER)
    return p


def _blade_section(art,tag,*args):
    start = len(art.parts)
    art.rod(*args)
    for p in art.parts[start:]:
        p.uv[:,1] = -tag


def roof_blades(t):
    # The double hinge hangs from the brow. This is a reduced, inverted
    # instance of the narrow wiper. See Blades._build and wash.gdshaderinc.
    for s in (-1.,1.):
        def pane(x,y,d):
            return (s*(.254+.493*x),2.926-.63*y,-3.764-.414*.63*y-d)
        _blade_section(t,30,pane(.78,-.018,-.081),pane(.78,-.018,.069),.02,PEAT)
        _blade_section(t,31,pane(.78,-.018,.055),pane(.485,.098,.058),.009,PIN*.85)
        _blade_section(t,32,pane(.168,.084,.035),pane(.865,.113,.035),.01,DARK)
        _blade_section(t,32,pane(.302,.095,.049),pane(.695,.111,.049),.006,PEAT)


def six(m):
    a,c = m.rack,m.c
    # A shuttered insert under the open bridge. Preserve the long gap on
    # the roof so the front cap and shoulder braces can be seen from above.
    a.box((0,2.181,1.858),(1.241,1.057,4.156),c*.67,.052)
    for s in (-1.,1.):
        z = 1.872+2.091*s
        a.box((0,2.183,z),(1.24,1.015,.071),c*.6)
        a.box((0,2.173,z+.036*s),(1.168,.877,.043),PEAT)
        for j in [-1,0,1]:
            for row,y in enumerate([1.966,2.382]):
                port = row*3+j+1
                first = len(a.styles)
                x = .38*j
                cap = (x,y,z+.052*s)
                aperture(a,cap,.184,[(0.,.98,c),(.081,1.,c*.883),(.094,.98,PIN),
                                     (.094,.909,c*1.22),(.023,.868,DARK)],(0,0,s))
                a.pin((x,y,z+s*.056),(x,y,z+s*.064),.167,PITCH*.19,24,FIXED)
                mark_port(a,first,port)
                first = len(a.styles)
                a.pin((x,y,z+s*.067),(x,y,z+s*.083),.165,c*.654 if s<0 else c*.413,24,FIXED)
                stud(a,(x,y,z+s*.082),(0,0,s*.009),.035,c*.49)
                for angle in [.0,1.0472,2.0944]:
                    a.box((x,y,z+s*.086),(.302,.007,.006),c*.87,basis=spin('z',angle))
                mark_port(a,first,port,7)
        for i in range(5):
            for j in [-1.,1.]:
                stud(a,(.258*(i-2),2.187+j*.468,z+.034*s),(0,0,s*.014),.019,PIN*.57)
    for s in (-1.,1.):
        a.box((.629*s,2.15,1.817),(.043,.967,4.21),c*.74)
        for x in [.234,.475]:
            a.box((s*x,2.746,1.83),(.065,.085,4.05),c*.91)
        # Narrow rails on the bridge and rows of fasteners on the flanks.
        for j in range(11):
            z = .53+j*.284
            a.box((s*.741,3.032,z),(.023,.131,.054),c*.79)
            stud(a,(s*.638,3.147,z),(0,.014,0),.016,PIN*.86)
        for j in range(3):
            z = .875+j*.968
            for t in [-1.,1.]:
                a.box((s*1.302,2.702,z+t*.256),(.088,.095,.144),c*.86)
                stud(a,(s*1.341,2.705,z+t*.256),(s*.021,0.,0.),.026)
            grab(a,(s*1.311,2.14,z),(.0,.0,.226),(.064*s,.0,.0),DULL,.016)
        for j in range(21):
            z = .322+j*.159
            a.box((s*1.257,2.926,z),(.019,.02,.053),c*1.31)
        a.box((s*1.254,2.93,1.923),(.043,.046,3.438),c)


def nato():
    m = Carrier(140,"777858")
    v = Original('8946d769d')
    v.transform(np.eye(3),[0,.05039,-.07235],(39.6,43.,42.))
    a,c = m.base,m.c
    cab = narrow_lights(m,simplify(v.panels[12],27900))
    roof_blades(m.trim)
    sheet(m.out,v,[cab],"paintHood",(1.13,1.274,1.025))
    sheet(m.out,v,[simplify(v.panels[5],13600)],"paintFrame",(1.23,.784,.495))
    small = v.panels[11]
    groups_at,lo,hi = groups(small)
    small = small.crop(groups_at!=6)  # Old fixed fitting under the rotating pack.
    sheet(m.out,v,[simplify(small,3360)],"paintLocker")
    # Select the exterior skin only. The display base, stored objects,
    # static running gear and narrow bottom rails are left out.
    pod = merged(v.panels[1:4])
    sections,lo,hi = groups(pod)
    pod = simplify(pod.crop(hi[sections,1]>1.8),46320)
    pod.material = v.panels[1].material
    # Bring the side skirts in without narrowing the centre opening.
    x = pod.position[:,0]
    edge = np.abs(x)>.73
    x[edge] = np.sign(x[edge])*(.73+.74*(np.abs(x[edge])-.73))
    pod.position += [0.,.162,.123]
    sheet(m.out,v,[pod],"paintBonnetTube",(1.11,1.259,1.096))
    six(m)
    ring(a,(0,1.348,2.044),.872,c*.61,.082)
    u = m.upper
    ring(u,(0,1.45,2.044),.814,PEAT,.072)
    u.box((0,1.499,1.792),(1.56,.13,3.661),c*.87,.04)
    axles(a,.967,[-2.353,.893,1.975],.534,1.087,c)
    tail(a,1.192,.993,3.331,c)
    for s in (-1.,1.):
        u.box((s*.67,1.555,1.854),(.118,.174,3.712),c)
        u.pin((s*.451,1.739,3.663),(s*.91,1.739,3.663),.122,c*.83,20)
        u.box((s*.784,1.608,3.659),(.135,.281,.269),c,.017)
        stud(u,(s*.911,1.738,3.663),(s*.033,0,0),.061,c*1.4)
        # Black wheel arches and mud flaps above the articulated tyres.
        a.box((s*.98,1.231,1.48),(.594,.062,2.762),PEAT,style=RUBBER)
        a.box((s*.98,.747,2.816),(.532,.946,.061),BOOT,basis=spin('x',-.053),style=RUBBER)
        a.box((s*.98,.989,2.867),(.55,.06,.04),PIN*.59)
        step(a,1.261*s,.711,-2.989,.484,c)
        step(a,1.16*s,.436,-2.989,.429,c)
        a.box((s*.986,1.235,-2.354),(.521,.076,1.244),c*.51)
        x = 1.296*s
        # Long mirror arms and tarnished housings just outside the doors.
        for y in [2.351,2.825]:
            cable(a,[(x*.913,y,-3.215),(x*1.096,y+.069,-3.25),
                     (x*1.162,y+.014,-3.393)],.017,PEAT)
        a.pin((x*1.162,2.353,-3.393),(x*1.162,2.85,-3.393),.018,PEAT)
        for y,h in [(2.666,.301),(2.434,.141)]:
            a.box((1.512*s,y,-3.386),(.169,h,.088),BOOT,.025,spin('y',-.23*s))
            a.box((1.502*s,y,-3.347),(.142,h-.02,.02),LENS*1.56,
                  basis=spin('y',-.23*s),style=PRISM)
    # Recessed front lights, perforated nose plate and folded tow channel.
    a.box((0,.909,-3.702),(2.239,.328,.275),c*.72,.037)
    a.box((0,1.067,-3.746),(2.258,.056,.211),c*.92,.014)
    a.box((0,.619,-3.592),(1.581,.404,.078),PEAT,basis=spin('x',-.433))
    a.box((0,.901,-3.857),(.7,.172,.061),BOOT)
    for j in range(9):
        a.box((.073*(j-4),.91,-3.899),(.047,.056,.031),IVORY*.714,style=PRISM)
    for j in range(3):
        a.box((0,.85+j*.068,-3.913),(.686,.01,.014),PEAT)
    a.box((0,1.649,-3.842),(.978,.617,.14),c*.759,.023,spin('x',-.213))
    for s in (-1.,1.):
        for j in range(3):
            for i in range(8):
                y = 1.512+.057*j
                z = -3.919-.213*(y-1.649)
                a.box((s*(.059+.048*i),y,z),(.04,.023,.022),BOOT)
        x = s*.463
        a.box((x,.938,-3.864),(.201,.274,.14),c*1.01,.026)
        for i in [-1.,1.]:
            stud(a,(x+.059*i,1.025,-3.943),(.0,.0,-.016),.017)
        grab(a,(x,.9,-3.931),(.14,0.,0.),(0.,-.056,-.118),DULL*1.41,.027)
        for x,r,col in [(.742,.103,IVORY),(.962,.071,AMBER)]:
            aperture(a,(x*s,.924,-3.83),r,[(0.,1.26,c),(.042,1.32,c*.87),(.051,1.239,c*1.217),
                        (.051,1.083,PIN),(.044,1.,BOOT)],(0,0,-1))
            a.pin((x*s,.924,-3.823),(x*s,.924,-3.884),r,col*.866,20,PRISM)
            for u in [-.51,-.206,.125,.397]:
                a.box((x*s+u*r,.924,-3.887),(.006,r*1.431,.004),col,style=PRISM)
        for j in range(2):
            stud(a,(s*.596,.884+j*.119,-3.841),(.0,.0,-.015),.013)
        # Internal lockers have a rolled lip and independently shaded door.
        x = s*(1.29 if s<0 else 1.17)
        a.box((x,1.568,-1.049),(.071,.597,.876),c*.638,.023)
        a.box((x+s*.044,1.571,-1.049),(.043,.53,.835),c*.88)
        for z in [-1.327,-.775]:
            clasp(a,x+s*.067,1.715,z,c,s)
        if s<0:
            for j in range(8):
                a.box((x-.074,1.37+j*.042,-1.046),(.031,.021,.425),PEAT)
    # Brush out the bright cap on the passenger side and give the exposed
    # pipe a folded guard, hoops and a perforated exhaust cover.
    a.pin((1.025,1.644,-1.777),(1.23,1.644,-1.777),.221,c*.78,22)
    a.pin((1.223,1.644,-1.777),(1.247,1.644,-1.777),.163,c*1.17,22)
    for j in range(7):
        a.box((1.249,1.57+j*.025,-1.78),(.008,.011,.225),PEAT)
    a.pin((1.094,1.755,-1.857),(1.094,2.883,-1.857),.096,PEAT,14)
    for y in [1.941,2.097,2.528,2.821]:
        a.pin((1.094,y,-1.857),(1.094,y+.048,-1.857),.117,PIN*.53,14)
    for j in range(16):
        a.pin((1.094,2.12+.025*j,-1.857),(1.094,2.132+.025*j,-1.857),.108,DULL*1.41,14)
    return m


def blades(art,y,z,tilt,width,rake=0.,scale=1.):
    for sign in (-1.,1.):
        def point(x,h,d):
            return (sign*x*width,y+h*scale,z+h*scale*tilt+rake*x-d)
        _blade_section(art,30,point(.78,-.018,-.012),point(.78,-.018,.069),.029,PEAT)
        _blade_section(art,31,point(.78,-.018,.055),point(.485,.098,.058),.012,PIN)
        _blade_section(art,32,point(.168,.084,.035),point(.865,.113,.035),.014,BOOT)
        _blade_section(art,32,point(.302,.095,.049),point(.695,.111,.049),.009,PEAT)


def front_trim(a,c):
    # Chipped hood seam, the tall grille slots, and a lip either side of
    # the wing. Keep the underlying broken-up camouflage and oxidised steel.
    for j in range(8):
        x = (j-3.5)*.131
        z = -4.108+.091*abs(x)
        a.box((x,1.592,z),(.078,.514,.045),BOOT,.019,spin('x',-.072),FIXED)
        a.box((x,1.593,z-.026),(.059,.485,.012),PITCH,style=FIXED)
        a.box((x-.039,1.611,z-.016),(.013,.448,.018),c*.838,basis=spin('x',-.047))
        for y in (1.451,1.512,1.573,1.634,1.695):
            a.box((x,y,z-.035),(.064,.009,.01),PEAT,style=FIXED)
    a.box((0,1.976,-4.063),(.254,.061,.041),DULL)
    for i in range(4):
        a.box((.054*(i-1.5),1.979,-4.086),(.038,.037,.011),PIN)
    a.box((0,1.111,-4.244),(.416,.103,.016),BOOT)
    for i,n in enumerate((1,2,4,3,5,3)):
        x = .056*(i-2.5)
        for d in range(n):
            a.box((x+d*.007,1.108,-4.256),(.004,.069-.007*d,.007),IVORY*.7)
    for s in (-1.,1.):
        y,z = 1.444,-3.951
        x = .852*s
        a.pin((x,y,z+.097),(x,y,z-.029),.139,c*.688,24)
        aperture(a,(x,y,z-.029),.114,[(.0,1.2,c),(.018,1.22,PIN),(.023,1.026,c),(.0,.93,BOOT)],
                 (0.,0.,-1.),24)
        a.pin((x,y,z-.028),(x,y,z-.051),.108,IVORY*.58,24,PRISM)
        for j in range(7):
            a.box((x+.023*(j-3),y,z-.054),(.008,.184-abs(j-3)*.013,.006),CHROME,style=PRISM)
        a.pin((s*1.035,1.593,-3.913),(s*1.035,1.593,-3.981),.062,AMBER,14,PRISM)
        a.box((s*.953,1.736,-3.724),(.691,.031,.557),c*.912)
        # Rails around each headlamp, bent into the dark bumper channel.
        cable(a,[(s*.662,1.233,-4.195),(s*.662,1.624,-4.113),
                 (s*.683,1.666,-4.106),(s*1.127,1.666,-4.106),
                 (s*1.157,1.637,-4.114),(s*1.157,1.258,-4.198)],.016,PEAT)
        for j in range(3):
            a.pin((s*.663,1.331+j*.105,-4.177+.019*j),
                  (s*1.159,1.331+j*.105,-4.177+.019*j),.0097,PEAT)
        for x in [.7,1.164]:
            stud(a,(s*x,1.115,-4.231),(0.,0.,-.023),.031,PIN*.841)
        for j in range(7):
            z = -3.684+j*.153
            a.box((s*.719,1.875,z),(.087,.157,.031),BOOT,basis=spin('x',-.139))
            a.box((s*.771,1.875,z-.025),(.014,.158,.016),c*.81,basis=spin('x',-.139))
        for y in (1.726,2.139):
            a.pin((s*1.104,y,-2.068),(s*1.123,y+.092,-2.055),.021,c,8)
        grab(a,(s*1.121,2.107,-1.396),(0.,0.,.161),(s*.056,.0,.0),DULL,.018)
        a.box((s*1.198,1.135,-1.485),(.255,.036,.82),c)
        for j in range(11):
            a.box((s*1.2,1.162,-1.82+j*.067),(.207,.02,.038),DULL)
        step(a,s*1.131,.829,-1.5,.637,c)
        a.pin((s*1.29,1.711,-3.86),(s*1.29,1.711,-2.235),.016,c*1.4)
        a.box((s*1.083,2.909,-1.548),(.029,.04,1.124),DULL)
        a.box((s*1.532,2.562,-2.148),(.167,.412,.075),BOOT,.022)
        a.box((s*1.532,2.562,-2.102),(.136,.363,.019),LENS*1.54,style=PRISM)
    # Upright intake and the dark, rolled edge of its mushroom cover.
    a.pin((1.068,1.79,-2.301),(1.068,2.487,-2.301),.091,c*.715,20)
    a.pin((1.068,2.471,-2.301),(1.068,2.549,-2.301),.122,BOOT,20)
    a.pin((1.068,2.541,-2.301),(1.068,2.578,-2.301),.144,PEAT,22)


def grate(m):
    c,u,b = m.c,m.upper,m.rack
    ring(m.base,(0,1.552,2.41),.896,c*.85,.072)
    ring(u,(0,1.629,2.06),.793,PEAT,.116)
    u.box((0,1.788,1.848),(1.539,.173,2.466),c*.93,.043)
    for s in [-1.,1.]:
        x = s*.759
        u.box((x,1.793,2.201),(.152,.197,2.641),c*.77)
        u.box((s*.827,1.809,3.441),(.109,.316,.372),c,.028)
        u.pin((s*.724,1.899,3.495),(s*.963,1.899,3.495),.132,c*.833,16)
        stud(u,(s*.96,1.899,3.495),(s*.024,0.,0.),.067)
        u.box((s*.727,1.794,.469),(.13,.244,.842),c)
        b.box((s*.716,2.004,1.88),(.157,.173,3.609),c*.95)
        b.box((s*.848,2.011,1.88),(.111,.099,3.278),c)
    for j in range(4):
        for i in range(10):
            x,y = (i-4.5)*.183,2.179+j*.182
            tint = c*(.801+.138*np.sin((j*3+i*32)*4.75))
            barrel(b,x,y,.087,-.439,3.853,tint,14,port=j*10+i)
    # Pressed bands cast shadows across all four rows. The spacing
    # and deliberately uneven row shades break up the long top surface.
    for j,z in enumerate([.077,1.849,3.425]):
        for s in [-1.,1.]:
            b.box((s*.932,2.406,z),(.043,.911,.086),c*1.082)
            b.box((s*.952,2.093,z),(.097,.149,.127),c*.88,.013)
            for y in [2.156,2.398,2.705]:
                stud(b,(s*.948,y,z),(s*.026,0,0),.023,DULL)
        b.box((0,2.837,z),(1.929,.044,.09),c*1.117)
        b.box((0,2.064,z),(1.924,.129,.167),c*.87)
        for x in [-.877,-.548,.548,.877]:
            stud(b,(x,2.858,z),(0.,.018,.0),.018,DULL)
    for s in (-1.,1.):
        x = s*.964
        b.box((x,2.418,3.376),(.112,.353,.534),c*.834,.016)
        b.box((x+s*.061,2.422,3.376),(.033,.314,.479),c)
        for j in range(3):
            b.box((x+s*.081,2.429,3.217+.125*j),(.018,.189,.057),PIN*.73)
        grab(b,(x,2.514,.738),(0.,0.,.361),(.061*s,0.,0.),c,.019)
        cable(b,[(x,2.452,3.641),(x,2.478,3.774),(x,2.163,3.783),
                 (x,2.117,3.521),(x,2.099,3.192)],.018,BOOT)
        b.box((x,2.411,.749),(.092,.189,.594),c*.776,.02)


def russia():
    m = Carrier(142,"656747")
    a,c = m.base,m.c
    v = Original('0a358a81e')
    v.transform(np.diag([-1.,1.,-1.]),[0.,0.,0.],1.105)
    p = v.panels[3]
    groups_at,lo,hi = groups(p)
    # Keep the original underframe, cab, spare carrier and wings. Seats,
    # dashboard, instruments and handwheel must move with the game driver.
    inside = (lo[:,2]>-2.195)&(hi[:,2]<-.92)&(lo[:,0]>-.986)&(hi[:,0]<.986)
    inside &= (hi[:,1]<2.71)&(lo[:,1]>1.29)
    sheet(m.out,v,[p.crop(~inside[groups_at])],"paintBonnet",(1.036,1.052,.94),False)
    m.imported_glass(v.panels[5])
    blades(m.trim,2.36,-2.246,.255,.901,.061,.94)
    front_trim(a,c)
    pads(a,-.005,1.969,-.568,.635,PEAT*1.66)
    hood(a,1.528,.676,.498,3.584,1.114,.594,c)
    tail(a,1.187,1.183,4.091,c)
    a.box((0,1.417,1.983),(1.741,.171,4.179),c*.777,.027)
    a.box((0,1.515,1.983),(1.869,.072,4.256),c,.021)
    for s in (-1.,1.):
        x = s*1.14
        a.box((s*.649,1.295,2.132),(.238,.187,3.811),c*.713)
        for z in [.452,1.013,1.891,2.793,3.552]:
            a.box((.893*s,1.451,z),(.073,.239,.071),c*.808)
            stud(a,(.931*s,1.453,z),(s*.022,0.,0.),.023)
        locker(a,x,1.269,.014,.464,.627,.742,c)
        locker(a,.967*s,1.809,-.286,.519,.528,.789,c*.888)
        for z in [-.553,-.097]:
            a.pin((x,1.568,z),(x,1.617,z),.035,PIN)
        a.pin((x,.915,-.198),(x,.915,.256),.052,PEAT)
        for z in [1.248,2.862]:
            a.box((s*.69,.877,z),(.13,.159,1.007),PEAT)
            for h in [.947,1.01,1.072]:
                a.box((s*.677,h,z),(.188,.042,1.),DULL)
        # Rear step, light guards and a pair of hooked towbars.
        a.box((s*.968,.954,4.158),(.414,.05,.165),DULL)
        for j in range(3):
            a.pin((s*(.793+j*.124),1.093,4.306),(s*(.793+j*.124),1.288,4.306),.01,PEAT)
        a.pin((s*1.101,.892,3.658),(s*1.101,.892,4.178),.044,c)
        grab(a,(s*.923,1.439,3.93),(.284,.0,.0),(.0,.114,.0),c,.024)
    grate(m)
    m.move_bed(.35)
    return m
