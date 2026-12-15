# [FICTIONAL] Building dimensions, staging, foliage and lighting are artistic choices.
"""Hand-scaled gardens, planters, shadowed foliage and lived-in wall returns."""
from fabric import *


def growth(b, radius, height, tone=WHITE, sprays=21):
    # Overlapping irregular lobes give the shrub volume from directly above;
    # little shoots beyond them catch the light in a ground-level view.
    for k in range(4):
        phi = k*2.4
        x,z = radius*.42*cos(phi),radius*.42*sin(phi)
        h = height*b.r.uniform(.69,1.)
        ring=[]
        for i in range(7):
            a = .898*i+.43*k
            r = radius*b.r.uniform(.48,.72)
            ring.append((x+r*cos(a),h*b.r.uniform(.37,.79),z+r*sin(a)))
        crown = (x,h*.937,z)
        for i,p in enumerate(ring):
            q = ring[i-1]
            b.face([q,p,crown],OAK,tone,fx=LEAVES,shade=(.63,.68,1))
            b.face([p,q,(x,.012,z)],OAK,tone,fx=LEAVES,shade=(.68,.63,.32))
            # Small curling leaves break the silhouette of the dark core.
            u,v,w = p
            tip = (u*1.13,v+.089,w*1.11)
            b.face([p,(u+.044,v+.041,w-.026),tip,(u-.026,v+.067,w+.018)],OAK,
                   tone,fx=LEAVES,shade=(.594,.838,1.,.758),both=True)
    for k in range(sprays):
        a = k*2.4
        r = radius*b.r.uniform(.37,.971)
        h = height*b.r.uniform(.651,1.094)
        x,z = r*cos(a),r*sin(a)
        base = (x*.63,.38*h,z*.63)
        p = (x,h,z)
        b.face([base,(x+.038,.817*h,z),p],OAK,tone,fx=LEAVES,both=True)
        for j in (-1,1):
            w = j*min(.086,radius*.317)
            b.face([(x*.86,h*.739,z*.86),(x+w*sin(a),h*.961,z-w*cos(a)),
                    (x*1.134,h*1.027,z*1.146),(x*1.05-w*.27,h*.89,z+.022)],OAK,
                   tone,fx=LEAVES,shade=(.66,1.,1.,.79),both=True)


def boxwood(b, width, height=.344, depth=.441, material=OAK):
    b.box(0,height*.48,0,width,height,depth,material,(.71,.68,.57))
    b.box(0,height+.012,0,width+.046,.054,depth+.038,material,WHITE)
    b.box(0,height+.045,0,width-.053,.024,depth-.053,SOIL,RAIL)
    n = max(2,round(width/.441))
    for i in range(n):
        with b.at((i+.5)*width/n-width*.5,height+.013,0,b.r.random()):
            growth(b,depth*.501,b.r.uniform(.251,.479),sprays=13)


def sill(b,rng):
    # Worn ceramic, dark compost and loose stems, small enough to tuck under
    # the sash. Use joinery's stream, not the roof and porch generator's.
    tint = rng.choice([RUSSET,(.78,.653,.48),GREEN])
    b.rod((0,0,0),(0,.127,0),.064,LIME,tint,8,end=.087)
    b.rod((0,.112,0),(0,.151,0),.094,LIME,dark(tint,1.13),8)
    b.rod((0,.15,0),(0,.154,0),.078,SOIL,OIL,8)
    for j in range(9):
        a = j*2.4
        r,h = rng.uniform(.071,.158),rng.uniform(.198,.365)
        u,v = cos(a),sin(a)
        b.face([(0,.146,0),(r*.51*u-v*.037,h,r*.51*v+u*.037),
                (r*u,h-.041,r*v),(r*.68*u+v*.033,h-.016,r*.68*v-u*.033)],
               OAK,WHITE,fx=LEAVES,shade=(.39,.96,1.,.68),both=True)


def planting(seed, dry):
    b = Fabric(seed)
    # Sunk retaining walls are separate from the building; they can follow
    # the street grade instead of balancing on the house foundation height.
    w = 2.94
    b.box(0,.024,0,w,.756,.786,STONE if dry else BRICK,(.73,.72,.63))
    b.box(0,.402,0,w+.065,.093,.834,STONE,(.77,.74,.68))
    b.box(0,.452,0,w-.168,.043,.657,SOIL,OIL)
    for i in range(4):
        with b.at(-1.064+i*.703,.441,b.r.uniform(-.124,.071),turn=b.r.uniform(-1.,1.)):
            if dry:
                for j in range(12):
                    a = j*2.4
                    r = b.r.uniform(.18,.401)
                    y = b.r.uniform(.24,.598)
                    b.face([(0,0,0),(r*cos(a)-.057,.618*y,r*sin(a)),(r*1.24*cos(a),y,r*1.24*sin(a)),
                            (r*cos(a)+.078,.549*y,r*sin(a)+.04)],LIME,(.389,.408,.287),shade=(.58,.76,1,.74),both=True)
            else:
                growth(b,.438,b.r.uniform(.46,.823),sprays=42)
    return b


