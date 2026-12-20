"""[FICTIONAL] Four self-propelled gun models for Rainshadow.

Study sources and credits in reference/fleet. The five moving assemblies
share one rest pose for paint, close-up damage, picking and breakup.
"""
from math import pi
import numpy as np

from armour import whip, hatch
from carriages import bolts
from column import body, groups
from drape import roll, satchel
from foundry import (Body, Skin, BOOT, DARK, DULL, PIN, WEB, LENS, FIXED,
                     CASTING, COAT, PRISM, RUBBER, rgb, spin)
from source import Original
from stations import finish, circle, sight
from steelparts import cable, grab, grille, lid, ring, eye
from trunnions import eyelet
import carriages
import trunnions


def slab(w, front, tail, point, cut, chamfer=.112):
    # Wide cut on the front pair of cheeks, short finishing bevel behind.
    return [(point,front),(-point,front),(-w,front+cut),(-w,tail-chamfer),
            (-w+chamfer,tail),(w-chamfer,tail),(w,tail-chamfer),(w,front+cut)]


def door(a, x, y, z, width, height, c, slope=0., clasp=True):
    sign = 1. if x>0. else -1.
    r = spin('z',slope*sign)
    p = np.array([x,y,z])
    n = r[:,0]*sign
    a.box(p,(.048,height+.033,width+.033),c*.67,.013,r)
    a.box(p+n*.032,(.047,height,width),c*.815,.014,r)
    a.box(p+n*.049,(.043,height-.056,width-.054),c,.015,r)
    for u in (-1.,1.):
        q = p+r@[sign*.08,height*.284*u,width*.396]
        a.box(q,(.026,.114,width*.246),c*.84,.007,r)
        a.pin(q-.076*r[:,1],q+.077*r[:,1],.027,c*.664,12)
        bolts(a,q-.046*r[:,1],q+.041*r[:,1],n,2,DULL,.014)
        if clasp:
            q = p+r@[sign*.076,height*.397*u,-width*.374]
            a.box(q,(.037,.073,.127),c*.65,.01,r)
            a.pin(q,q+n*.034,.021,PIN,8)
    q = p+r@[sign*.065,.0,-width*.311]
    grab(a,q,.213*r[:,1],n*.077,c*.621,.014)
    for u in (-.393,.393):
        bolts(a,p+r@[sign*.067,height*u,-.227*width],p+r@[sign*.067,height*u,.331*width],
              n,4,c*.819,.011)


def optic(a, p, h, c, wide=.13):
    p = np.array(p)
    a.pin(p-[.0,.056,.0],p+[.0,.076,.0],wide*1.298,c,24,COAT)
    a.pin(p+[.0,.065,.0],p+[.0,h,.0],wide,BOOT,24,RUBBER)
    a.pin(p+[.0,.093,.0],p+[.0,h-.024,.0],wide*1.03,c,24,COAT)
    circle(a,p+[.0,.072,.0],wide*1.152,.009,10,DULL)
    sight(a,p+[.0,h+.071,.0],wide*1.99,.183,c,rgb('3d2e23'),-.216)


