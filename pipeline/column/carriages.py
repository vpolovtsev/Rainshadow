"""[FICTIONAL] Vehicle art, decorative exterior fittings and wheel positions.
The table matches the field rigs in code/column.gd. Negative Z is forward.
"""
from math import pi, sin, cos

import numpy as np
from manifold3d import CrossSection

from armour import star, hatch
from column import groups
from foundry import (DULL, BOOT, DARK, WEB, PIN, LENS, AMBER, RED,
                     COAT, FIXED, CASTING, PRISM, RUBBER, spin, rgb)
from running import stock
from steelparts import cable, grab, grille, lid, ring
from trunnions import solid, eyelet, POSES

# Half gauge, radius, wheel stations, height of upper deck, rear bulkhead.
CARRIAGES = {
    '30': (1.42, .313, [-1.96,-1.15,-.34,.47,1.28,2.09], 1.669, 3.176),
    '31': (1.36, .345, [-2.02,-1.17,-.33,.48,1.26,2.04], 1.588, 3.242),
    '32': (1.32, .32, [-2.19,-1.23,-.21,.65,1.38,2.14], 1.435, 3.353),
    '33': (1.38, .378, [-2.097,-1.222,-.352,.516,1.384,2.252], 1.604, 3.279)
}


def side(art, x, w, yz, c, mode=COAT):
    # Close the side and the thin returns even on a reentrant shape.
    profile = np.array(yz)
    form = CrossSection([profile]).extrude(w)
    axes = np.array([[0.,0.,1.],[1.,0.,0.],[0.,1.,0.]])
    solid(art, form, (x-w*.5,.0,.0), axes, c, mode)


def bolts(art, a, b, norm, n, c, radius=.014, seat=False):
    axis = np.array(norm)*radius
    for p in np.linspace(a,b,n):
        if seat:
            art.pin(p-axis*.198,p+axis*.35,radius*1.49,c*.737,10)
        art.pin(p,p+axis*1.019,radius,c,6)


def base(t):
    tag, steel, s, c = t.key, t.hull, t.panels, t.coat
    x, radius, wheels, h, rear = CARRIAGES[tag]
    turn = POSES[tag][0]
    w = x-.311
    if tag=='32':
        # Keep LM3D's lower body and front tooling at their original height.
        p = stock('msta')[-1]
        index, lo, hi = groups(p)
        fit = (hi[:,1]<1.569)&(lo[:,1]>.518)&(hi[:,2]<.522)
        fit[[56,61]] = False
        fit[0] = True
        fit &= ~((np.maximum(abs(lo[:,0]),abs(hi[:,0]))>1.094)&(lo[:,1]<1.073)&(hi[:,1]<1.157))
        part = p.crop(fit[index])
        assert 175 < len(part.faces) < 1800
        steel.donor(part,c)
    else:
        front = {'30': -3.206,'31':-3.222,'33':-3.326}[tag]
        lip = (1.319 if tag=='30' else 1.213)
        side(steel, .0, w*2.,
             [(.398,front+.767),(.523,front+.413),(1.149,front+.011),
              (lip,front),(h,-1.941),(h,rear-.036),(h-.079,rear),
              (.508,rear),(.396,rear-.472)], c*.683)
        side(steel, .0, 2.*(x+.263),
             [(1.126,front+.134),(lip,front),(h,-1.941),(h,rear-.071),
              (h-.053,rear-.032),(1.111,rear-.032)], c*.937)
        steel.box((.0,h-.013,.588), (2.*(x+.249),.041,rear+1.398), c, .013)
        for u in (-1,1):
            a = np.array([u*(w-.241), .753, front+.367])
            steel.box(a, (.226,.206,.372), c*.771, .041, spin('x',.313))
            eyelet(steel,a+[0.,.017,-.197],pi/2,.084,DULL)
        steel.pin((-x-.239,lip-.031,front),(x+.239,lip-.031,front),.049,c*.78,18,COAT)
        bolts(steel,(-w+.087,lip-.09,front+.011),(w-.087,lip-.09,front+.011),
              (0.,0.,-1.),15,c*.87,.016)

    # The dark returns and short suspension arms remain visible through
    # the wheels. Road wheels and every shoe are separate moving meshes.
    for sig in (-1.,1.):
        off = sig*(w-.015)
        b = np.array([sig,0.,0.])
        steel.box((off,.719,.144),(.071,.642,5.562),BOOT,.034,style=RUBBER)
        for j,z in enumerate(wheels):
            v = np.array([off,.71,z-.241])
            q = np.array([sig*(x-.221),radius+.066,z])
            steel.pin(v-.038*b,v+.093*b,.121,c*.48,16)
            steel.pin(v+b*.065,q,.074,BOOT,10)
            steel.pin(q-b*.044,q+b*.089,.089,c*.61,14)
            if tag in ('30','31') and j not in (0,len(wheels)-1):
                a = np.array([sig*(x-.294),.766,z-.336])
                steel.pin(a,a+b*.437,.095,DARK,14)
                steel.pin(a+b*.403,a+b*.451,.074,c*.53,12)
        f = rear-.06
        # Split trailing rubber flap with a narrow reinforcing rail.
        origin = np.array([sig*x,1.095,f])
        r = spin('x',-.36)
        s.box(origin+r@[.0,-.117,.0],(.544,.259,.03),BOOT,.009,r,RUBBER)
        s.box(origin+(.0,.0,.028),(.556,.05,.046),c*.681,.007)
        bolts(s,origin+[-.212,.0,.037],origin+[.212,.0,.037],(0.,0.,1.),5,DULL,.013)
    ring(steel,[.0,h-.027,turn],1.203,c*.613,.039)
    ring(steel,[.0,h+.018,turn],1.139,BOOT,.088)
    ring(t.upper,[.0,h+.084,turn],1.126,c*.497,.083)