def ivy(b,span):
    # The blind first bay on the quiet return has no stair, door or opening.
    # Fan several runners from the damp course and tuck little leaves against
    # the wall. The broadest sprays shed their own shadow into the wall plate.
    rng = b.joinery
    foot = -span*.5+.72
    for j in range(5):
        length = min(b.top-.36,rng.uniform(1.6,4.22))
        previous = (foot,.241,-.131)
        for i in range(1,12):
            u = i/11
            x = foot + (j-1.65)*.247*u + .093*sin(8*u+j)
            y = .241+u*length
            z = -.079+.044*sin(i*1.931+j)
            a = (x,y,z)
            b.face([previous,(previous[0]+.019,previous[1],previous[2]),(x+.014,y,z),a],
                   OAK,OIL,both=True)
            previous = a
            for side in (-1,1):
                r = side*rng.uniform(.068,.219)
                h = rng.uniform(.098,.236)
                b.face([a,(x+.76*r,y+.21*h,z-.039),(x+r,y-.57*h,z-.062),
                        (x+.41*r,y-h,z-.059),(x+.19*r,y-.54*h,z-.021)],
                       OAK,WHITE,fx=LEAVES,shade=(.42,.968,.825,.714,.63),both=True)


def threshold(b,w,side,shop):
    # A narrow service strip follows the masonry and never crosses a path.
    x = -.5*w+.268
    if side==3 and b.m==BRICK:
        ivy(b,w)
    if side==0:
        b.box(x,1.29,-.103,.311,.428,.181,LIME,OIL,METAL)
        b.box(x,1.36,-.203,.241,.047,.037,LIME,BLACK)
        b.box(x,1.245,-.203,.087,.038,.037,LIME,WHITE)
        b.rod((x,.063,-.056),(x,1.181,-.056),.021,LIME,RAIL,5)
        if shop:
            # Pavement display case, chalkboard, folds in a canvas valance.
            with b.at(-.32*w,.011,-.393,-.132):
                b.box(0,.694,0,.784,1.209,.099,OAK,WHITE)
                b.box(0,.729,-.057,.69,.987,.038,LIME,(.172,.225,.198))
                for i in range(9):
                    b.box(-.145+b.r.random()*.136,.987-i*.073,-.079,b.r.uniform(.162,.321),.019,.009,LIME,WHITE)
                for s in (-1,1):
                    b.beam((s*.363,-.108,-.162),(s*.363,1.308,.005),.069,.071,OAK)
            for k in range(21):
                a = w*.57*(k/21-.5)
                c = a+w*.57/21
                b.front(a,2.592+.019*(k%2),c,2.821,-1.493,LIME,b.trim if k%2 else (.86,.793,.712),both=True)
        elif b.w > 8.:
            with b.at(-.272*w,.015,-.374):
                b.box(0,-.226,0,1.494,.463,.499,STONE,RAIL,FOOTING,bottom=False)
                boxwood(b,1.51,.291,.513)
    if side==2:
        # Electric entry loop and staggered brackets, weathered back gate and
        # an inset potting bench with a stack of empty flowerpots.
        h = b.top-.432
        b.box(x+.103,1.243,-.113,.413,.647,.184,RUST,WHITE)
        b.box(x+.062,1.352,-.223,.201,.142,.041,LIME,BLACK)
        b.rod((x+.071,1.23,-.089),(x+.071,h,-.089),.032,RUST,OIL,6)
        for i in range(5):
            u = i/5
            v = u+.2
            b.rod((x+.071+u*(w-.654), h-.31*sin(pi*u),-.128),
                  (x+.071+v*(w-.654), h-.31*sin(pi*v),-.128),.018,LIME,BLACK,4,caps=False)
        if b.m in (OAK,BRICK):
            b.box(.159*w,.787,-.396,2.258,.112,.651,OAK,WHITE)
            for k in (-1,1):
                b.box(.159*w+k*.936,.318,-.416,.118,.923,.142,OAK)
            for i in range(4):
                p = .159*w-.702+i*.393
                top = b.r.uniform(1.01,1.214)
                b.rod((p,.819,-.428),(p,top,-.428),.096,LIME,RUSSET,7,end=.158)
                b.rod((p,top,-.428),(p,top+.009,-.428),.122,SOIL,OIL,7)
        else:
            with b.at(.204*w,.017,-.361):
                b.box(0,-.23,0,2.098,.479,.562,STONE,RAIL,FOOTING,bottom=False)
                boxwood(b,2.127,.311,.586,STONE)


def porch(b):
    # A painted civic entrance: narrow raised panels, island lamps above an
    # aged sign, enamel street-number plate and a side-mounted notice case.
    w = b.w
    b.box(.971,1.563,-.101,.242,.178,.063,LIME,STEEL)
    for x in (.926,.998):
        b.box(x,1.554,-.138,.022,.097,.016,LIME,WHITE)
    for s in (-1,1):
        b.box(s*.933,2.709,-1.474,.068,.57,.081,LIME,OIL)
        b.beam((s*.933,2.97,-1.511),(s*.933,3.096,-1.693),.074,.079,RUST)
        b.box(s*.933,3.071,-1.691,.308,.101,.137,RUST,RAIL)
        b.box(s*.933,3.016,-1.69,.258,.031,.107,LIME,WHITE,BULB)
        b.box(s*.86,.468,-.454,.046,.864,.053,RUST,RAIL)
        b.beam((s*.86,.931,-.452),(s*.86,1.148,-.094),.049,.058,LIME,RAIL)
    if b.role==0:
        for side in (-1,1):
            with b.at(side*(w*.5+.238),.033,1.941,turn=side*pi*.5):
                boxwood(b,2.357,.367,.326,BRICK)
        with b.at(-w*.405,.052,-1.437):
            boxwood(b,1.182,.243,.364)
    else:
        with b.at(-w*.434,.052,-.626):
            boxwood(b,.921,.31,.446)