def rooftop(t, at, turn):
    p = np.array(at)
    q = t.key
    a, c = t.upper, t.coat
    source = {'30':'kumar','31':'nth','32':'oak'}[q]
    # Recondition the mount and keep the real silhouette from the donor
    # across the texture seams. Remove the original floor and supports.
    model = body('22') if q=='32' else Original(source)
    r = spin('y',turn)
    colours = {}
    for i,piece in enumerate(model.panels):
        if q=='30':
            if (np.min(piece.position[:,1])<=.09 or np.max(piece.position[:,1])<=.169
                    or i in range(187,194)): continue
            transform = r@spin('x',.097)@spin('y',-pi/2)
            piece.position = (piece.position-[.547,.256,.0])@transform.T*.936+p+[.0,.373,-.079]
            piece.normal = piece.normal@transform.T
            finish(a,model,piece,colours,rgb('434240'))
        elif q=='31':
            m = r@spin('x',.036)
            piece.position = piece.position@m.T+p+[.0,.182,.0]
            piece.normal = piece.normal@m.T
            a.donor(piece,[DULL,c*.579,WEB][i],CASTING if i==0 else FIXED)
        else:
            g,lo,hi = groups(piece)
            x,y,z = ((lo+hi)*.5).T
            mask = (x>.176)&(z<.679)&(y>2.297)&(lo[:,1]>2.113)&(hi[:,1]<3.33)
            if not mask.any(): continue
            piece = piece.crop(mask[g])
            transform = r@spin('x',.043)
            piece.position = (piece.position-[.557,2.344,.187])@transform.T+p+[.0,.274,.0]
            piece.normal = piece.normal@transform.T
            a.donor(piece,DULL if i in (0,2,18,21,22) else c*.69,CASTING)
    # Low welded pintle with an annular guard.
    a.pin(p-[.0,.06,.0], p+[.0,.128,.0],.138,c,20,COAT)
    a.pin(p+[.0,.122,.0],p+[.0,.184,.0],.117,BOOT,20,RUBBER)
    circle(a,p+[.0,.124,.0],.112,.011,12,c)
    a.box(p+[.0,.195,.0],(.293,.052,.218),c,.013,r)
    for s in (-1.,1.):
        a.box(p+r@[s*.118,.252,.0],(.035,.191,.185),c*.831,.009,r)
        b = p+r@[s*.139,.298,.0]
        a.pin(b,b+s*r[:,0]*.031,.051,DULL,14)
    if q=='30':
        # Slotted end of the bracket by the box and a loose conduit.
        v = p+r@[.218,.268,-.036]
        a.box(v,(.184,.291,.345),c*.482,.013,r)
        lid(a,v+[.0,.138,.0],(.206,.341),c*.76,1,turn)
        cable(a,p+np.array([[-.066,.21,-.07],[-.134,.19,-.047],
                            [-.151,.105,.089],[-.067,.083,.163],[.0,.149,.133]])@r.T,
              .012,DARK)