def lamp(a, at, radius, tint, c, rear=False):
    p = np.array(at)
    v = np.array([.0,.0,1. if rear else -1.])
    for d0,d1,r,tone,mode in ((-.083,-.023,1.198,c,CASTING),
                               (-.027,.003,1.043,BOOT,RUBBER),
                               (.0,.008,.911,tint,PRISM),
                               (.008,.013,.71,tint*1.38,PRISM)):
        a.pin(p+v*d0,p+v*d1,radius*r,tone,20,mode)
    for j in range(-3,4):
        x = j*radius*.171
        h = (.798*radius*.798*radius-x*x)**.5
        a.pin(p+v*.014+[x,-h,0.],p+v*.014+[x,h,.0],.002,tint*1.641,4,PRISM)


def lights(t, spot, lens):
    c, a = t.coat, t.hull
    x,h,z = spot
    for sig in (-1.,1.):
        p = np.array([sig*x,h,z])
        a.box(p+[.0,-.052,.154],(.553,.174,.258),c*.7,.031)
        a.box(p+[.0,.0,.086],(.495,.226,.121),BOOT,.042)
        for j in (-1,1):
            tint = lens if sig*j>0 else rgb('93928a')
            lamp(a,p+[j*.111,.0,.0],.092 if t.key=='31' else .079,tint,c)
        if t.key=='30':
            for i in (-1,0,1):
                lamp(a,p+[-sig*.115+i*.055,.037,-.02],.023,rgb('73736d'),c)
        for v in (-.184,-.083):
            cable(a, p+np.array([[-.277,-.145,.136],[-.277,-.11,v],[-.273,.074,v],
                                  [-.221,.149,v],[.211,.149,v],[.273,.062,v],
                                  [.277,-.107,v],[.277,-.145,.136]]),.014,c*.91)
        for j in (-1,1):
            a.box(p+[j*.271,-.023,.0],(.029,.252,.332),c,.008)
        a.box(p+[.0,.143,.008],(.514,.019,.354),c,.004)
        grab(a,p+[.0,.126,.119],(.263,.0,.0),(.0,.071,.0),DULL,.012)