def paladin(t):
    a, c = t.upper, t.coat
    art, cloth = t.trim, t.cloth
    bottom = slab(1.459,-.561,2.829,.507,.501)
    top = slab(1.423,-.359,2.789,.481,.533)
    a.shell([(1.783,bottom),(1.832,bottom),(2.621,top),
             (2.662,slab(1.395,-.328,2.77,.469,.533))],c)
    # Separate shoulders above the access panels. The rear housing projects
    # beyond the hull and leaves a slot of daylight visible below it.
    a.shell([(2.593,slab(1.331,.951,2.712,1.249,.073)),
             (2.75,slab(1.294,1.119,2.663,1.249,.064)),
             (2.793,slab(1.259,1.154,2.622,1.211,.046))],c*.953)
    a.box((.0,2.305,3.177),(2.697,.892,.914),c*.919,.033)
    a.box((.0,2.315,3.649),(2.612,.799,.072),c,.014)
    for y in (1.997,2.642):
        bolts(a,(-1.229,y,3.685),(1.237,y,3.685),(.0,.0,1.),13,c*.814,.021,True)
    for side in (-1.,1.):
        n = np.array([side,.0,.0])
        door(a,1.437*side,2.215,1.632,.729,.779,c,.039)
        if side<0:
            door(a,1.442*side,2.194,.53,.451,.552,c,.045,False)
        for y in (1.881,2.559):
            bolts(a,(side*1.448,y,.229),(side*1.448,y,2.633),n,16,c*.736,.014)
        for z in (.347,.986,2.282,2.603):
            grab(a,[side*1.433,2.621,z],(.0,.0,.149),(.0,.076,.0),c*.81)
        # The blunt square tail box has dark vents on the sides.
        for row in range(2):
            p = np.array([side*1.396,2.118+row*.333,3.219])
            a.box(p,(.133,.263,.357),c*.944,.018)
            a.box(p+n*.061,(.043,.051,.219),c*.714,.01)
            for u in (-1.,1.):
                for z in (2.807,2.974,3.48,3.577):
                    v = np.array([side*1.346,p[1]+u*.081,z])
                    a.pin(v,v+n*.013,.015,DARK,10,RUBBER)
        # Cast ribs over paired eyes, dark respirator sockets.
        p = np.array([side*1.073,2.191,-.149])
        m = spin('y',-.515*side)@spin('x',.141)
        a.box(p,(.663,.792,.106),c*.929,.036,m)
        b = p+m@[.0,-.053,-.04]
        a.pin(b,b-m[:,2]*.147,.157,c*.773,22,COAT)
        a.pin(b-m[:,2]*.129,b-m[:,2]*.159,.121,DULL,20)
        a.pin(b-m[:,2]*.149,b-m[:,2]*.172,.088,BOOT,18,RUBBER)
        eyelet(a,p+m@[.053,.394,-.066],-.515*side,.079,c)
        bolts(a,p+m@[-.228,-.26,-.059],p+m@[-.228,.28,-.059],-m[:,2],5,DULL)
        for j in range(3):
            a.box([side*1.445,1.913+.146*j,.265],(.048,.021,.169),c*.671,.004)
        whip(a,[side*1.138,2.727,3.373],2.052 if side<0 else .719,c,.113)
        grab(a,[side*.938,2.626,3.668],(.198,.0,.0),(.0,.0,.095),c,.016)
        if side>0:
            # Side rail, spare sections and two strapped water cans.
            for j in range(4):
                p = np.array([1.517,2.044+j*.081,.721])
                art.rod(p-[.0,.0,.437],p+[.0,.0,.492],.037,DULL,12)
            for z in (.427,1.059):
                art.case((1.544,2.199,z),(.113,.462,.047),c,.009)
            for z in (2.254,2.629):
                art.luggage((1.559,2.189,z),(.215,.417,.328),rgb('80694d'))
                grab(a,[1.552,2.394,z],(.0,.0,.211),(.0,.087,.0),DULL,.016)
        else:
            satchel(art,cloth,(-1.532,2.141,2.383),(.542,.373,.221),rgb('736449'),pi/2,-.084)
    # Field stowage is hung on the lip of the square housing. Leave
    # the recessed fasteners visible behind the narrow weather cover.
    roll(art,cloth,(-.325,2.841,3.547),1.511,.141,rgb('736042'),-.036)
    for x in (-.788,.132):
        grab(a,[x,2.693,3.581],(.106,.0,.0),(.0,.121,.0),DULL,.016)
        cable(a,[[x,2.746,3.349],[x,2.941,3.467],[x,2.966,3.566],
                 [x,2.893,3.674],[x,2.727,3.711],[x,2.634,3.684]],.013,WEB)
    satchel(art,cloth,(-.987,2.297,3.779),(.509,.452,.233),rgb('826d4c'),.016,.083)
    p = np.array([.779,2.293,3.713])
    a.box(p,(.683,.241,.069),c*.736,.009)
    for j in range(6):
        a.box(p+[.0,-.089+.036*j,.044],(.614,.021,.034),c*.556,.004,spin('x',.425))
    grab(a,[.013,2.224,3.682],(.293,.0,.0),(.0,.0,.088),DULL,.021)
    # Roof instruments and the low, asymmetrical covered relay.
    hatch(a,(.704,2.697,.691),.352,c,-.241,4)
    rooftop(t,(.663,2.715,.309),.176)
    optic(a,(-.904,2.657,.459),.268,c,.152)
    lid(a,(-.204,2.821,1.708),(1.411,.719),c,4)
    a.shell([(2.697,slab(.499,2.795,3.412,.451,.056,.036)),
             (2.965,slab(.411,2.951,3.382,.382,.04,.036))],c*.959)
    for x in (-.844,.844):
        grille(a,(x,2.779,2.392),(.563,.378),c,11)
    satchel(art,cloth,(-.98,2.856,1.467),(.523,.221,.363),rgb('77624a'),.083,-.034)
    for j in range(4):
        v = np.array([-.192,2.779,1.437+j*.181])
        art.rod(v-[.263,.0,.0],v+[.296,.0,.0],.022,BOOT)
    cable(a,[[.213,2.67,-.302],[.233,2.711,.162],[.309,2.72,.524],
             [.426,2.739,.884],[.391,2.831,1.226],[.609,2.881,1.382]],.017,BOOT)


def plz(t):
    a, c, art = t.upper, t.coat, t.trim
    lower = slab(1.388,-.524,2.944,.484,.591)
    middle = slab(1.539,-.704,2.946,.507,.653)
    roof = slab(1.316,-.512,2.814,.504,.71,.206)
    a.shell([(1.715,lower),(2.281,middle),(2.973,roof),
             (3.008,slab(1.288,-.457,2.776,.48,.731,.196))],c)
    # Recess at the front and the articulated double side shroud.
    for s in (-1.,1.):
        n = np.array([s,.0,.0])
        block = np.array([s*.51,2.377,-.442])
        a.box(block,(.329,1.02,.584),c,.061,spin('x',.056))
        a.pin(block-[.0,.111,.0],block-[.0,.111,.301],.264,c*.869,26,COAT)
        shaft = t.carrier
        q = np.array([s*.241,2.414,-.747])
        m = spin('x',.033)
        shaft.pin(q,q+m@[.0,.0,-.97],.097,c,24,COAT)
        shaft.box(q+m@[.0,-.237,-.415],(.201,.323,1.018),c,.048,m)
        for z in (-.797,-.303):
            shaft.box(q+m@[.0,-.234,z],(.226,.36,.065),c*.864,.031,m)
        # Four distinct sealed tubes, recessed viewing apertures and clips.
        r = spin('y',-s*.541)@spin('x',.447)
        p = np.array([s*1.079,2.681,-.336])
        a.box(p,(.593,.282,.156),c*.901,.024,r)
        for i in range(4):
            u = p+r@[(i-1.5)*.147,.047*(i%2),-.063]
            a.pin(u,u-r[:,2]*.242,.059,c*.683,16,COAT)
            a.pin(u-r[:,2]*.209,u-r[:,2]*.27,.063,DULL,16)
            a.pin(u-r[:,2]*.269,u-r[:,2]*.279,.051,BOOT,12)
            cable(a, [u-r[:,2]*.217, u-r[:,2]*.071-[.0,.131,.0],
                       u-[.0,.124,.0]],.009,BOOT,6)
        q = p+r@[-s*.447,.0,.0]
        eye(a,q,.116,.127,c,-s*.541)
        for z in (.319,.764):
            b = np.array([s*1.414,2.749,z])
            r = spin('z',s*.307)
            a.box(b,(.107,.158,.193),c,.016,r)
            a.box(b+n*.054,(.022,.107,.141),LENS,.01,r,PRISM)
            a.box(b+r@[s*.038,.089,.0],(.193,.026,.217),c,.006,r)
        # A hinged door crosses the chine on a flat inner surround.
        a.box((s*1.438,2.269,.874),(.237,.868,.861),c,.055)
        door(a,1.541*s,2.238,.845,.69,.726,c)
        for z in (.316,1.403,2.558):
            grab(a,(1.504*s,2.304,z),(.0,.267,.0),(s*.119,.0,.0),c*.63,.014)
        for z in (.237,1.618,2.566):
            eyelet(a,[s*1.221,3.04,z],pi/2,.061,c)
        for j in range(3):
            a.box((s*1.429,2.061,1.564+j*.482),(.092,.322,.471),c*.92,.017,spin('z',-.246*s))
        # Offset shallow rack with a painted bar behind the four long rods.
        art.case([s*1.457,2.45,2.073],(.153,.473,1.169),c,.029,spin('z',s*.177))
        for j in range(4):
            b = np.array([s*1.544,2.339+j*.077,2.084])
            art.rod(b-[.0,.0,.556],b+[.0,.0,.566],.038,BOOT,12)
        for z in (1.53,2.626):
            art.case([s*1.564,2.461,z],(.131,.417,.086),c*.937,.01)
        for j in range(16):
            v = [s*1.567,2.175,1.536+j*.071]
            art.case(v,(.066,.058,.07),rgb('ac3429' if j%2 else 'e2dec2'),.003)
        for z in (.225,2.411):
            grab(a,(s*1.153,3.004,z),(.0,.0,.24),(.0,.062,.0),c*.882,.014)
        # Rear panels, upper grille and folding steps.
        u = np.array([s*.641,2.207,2.954])
        a.box(u,(1.063,.853,.145),c,.021)
        a.box(u+[.0,.0,.062],(.967,.721,.049),c*.926,.009)
        for y in (-.216,.055,.293):
            grab(a,u+[.0,y,.061],(.29,.0,.0),(.0,.0,.119),DULL,.014)
        for x in (-.466,.466):
            bolts(a,u+[x,-.321,.074],u+[x,.32,.074],(.0,.0,1.),5,c*.674,.014)
        grille(a,(s*.641,2.733,2.872),(.976,.307),c,9,.0,1.421)
    # Concentric black bellows are visible even from a distance.
    r = spin('x',.033)@spin('y',pi/2)
    bands = []
    for j in range(16):
        d = 1.281+j*.055
        bands.extend([(d,.134,DARK), (d+.016,.156,BOOT),
                      (d+.033,.158,rgb('393a36')),(d+.053,.139,BOOT)])
    t.tube.turned([.0,2.184,-.793],bands,24,r)
    hatch(a,(-.669,3.00,.71),.311,c,-.41,5)
    rooftop(t,[-.537,3.049,.31],-.122)
    optic(a,[.892,3.011,.434],.163,c,.148)
    whip(a,[1.011,3.008,2.597],2.134,c,.124)
    whip(a,[-.823,3.009,2.524],1.631,c,-.071)
    lid(a,(.124,3.006,1.547),(1.341,.682),c,4)
    grille(a,(-.369,3.006,2.236),(1.389,.461),c,12)
    satchel(art,t.cloth,(.824,3.092,2.069),(.611,.256,.364),WEB,.113,-.059)
    art.luggage((-.97,3.123,1.541),(.391,.219,.658),c*.781)
    for x in (-.531,.531):
        grab(a,(x,3.019,1.927),(.172,.0,.0),(.0,.091,.0),c*.854,.012)