def rear_door(t, w, x=.0):
    a, c = t.hull, t.coat
    _,_,_,h,z = CARRIAGES[t.key]
    pt = np.array([x,.5*(h+.461),z])
    height = h-.585
    a.box(pt, (2.187,h-.504,.107),c,.024)
    a.box(pt+[.0,.0,.068],(w+.063,height+.043,.045),BOOT,.011)
    a.box(pt+[.0,.0,.12],(w,height,.103),c*.957,.024)
    a.box(pt+[.0,.299,.208],(.577,.166,.101),c*.79,.02)
    for y in (-.282,.29):
        for sig in (-1.,1.):
            p = pt+[sig*w*.503,y,.169]
            a.box(p,(.258,.118,.051),c*.88,.008)
            a.pin(p+[.0,-.082,.021],p+[.0,.085,.021],.047,c*.799,14)
            bolts(a,p+[-.101,.0,.014],p+[.106,.0,.014],(0.,0.,1.),3,DULL,.022)
    a.pin(pt+[.0,.0,.158],pt+[.0,.0,.256],.046,DULL,14)
    a.pin(pt+[.0,.0,.238],pt+[.269,-.152,.246],.019,c*.676,10)
    a.pin(pt+[.269,-.152,.242],pt+[.432,-.246,.246],.027,BOOT,10,RUBBER)
    grab(a,pt+[.15,-.311,.164],(.214,.0,.0),(.0,.0,.083),DULL,.017)
    for s in (-1,1):
        q = np.array([s*1.394,h-.291,z])
        a.box(q+[.0,.0,-.038],(.551,.482,.124),c,.022)
        lamp(a,q+[s*.118,.072,.098],.086,RED,c,True)
        lamp(a,q+[s*.118,-.117,.096],.053,AMBER,c,True)
        eyelet(a,q+[-s*.133,.1,.043],.0,.07,c*.831)
        bolts(a,q+[-.229,-.196,.024],q+[.229,-.196,.024],(0.,0.,1.),6,DULL)