def msta(t):
    a, art, cloth, c = t.upper, t.trim, t.cloth, t.coat
    # Broad, near-vertical sides with an inset band along the roof.
    a.shell([(1.557,slab(1.418,-1.277,2.639,.581,.424,.157)),
             (1.706,slab(1.519,-1.251,2.773,.572,.447,.188)),
             (2.391,slab(1.488,-1.125,2.756,.579,.421,.231)),
             (2.813,slab(1.199,-.824,2.527,.536,.417,.361)),
             (2.846,slab(1.161,-.799,2.498,.509,.41,.351))],c)
    for s in (-1.,1.):
        n = np.array([s,.0,.0])
        # Recessed door, case and lugs on the side of the large casting.
        door(a,1.497*s,2.012,-.043,.653,.714,c,.022)
        door(a,1.499*s,2.073,1.562,.711,.637,c,.026,False)
        for z in (-.557,.593,1.983,2.273):
            grab(a,[s*1.501,2.311,z],(.0,.0,.159),(s*.066,.0,.0),c*.773,.012)
        for y in (1.667,2.363):
            bolts(a,(s*1.492,y,-.616),(s*1.492,y,2.261),n,14,c*.777,.013)
        # Long conduits climb along each shoulder and turn in at the rear.
        route = [(1.46,1.739,-.986),(1.441,2.128,-.862),(1.371,2.548,-.634),
                 (1.253,2.821,-.37),(1.234,2.856,-.223),(1.231,2.852,.193),
                 (1.228,2.851,1.716),(1.213,2.85,2.017),(1.139,2.863,2.165),
                 (.969,2.876,2.237),(.768,2.869,2.276)]
        path = np.asarray(route)*[s,1.,1.]
        cable(art,path,.073,c*.854,16)
        for i in (1,2,5,6,8):
            pt = path[i]
            axis = path[i+1]-path[i-1]
            axis = axis/np.linalg.norm(axis)
            art.rod(pt-axis*.026,pt+axis*.026,.084,c*.683,18)
            art.rod(pt,pt-[.088*s,.123,.0],.031,c*.711,10)
        q = np.array([s*1.427,2.591,.071])
        r = spin('z',.532*s)
        a.box(q,(.127,.253,1.145),c,.021,r)
        a.box(q+r@[s*.065,.0,.0],(.024,.131,1.091),DARK,.009,r)
        for dz in np.linspace(-.452,.452,6):
            u = q+r@[s*.084,.0,dz]
            a.box(u,(.04,.087,.136),LENS,.01,r,PRISM)
        a.box(q+r@[s*.096,.119,.0],(.121,.032,1.203),c,.009,r)
        # Paired dark recesses and the steep front cheeks.
        q = np.array([s*.919,2.074,-1.131])
        m = spin('y',-.393*s)@spin('x',.168)
        a.box(q,(.811,.71,.108),c,.036,m)
        for j in range(4):
            u = q+m@[.0,-.219+j*.078,-.082]
            a.pin(u-m[:,0]*.327,u+m[:,0]*.327,.037,DULL,12)
            for x in (-.186,.184):
                a.pin(u+m[:,0]*x,u+m[:,0]*(x+.036),.046,c*.831,14)
        for k in (-1.,0.,1.):
            u = q+m@[k*.189,.183,-.074]
            target = u+m@[.0,.149,-.128]
            a.pin(u,target,.052,c*.737,14,COAT)
            a.pin(target,target+m@[.0,.031,-.026],.046,BOOT,14)
        # Ring of bolts along the angled flange.
        bolts(a,q+m@[-.251,-.287,-.056],q+m@[.27,-.287,-.056],-m[:,2],8,DULL,.015)
        for z in (-.397,.554,2.059):
            eyelet(a,[s*.946,2.866,z],pi/2,.065,c)
        # Asymmetric rear lockers with a recess between them.
        q = np.array([s*.864,2.013,2.806])
        a.box(q,(.831,.939,.43),c,.056)
        a.box(q+[.0,.031,.217],(.704,.758,.041),c*.716,.012)
        a.box(q+[.0,.031,.246],(.687,.739,.024),c,.009)
        for y in (-.228,.255):
            a.box(q+[s*.302,y,.269],(.147,.091,.037),c*.859,.011)
            grab(a,q+[-s*.104,y,.239],(.167,.0,.0),(.0,.0,.064),DULL,.017)
        if s>0:
            a.pin(q+[.0,.011,.226],q+[.0,.011,.289],.156,c*.816,22)
            a.pin(q+[.0,.011,.284],q+[.0,.011,.326],.133,c,22)
        else:
            satchel(art,cloth,q+[.0,-.077,.318],(.431,.311,.121),rgb('615c46'),.04,.072)
        for z in (-.807,1.736):
            carriages.side(t.panels,s*1.34,.433,
                           [(1.393,z-.343),(1.602,z-.377),(1.642,z+.418),(1.389,z+.418)],c*.846)
            for dz in (-.221,.0,.218):
                t.panels.box([s*1.574,1.504,z+dz],(.044,.184,.183),c,.012)
                grab(t.panels,(s*1.594,1.527,z+dz),(.0,.0,.119),(s*.04,.0,.0),DULL,.008)
    # Upright rear-handling frame with diagonal crossbeam and travelling rollers.
    p = np.array([-.077,2.162,3.095])
    a.box(p+[.0,.0,-.171],(.863,1.177,.351),c*.733,.046)
    r = spin('z',.56)
    p += [-.089,.309,.099]
    a.box(p,(.433,1.517,.186),c,.026,r)
    a.box(p+r@[.0,.0,.098],(.317,1.437,.031),BOOT,.014,r)
    for i in range(10):
        u = p+r@[.0,-.576+i*.125,.117]
        a.pin(u-r[:,0]*.186,u+r[:,0]*.186,.042,DULL,14)
    for s in (-1.,1.):
        a.box(p+r@[s*.217,.0,.066],(.044,1.553,.284),c,.008,r)
        u = p+r@[s*.224,-.534,.064]
        a.pin(u,u+r@[s*.053,.0,.0],.083,c*.621,12)
        cable(a,[[s*.267,1.686,2.975],[s*.391,1.739,3.121],
                 [s*.41,2.189,3.194],[s*.332,2.541,3.017],
                 [s*.314,2.724,2.787],[s*.244,2.573,2.656]],.022,BOOT)
    a.box(p+r@[.0,.744,.0],(.502,.126,.266),c,.031,r)
    # Use the original roof fixture islands from the T-90 art.
    hatch(a,(.583,2.842,.178),.302,c,.336,4)
    rooftop(t,(.687,2.953,-.131),-.227)
    optic(a,(-.593,2.848,.314),.186,c)
    whip(a,[-.896,2.828,1.82],1.694,c,-.121)
    lid(a,[-.156,2.853,1.216],(.897,.823),c,3)
    grille(a,(.729,2.848,1.446),(.489,1.027),c,17)
    for i in (-1.,1.):
        v = np.array([i*.719,2.867,2.111])
        art.case(v,(.423,.082,.508),c*.854,.017)
        grab(art,v+[.0,.027,.0],(.238,.0,.0),(.0,.081,.0),DULL,.016)
    roll(art,cloth,(-.629,2.979,1.139),.942,.128,rgb('777360'),pi/2)
    art.luggage((.032,2.966,2.122),(.738,.189,.367),c*.764)