def running_panels(t):
    # Different side silhouettes, return lips, service lids and tool hooks.
    tag, c = t.key, t.coat
    a = t.hull
    s = t.panels
    gauge, _, _, h, rear = CARRIAGES[tag]
    bend = {'30':-1.941,'31':-1.941,'32':-1.689,'33':-1.941}[tag]
    for sig in (-1.,1.):
        n = np.array([sig,.0,.0])
        x = sig*(gauge+.285)
        if tag=='30':
            # Broad side plates and the cut back below the front lamp.
            shape = [(1.312,-3.056),(1.644,-1.933),(1.652,3.127),
                     (1.127,3.127),(1.074,2.385),(1.062,-1.761),
                     (1.214,-2.204),(1.219,-3.069)]
            side(a,x,.051,shape,c*.98)
            side(s,x*.996,.033,[(1.258,-3.144),(1.226,-2.155),(1.077,-1.73),
                                  (.921,-2.91),(.947,-3.114)],DULL,RUBBER)
            for z in (-1.735,-.765,.823,1.972,2.993):
                bolts(a,(x,1.142,z),(x,1.564,z),n,4,c*.72,.032,True)
            for shift in (-.65,2.432):
                a.box((x,1.425,shift),(.073,.53,.014),c*.812,.007)
            bolts(a,(x+sig*.024,h-.102,-1.694),(x+sig*.024,h-.096,2.975),n,21,c*.881,.017)
            bolts(a,(x+sig*.024,1.128,-1.692),(x+sig*.024,1.128,2.276),n,19,c*.837,.015)
            for z in (-1.77,2.889):
                eyelet(a,[x-sig*.197,1.711,z],.0,.087,c*.917)
            # Recessed exhaust opening behind the grille.
            if sig>0:
                a.box((x+sig*.047,1.422,-1.18),(.167,.454,1.009),c,.038)
                a.box((x+sig*.132,1.445,-1.18),(.023,.357,.931),DARK,.01)
                for j in range(9):
                    a.box((x+sig*.149,1.285+j*.04,-1.18),(.056,.018,.944),
                          c*(.433+.287*j/8.),.006,spin('z',.246))
        if tag=='31':
            side(a,x,.05,[(1.169,-3.189),(1.596,bend),(1.596,3.122),
                         (1.126,3.189),(1.104,-1.823),(.746,-2.171),
                         (.693,-2.693),(.758,-3.191)],c)
            s.box((x,1.167,-2.713),(.071,.107,1.019),c,.007)
            # Steel lip under a rectangular opening on the mudguard.
            a.box((x+sig*.038,.953,-2.707),(.018,.191,.227),BOOT,.006,style=RUBBER)
            a.box((x+sig*.057,.841,-2.707),(.073,.024,.272),c,.007)
            for z in (-2.375,-1.844,-1.53,.168,1.019,1.888,2.868):
                s.box((x,1.357,z),(.068,.444,.017),c*.822,.002)
                bolts(s,(x+sig*.028,1.224,z),(x+sig*.028,1.538,z),n,3,c*.772,.013)
            star(a, np.array([x+sig*.027,1.357,-.739]), n, .189)
            for z in (-1.384,-.165,1.819,2.948):
                grab(s,(x,1.463,z),(.0,.0,.173),(sig*.046,.0,.0),c*.72,.012)
            a.box((sig*1.381,.952,-3.217),(.571,.421,.052),c*.861,.009,spin('x',.084))
        if tag=='32':
            # Long applique run with sagging rubber returns, six end plates.
            for j in range(6):
                z = -2.453+j*.952
                p = np.array([sig*1.676,1.034,z])
                r = spin('x',.018*cos(j*4.+sig))
                s.box(p,(.069,.537,.948),c*(.91+.092*sin(1.277*j)),.036,r)
                s.box(p+[.0,-.274,.0],(.043,.094,.942),BOOT,.012,r,RUBBER)
                s.box(p+[.0,.269,.0],(.093,.046,.938),c,.01,r)
                for k in (-1.,1.):
                    b = p+[sig*.039,.03,k*.358]
                    s.box(b,(.019,.451,.038),c*.852,.008,r)
                    s.pin(b+n*.009,b+n*.035,.017,DULL,6)
                    grab(s,b+[.0,.206,.0],(.0,.0,.168),(sig*.023,.063,.0),DULL,.01)
            eyelet(a,[sig*.948,1.357,-2.204],pi/2,.071,c)
            # Rounded leading fender with strengthening beads.
            for m in range(6):
                r = spin('x', -m*.191)
                anchor = np.array([sig*1.342,.997,-2.842])
                s.box(anchor+r@[.0,.273,.0],(.643,.033,.082),c,.004,r)
                for u in (-.173,.173):
                    s.box(anchor+r@[u,.294,.0],(.025,.027,.091),c,.006,r)
        if tag=='33':
            # Exposed wheel spokes below a short, stepped skirt.
            x = sig*1.658
            for j in range(5):
                z = -2.074+j*1.146
                m = np.array([x,.999,z])
                s.box(m,(.091,.576,1.139),c*(.911+.11*cos(j*2.4)),.023)
                s.box(m+[sig*.047,.267,.0],(.025,.036,1.132),c*.819,.004)
                bolts(s,m+(.048*sig,.177,-.476),m+(.048*sig,.177,.476),n,5,c*.688,.013)
                if j>0:
                    grab(s,m+[.0,.25,.0],(.0,.0,.189),(sig*.079,.015,.0),DULL,.011)
            side(s,x,.09,[(1.245,2.815),(1.253,3.026),(1.151,3.19),
                           (.896,3.122),(.717,2.826)],c)
            side(s,x,.087,[(1.121,-3.31),(1.214,-2.94),(1.228,-2.661),
                            (.705,-2.665),(.786,-3.019)],c*.898)
            for j in (0,1):
                y = 1.36+j*.198
                pts = [(x+sig*.012,y,-1.452),(x+sig*.031,y-.042,-.427),
                       (x+sig*.041,y-.084,.53),(x+sig*.028,y-.07,1.532),
                       (x+sig*.03,y-.019,2.716)]
                cable(s,pts,.024,DULL)
                for z in (-1.411,.846,2.715):
                    s.box((x,y-.038,z),(.138,.087,.066),c,.014)
            s.box((x,1.513,-1.872),(.165,.524,.721),c,.031)
            s.box((x+sig*.092,1.526,-1.883),(.034,.407,.585),c*.863,.008)
            for z in (-2.061,-1.693):
                s.pin([x+sig*.105,1.381,z],[x+sig*.133,1.381,z],.013,DULL,6)
            for z in (-1.099,2.963):
                eyelet(a,[x-sig*.11,h+.022,z],pi/2,.089,c)


def deck(t):
    tag, c, a = t.key, t.coat, t.hull
    gauge, _, _, h, rear = CARRIAGES[tag]
    if tag=='32':
        # Rear engine roof and asymmetric fans. The left access lane
        # remains open for the ladder and tool rack on the turret back.
        a.box([.0,1.29,2.625],(2.186,.223,1.496),c,.031)
        for x in (-.58,.58):
            grille(a,(x,1.412,2.743),(.976,.891),c,21)
        # LM3D's return slopes in sharply below the shelf. Fit the new
        # hatch, casting and its fasteners to that plane, including the
        # raised lip in front of the row of lights and pinned hinges.
        m = spin('x',.526)
        o = np.array([.0,.808,3.344])
        a.box(o,(1.962,.772,.092),c*.814,.029,m)
        d = m[:,2]
        centre = o+m@[.103,-.023,.041]
        a.pin(centre,centre+d*.04,.186,c*.812,30,COAT)
        a.pin(centre+d*.039,centre+d*.067,.165,c*.957,30,COAT)
        for i in range(8):
            shaft = centre+m@[.156*cos(i*pi/4),.156*sin(i*pi/4),.063]
            a.pin(shaft,shaft+d*.023,.021,c*.682,6)
        for i in (-1.,1.):
            v = o+m@[i*.763,.046,.047]
            a.box(v,(.148,.349,.093),c,.019,m)
            for y in (-.126,.126):
                a.pin(v+m@[.0,y,.042],v+m@[.0,y,.065],.029,DULL,6)
            cable(a,[v+m@[.0,y,z] for y,z in ((.081,.037),(.115,.105),
                      (.079,.176),(.0,.188),(-.063,.143),(-.085,.03))],.032,c*.666)
            grab(a,o+m@[i*.522,-.302,.046],(.148,.0,.0),m@[.0,.0,.114],DULL,.021)
        a.box((.0,1.223,3.472),(1.99,.162,.323),c*.73,.024)
        a.box((.0,1.159,3.623),(1.984,.069,.082),c,.009)
        for x in (-.846,-.22,.236,.846):
            axis = np.array([x,1.204,3.649])
            a.pin(axis-[.099,.0,.0],axis+[.093,.0,.0],.036,c*.743,14)
            a.box(axis+[.0,.052,-.018],(.057,.123,.066),c,.009)
        bolts(a,(-.958,1.278,3.628),(.96,1.278,3.628),(.0,.0,1.),19,c*.773,.013)
        for j in range(4):
            a.box([.0,1.305+j*.031,3.471-.041*j],(1.912,.017,.135),
                  c*.476,.006,spin('x',.294))
        for sig in (-1.,1.):
            x = sig*1.317
            # Stiffening beads return with the rolled edge. The paired
            # rear lamps sit below a protective hood at the inner corner.
            s = t.panels
            r = spin('x',.351)
            p = np.array([x,1.321,3.235])
            s.box(p,(.614,.054,.902),c,.014,r)
            for j in (-.174,.027,.196):
                s.box(p+r@[j,.036,.0],(.035,.034,.719),c*.833,.01,r)
            s.box(p+r@[.0,-.041,.445],(.617,.132,.034),c,.013,r)
            k = np.array([sig*1.074,1.197,3.689])
            a.box(k,(.178,.142,.087),c,.013)
            a.box(k+[.0,.072,.016],(.194,.033,.162),c,.009)
            lamp(a,k+[.0,.0,.082],.043,RED,c,True)
            grab(s,(x,1.12,3.639),(.248,.0,.0),(.0,.0,.096),DULL,.017)
            bolts(s,p+r@[-.252,.026,.358],p+r@[.242,.026,.358],r[:,1],7,c*.686,.012)
        hatch(a,(.0,1.417,-1.496),.239,c,guard=3)
        for sig in (-1.,1.):
            p = np.array([sig*1.044,1.268,-2.291])
            a.box(p, (.307,.181,.321), c,.039)
            lamp(a,p+[.0,.046,-.21],.094,rgb('858579'),c)
            grab(a,p+[.0,.01,-.213],(.286,.0,.0),(.0,.194,-.011),c,.018)
        return

    front = {'30': -3.206,'31':-3.222,'33':-3.326}[tag]
    lip = 1.319 if tag=='30' else 1.213
    m = spin('x',-np.arctan2(h-lip,-1.941-front))
    p = np.array([.0, (h+lip)*.5,(-1.941+front)*.5])
    # Raised panels on the glacis and a braided cable between towing eyes.
    for sig in (-1.,1.):
        v = p+[sig*.711,.0,.0]
        a.box(v, (1.002,.031,1.135), c*.913,.013,m)
        for dx in (-.412,.412):
            b = v+m@[dx,.026,.0]
            bolts(a,b+m@[.0,.0,-.475],b+m@[.0,.0,.472],m[:,1],7,c*.803,.016)
        eyelet(a,v+m@[sig*.218,.069,.286],pi/2,.076,c)
        a.pin(v+m@[sig*.217,.064,-.482], v+m@[sig*.217,.076,.176], .034,DULL,10)
    if tag=='31':
        points = [[-1.021,h+.031,-1.575],[-1.079,h+.067,-1.984],
                  [-.964,1.466,-2.689],[-.917,1.247,-3.313],[-.798,.998,-3.272],
                  [-.443,.802,-3.109],[.063,.778,-3.071],[.541,.823,-3.114],
                  [.864,.96,-3.293],[.934,1.229,-3.314],[.955,1.511,-2.657],
                  [.984,h+.064,-1.977],[1.086,h+.033,-1.482]]
        line = np.array(points)
        cable(t.panels,line,.032,rgb('856346'),10)
        for point in line[[0,4,6,8,-1]]:
            t.panels.box(point,(.087,.089,.102),c*.84,.018)
        for j in range(5):
            a.box([.0,.912+j*.044,-3.081-j*.027], (1.118,.023,.067),c*.763,.009)
        lights(t,(1.328,1.373,-3.146),rgb('c5a149'))
        rear_door(t,1.116)
    elif tag=='30':
        lights(t,(1.353,1.442,-3.166),AMBER)
        rear_door(t,1.21,.0)
        exhaust = np.array([.691,1.66,3.172])
        a.box(exhaust,(.44,.187,.176),c,.026)
        a.pin(exhaust-[.0,.0,.321],exhaust+[.0,.0,.224],.112,c*.687,20,COAT)
        lamp(a,exhaust+[.0,.0,.249],.077,DARK,c,True)
    else:
        lights(t,(1.339,1.318,-3.204),LENS)
        rear_door(t,.978,.0)
        for sig in (-1.,1.):
            q = np.array([sig*.993,.754,3.421])
            t.panels.box(q,(.541,.834,.141),c*.77,.013,spin('x',-.063))
            for j in (-1.,1.):
                t.panels.box(q+[j*.171,.0,.083],(.057,.823,.097),c,.011)
            t.panels.box(q+[.0,-.422,.0],(.611,.057,.22),DULL,.011)

    if tag=='30':
        # Recessed parallel heat exchangers on the right, striped rub strips
        # below the raised lamp trays, a rail across the short driver's lid.
        hatch(a,(-.864,h+.019,-1.373),.362,c,-.107,5)
        lid(a,(-.781,h+.016,-.761),(.721,.251),c)
        for i in range(2):
            grille(a,(-.023+.767*i,h+.017,-1.386),(.691,.927),c,25)
        a.box((.347,h+.061,-1.416),(.021,.014,1.032),DULL,.006)
        grille(a,(.937,h+.019,-.682),(.565,.252),c,9,pi*.5)
        for i in (-1.,1.):
            q = p+[i*.71,.0,.0]
            for j in (-1.,1.):
                t.panels.box(q+m@[j*.341,.063,.0],(.068,.085,1.086),c,.009,m)
            step = np.linspace(-.432,.408,5)
            for dz in step:
                t.panels.box(q+m@[.0,.086,dz],(.723,.036,.066),c,.005,m)
                t.panels.box(q+m@[.0,.102,dz],(.569,.017,.048),DULL,.005,m,CASTING)
            q = np.array([i*.729,1.263,-3.22])
            a.box(q,(.542,.152,.048),c,.009)
            grab(t.panels,q+[.0,-.253,.146],(.345,.0,.0),(.0,.019,-.175),DULL,.021)
    elif tag=='31':
        # A wide, sloping louvred cover and a polygonal light well.
        hatch(a,(-.813,h+.018,-1.44),.319,c,.193,3)
        grille(a,(.675,h+.011,-1.453),(.916,1.237),c,25,pi*.5)
        lid(a,(.828,h+.007,-.726),(.591,.362),c,1)
        q = p+m@[.524,.022,.076]
        grille(a,q,(.858,.953),c,20,.0,-.304)
        for i in (-1.,1.):
            u = p+m@[i*.758,.051,-.38]
            t.panels.pin(u,u+m@[.0,.0,.695],.025,BOOT,10)
            grab(t.panels,u+m@[.0,.0,.681],(.189,.0,.0),(.0,.109,.0),c*.683,.024)
        for z in (-1.219,-.744):
            lid(a,(-1.291,h+.014,z),(.233,.337),c,1)
    else:
        # Exposed circular mesh screens and a narrow stowage shelf.
        hatch(a,(-.669,h+.014,-1.284),.351,c,-.041,4)
        a.box((-.791,h+.0,-.689),(.831,.056,.337),c,.017)
        from stations import circle
        for side_x in (.031,.83):
            q = np.array([side_x,h+.013,-1.491])
            a.pin(q-[.0,.041,.0],q+[.0,.044,.0],.361,c*.94,44,COAT)
            a.pin(q+[.0,.035,.0],q+[.0,.069,.0],.312,DARK,36,RUBBER)
            for i in range(-9,10):
                x = i*.031
                d = (.31**2-x*x)**.5
                a.box(q+[x,.075,.0],(.018,.029,2.*d),c*.592,.006,spin('z',.381),CASTING)
                if i%3==0:
                    a.box(q+[.0,.09,x],(2.*d,.013,.017),c*.776,.004)
            circle(a,q+[.0,.043,.0],.336,.012,18,c*.723)
        for x in (-1.357,1.327):
            a.box([x,h+.066,-1.072],(.266,.189,1.351),c,.021)
            for z in (-1.565,-1.068,-.585):
                lid(a,[x,h+.171,z],(.239,.364),c,1)
        grille(a,(.611,h+.025,-.811),(1.148,.418),c,11)
    for sig in (-1.,1.):
        x = sig*(gauge-.04)
        for z in (-.381,1.981):
            if z<.0 and tag=='33': continue
            lid(a,(x,h+.01,z),(.341,.551),c,1)
        for z in (-1.696,-.989,2.761):
            if z<.0 and tag=='33': continue
            grab(t.panels,(x,h,z),(.0,.0,.183),(.0,.109,.0),c*.789,.016)


def build(t):
    base(t)
    running_panels(t)
    deck(t)