def raad(t):
    # Mathias' scan contributes the sloping turret and hatch bosses.
    # Keep the seams between the three UV charts at wall height. Close
    # the bottom here so an elevated close inspection never sees inside.
    a, c, art, cloth = t.upper,t.coat,t.trim,t.cloth
    source = body('33')
    mask_count = 0
    for p in source.panels:
        x, y, z = p.position[p.faces].mean(axis=1).T
        keep = (y>1.769)&(np.abs(x)<1.541)&(z>-.558)&(z<3.079)
        keep &= ~((abs(x)<.386)&(z<-.216))
        keep &= ~((y>2.776)&(z>1.278)&(z<2.416))
        physical = p.crop(keep)
        physical.position[:,1] -= .041
        physical.position[:,2] -= .034
        mask_count += len(physical.faces)
        # Retain the small-scale cast texture of the scan under new paint.
        tint = .954+.046*np.cos(physical.position[:,0]*11.+physical.position[:,2]*1.8)
        a.donor(physical,np.outer(tint,c))
    assert 12000 < mask_count < 42000
    for s in (-1.,1.):
        a.box([s*1.491,1.78,1.697],(.081,.087,1.88),c*.713,.013)
    a.shell([(1.705,slab(1.486,-.416,2.989,.453,.744)),
             (1.795,slab(1.509,-.417,2.987,.431,.684)),
             (2.556,slab(1.243,-.177,2.85,.389,.639))],c*.882)
    a.box((.0,2.079,-.114),(.947,.878,.586),c,.094)
    for s in (-1.,1.):
        n = np.array([s,.0,.0])
        a.pin([s*.417,2.08,-.341],[s*.417,2.08,-.719],.121,c*.816,22,COAT)
        a.pin([s*.417,2.08,-.692],[s*.417,2.08,-.746],.131,DULL,22)
        p = np.array([s*.916,2.301,-.086])
        m = spin('y',-.56*s)@spin('x',.137)
        a.box(p,(.641,.564,.138),c,.028,m)
        eyelet(a,p+m@[.0,.222,-.141],pi/2-.56*s,.09,c)
        eye(a,p+m@[s*.185,-.019,-.081],.118,.149,c,-.56*s)
        a.box(p+m@[.0,.181,-.095],(.619,.032,.181),c,.016,m)
        # Slanted hatches, pins, catches and wire guards.
        door(a,s*1.414,2.145,1.178,.789,.647,c,.32)
        grab(a,[s*1.408,2.297,.554],(.0,.195,.0),(s*.089,.0,.0),DULL,.013)
        for z in (1.138,2.147,2.634):
            grab(a,[s*1.18,2.576,z],(.0,.0,.192),(.0,.084,.0),c,.013)
        for z in (.747,1.532,2.172,2.746):
            p = np.array([s*1.526,1.782,z])
            a.pin(p-.103*n,p+.014*n,.028,DULL,6)
        # Paired, individually restrained cans carried on flat shelves.
        q = np.array([s*1.439,2.288,2.521])
        art.case(q+[.0,-.291,.0],(.369,.046,.859),c*.71,.01)
        for j in (-1.,1.):
            b = q+[.0,.0,.185*j]
            art.luggage(b,(.269,.533,.351),c*(.786+j*.105))
            grab(art,b+[.0,.249,.0],(.0,.0,.216),(.0,.083,.0),BOOT,.016)
            art.rod(b+[.164*s,.0,-.178],b+[.164*s,.0,.178],.027,WEB,8)
            for k in (-1.,1.):
                art.rod(b+[.14*s,-.167,.127*k],b+[.14*s,.169,-.127*k],.014,c*.617,6)
        for j in range(4):
            a.box([s*1.344,1.934+j*.146,2.988],(.183,.026,.221),c,.011)
        cable(art,[[s*1.217,2.014,2.951],[s*1.311,2.352,3.09],
                   [s*1.327,2.751,2.97],[s*1.271,2.795,2.729],
                   [s*1.207,2.598,2.58]],.018,c)
        for j in (0,1):
            grab(art,[s*1.29,2.108+j*.29,3.021],(.0,.0,.177),(s*.14,.0,.0),DULL,.014)
    # A recessed, open rack leaves gaps around its contents.
    art.case((.0,1.901,3.117),(2.617,.086,.478),c,.014)
    for x in (-1.269,-.51,.413,1.268):
        art.rod((x,1.879,3.321),(x,2.694,3.321),.023,DULL,10)
        art.rod((x,2.649,3.302),(x,2.53,2.793),.021,c,10)
    for y in (2.038,2.283,2.498,2.667):
        art.rod((-1.289,y,3.318),(1.289,y,3.318),.021,c*.83,10)
    satchel(art,cloth,[.792,2.162,3.148],(.726,.381,.366),rgb('79613e'),-.032,.022)
    art.luggage([-.13,2.201,3.113],(.748,.498,.382),c*.691)
    art.luggage([-.858,2.169,3.111],(.59,.431,.317),c*.819)
    # Shallow raised collar on the commander's hatch, as in 33-c.
    q = np.array([.697,2.664,1.938])
    ring(a,q-[.0,.067,.0],.416,c,.185)
    ring(a,q+[.0,.106,.0],.366,BOOT,.036)
    hatch(a,q+[.0,.132,.0],.307,c,0.,5)
    circle(a,q+[.0,.104,.0],.381,.012,19,DULL)
    hatch(a,[-.687,2.603,1.012],.296,c,-.048,2)
    optic(a,[-.604,2.614,2.026],.157,c,.14)
    whip(a,[.959,2.616,2.537],1.775,c,.121)
    lid(a,[-.133,2.616,1.57],(.481,.371),c,2)
    a.box([.488,2.727,.633],(.416,.216,.449),c,.073,spin('x',-.156))
    eye(a,[.492,2.763,.381],.219,.093,c)
    # A lengthwise log follows the right-hand side as in the parade image.
    from deck import log
    donor = Skin()
    log(donor)
    rot = spin('y',-pi*.5)
    center = np.array([1.769,1.492,.78])
    for part,ink,style in zip(donor.parts,donor.colours,donor.styles):
        part.position = (part.position-[.0,.657,3.476])@rot.T*.817+center
        part.normal = part.normal@rot.T
        t.hull.donor(part,ink,style)
    for z in (-.113,1.551):
        t.panels.box([1.734,1.371,z],(.219,.038,.141),c,.011)
        t.panels.pin([1.78,1.373,z],[1.562,1.594,z],.022,DULL,10)


LAYOUTS = {'30': paladin, '31': plz, '32': msta, '33': raad}

def build(key):
    shade = {'30':'c0ab82','31':'777c42','32':'62664e','33':'907d59'}[key]
    t = Body(key,shade)
    carriages.build(t)
    trunnions.assemble(t)
    LAYOUTS[key](t)
    return t
