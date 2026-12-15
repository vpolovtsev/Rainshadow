# [FICTIONAL] Rendered vehicle fittings, shape and finish are game art.
"""Draw the large-scale joints in the same charts as bake.unwrap().

Panel rhythms are composed around the changing contour, not a tiled normal
map. Values here are paint landmarks on the fitted fictional display art.
"""
import cv2
import numpy as np

# The side chine, shoulder and trailing seam. Follow with the outer edge of
# the swept, plan-view paint break and a cluster of worn inspection patches.
PROFILES={
 'falcon':([(-5.1,.19),(-3.87,.35),(-2.1,.36),(-.56,.25),(1.15,.16),(5.71,.28)],
           (-.72,.52,2.85,4.98,3.51,3.42),[(-3.67,.1),(-2.97,.15),(-.5,.02),(1.25,-.05)]),
 'chengdu':([(-6.13,.31),(-5.4,.37),(-3.21,.41),(-2.57,.25),(.58,.14),(5.32,.19)],
           (-.35,.81,4.28,4.85,4.96,5.69),[(-5.4,.12),(-4.22,.12),(-3.36,.13),(1.45,.31)]),
 'flanker':([(-7.37,.13),(-6.21,.29),(-3.9,.32),(-2.82,.24),(-.59,.16),(3.7,.29)],
           (-1.34,1.14,4.67,7.12,5.89,5.57),[(-6.61,.01),(-5.98,.05),(-4.23,.06),(-2.03,-.07)]),
 'phantom':([(-7.55,.25),(-6.04,.41),(-4.3,.53),(-2.45,.61),(.44,.56),(3.79,.52)],
           (-3.49,1.39,2.14,5.7,3.63,3.5),[(-6.16,.08),(-5.24,.24),(-4.55,.2),(.25,.31)]),
 'apache':([(-5.62,-.56),(-4.05,-.48),(-2.2,-.39),(-.28,-.32),(2.55,-.16),(7.98,-.05)],
           (-1.62,.8,-1.24,2.39,-.66,-.65),[(-4.77,-.69),(-3.99,-.71),(-2.7,-.6),(-.35,.32),(1.23,.34),(3.1,-.31)]),
 'storm':([(-6.2,-.71),(-4.67,-.51),(-3.65,-.26),(-1.2,.04),(.47,.09),(5.67,.15)],
           (-1.5,1.,-1.32,2.89,-.76,-.72),[(-5.35,-.67),(-4.36,-.69),(-2.45,-.47),(1.58,-.47),(5.52,.34)]),
 'hind':([(-7.07,-.83),(-5.35,-.71),(-4.3,-.61),(-1.7,-.64),(1.52,-.51),(2.96,-.38),(7.61,-.06)],
           (-1.31,.94,-.67,3.59,.17,.03),[(-5.89,-.97),(-4.43,-.83),(-3.42,-.85),(-2.48,-.85),(-1.85,-.85),(1.38,-.42),(4.21,.07)]),
 'cobra':([(-6.37,-.37),(-5.35,-.34),(-3.59,-.24),(-.14,-.37),(1.68,-.32),(5.74,-.33)],
           (-2.78,.59,-2.07,2.74,-1.38,-1.28),[(-5.98,-.4),(-5.24,-.54),(-3.78,-.43),(-2.7,-.54),(-1.43,-.71),(1.79,-.52)]),
}

# Fictional registration location, size and faded ink.
CODES={
 'falcon':(5.54,2.41,1.1,(56,62,68)), 'chengdu':(6.42,1.97,1.05,(203,164,97)),
 'flanker':(7.58,2.21,1.12,(159,55,44)), 'phantom':(6.78,2.03,1.17,(203,197,171)),
 'apache':(3.24,-.02,.82,(52,49,42)), 'storm':(2.24,.285,.97,(210,208,184)),
 'hind':(-3.926,-.293,1.21,(158,54,41)), 'cobra':(2.334,-.23,.86,(59,55,43)),
}


# Sun-bleached tape, unpolished border and a narrow accent from each livery.
TRIM={
    'falcon':((192,193,176),(65,76,82),(174,135,73)),
    'chengdu':((192,197,192),(91,103,118),(178,120,63)),
    'flanker':((200,210,209),(68,95,106),(154,72,52)),
    'phantom':((188,171,125),(57,67,56),(159,128,88)),
    'apache':((170,155,113),(55,57,48),(179,125,57)),
    'storm':((162,167,149),(40,49,47),(163,83,56)),
    'hind':((192,179,136),(65,74,54),(170,80,50)),
    'cobra':((169,158,114),(59,67,47),(177,112,63))
}


def draw(name,albedo,relief,seams,low,high,split,rng,code):
    size=len(albedo)
    def side(z,y):
        return (int(size*(.018+.964*(z-low[2])/(high[2]-low[2]))),
                int(split*(.018+.964*(high[1]-y)/(high[1]-low[1]))))
    def plan(z,x):
        return (side(z,0)[0],int(split+(size-split)*(.018+.964*(x-low[0])/(high[0]-low[0]))))
    wear=np.zeros_like(relief)
    def seam(points,amount=1.,*,loop=False,fasteners=False):
        pts=np.array(points,dtype='i')
        # Faded sealant bleeds further into the trailing sheet. One narrow
        # bright lip, a recessed centre, interrupted runs of old fasteners.
        offset=np.array([3,2],dtype='i')
        cv2.polylines(wear,[pts],loop,-21.*amount,13)
        cv2.polylines(seams,[pts+offset],loop,36.*amount,2)
        cv2.polylines(seams,[pts],loop,-43.*amount,2)
        cv2.polylines(relief,[pts],loop,-.81*amount,3)
        if not fasteners:
            return
        for a,b in zip(pts,pts[1:]):
            length=np.linalg.norm(b-a)
            if length<6:
                continue
            tangent=(b-a)/length
            normal=np.array([-tangent[1],tangent[0]])
            for step in np.arange(5,length-3,9):
                if rng.random()<.105:
                    continue
                pt=tuple(np.rint(a+tangent*step+normal*7).astype(int))
                cv2.circle(seams,pt,2,rng.uniform(-39.,-10.),-1)
                cv2.circle(relief,pt,1,rng.uniform(.22,.59),-1)
                cv2.circle(seams,(pt[0]+1,pt[1]+2),1,rng.uniform(8.,42.),-1)
    profile,wing,patches=PROFILES[name]
    rotary=name in ('storm','apache','cobra','hind')
    ivory,graphite,ochre=TRIM[name]
    # The different tints of new and old paint remain broad enough for an
    # oblique catalogue view. These masks also break up the roughness map.
    satin=np.zeros_like(seams)
    def film(points,ink,opacity,sheen):
        polygon=np.array(points,dtype='i')
        x,y,w,h=cv2.boundingRect(polygon)
        rect=slice(max(y,0),y+h),slice(max(x,0),x+w)
        region=albedo[rect]
        mask=np.zeros(region.shape[:2],'uint8')
        polygon-=(max(x,0),max(y,0))
        cv2.fillPoly(mask,[polygon],255,cv2.LINE_AA)
        alpha=mask.astype('f')/255.
        region+=alpha[...,None]*opacity*(np.asarray(ink,'f')-region)
        satin[rect]+=alpha*sheen
    # A dark break under the cabin follows its swept line. Follow the worn
    # perimeter with two interrupted lighter strips and a turned-up end.
    n=4 if rotary else 3
    arch=profile[:n]
    lip=[(z,y+.16) for z,y in arch]
    film([side(*q) for q in arch+lip[::-1]],graphite,.52,.29)
    for j in range(n-1):
        z,y=arch[j];a,b=arch[j+1]
        film([side(z+.06,y+.036),side(a-.13,b+.036),side(a-.13,b+.061),side(z+.06,y+.061)],ivory,.68,.52)
    # A set of offset folded strips on the tail. These are washed-in pigment
    # on the surface, not high-contrast decals or real-world insignia.
    if rotary:
        shift={'apache':5.41,'storm':4.66,'hind':5.02,'cobra':3.91}[name]
        for start,width,ink,amount in ((0.,.31,graphite,.64),(.34,.13,ivory,.75),(.52,.072,ochre,.84)):
            x=shift+start
            film([side(x-.21,-1.05),side(x+.22,1.27),side(x+.22+width,1.27),side(x-.21+width,-1.05)],ink,amount,.44)
        for j,(z,y) in enumerate(patches):
            # Pressed darker shoulder and bright rolled return on each panel.
            if j%2==0:
                film([side(z-.1,y+.06),side(z+.61,y+.06),side(z+.57,y-.23),side(z-.04,y-.21)],graphite,.27,.63)
    else:
        top=high[1]
        start=high[2]-5.2
        for y,depth,ink in ((top-.34,.39,graphite),(top-.447,.061,ivory),(top-.553,.057,ochre)):
            film([side(start,y),side(high[2],y+.136),side(high[2],y+depth+.136),side(start,y+depth)],ink,.82,.5)
    seam([side(*p) for p in profile],.98,fasteners=True)
    seam([side(z,y-.068) for z,y in profile],.49)
    for z,y in patches:
        x,v=side(z,y)
        w=int(rng.integers(35,78)); h=int(rng.integers(31,58))
        rect=[(x-4,v-5),(x+w-12,v-5),(x+w,v+4),(x+w,v+h),(x+2,v+h),(x-4,v+h-8)]
        cv2.fillConvexPoly(wear,np.array(rect),rng.uniform(-18.,16.))
        seam(rect,.86,loop=True,fasteners=True)
        cv2.rectangle(seams,(x+9,v+4),(x+23,v+10),-57.,-1)
        cv2.line(seams,(x+10,v+4),(x+23,v+4),45.,2)
        for row in range(3):
            cv2.line(seams,(x+12,v+19+row*4),(x+int(rng.integers(21,34)),v+19+row*4),-37.,2)
    # Fitted wrap seams and individual touch-ups where the light grazes the
    # top and the side. Avoid making the full span a single brightness.
    for j,z in enumerate(np.arange(low[2]+1.6,high[2]-.54,1.22 if rotary else 1.52)):
        z+=rng.uniform(-.27,.17)
        shift=rng.uniform(-.29,.21)
        strength=rng.uniform(.42,1.07)
        seam([side(z+shift,1.48),side(z,.08),side(z-.03,-.88),side(z+.05,-1.75)],strength,fasteners=j%3!=1)
        seam([plan(z+shift,-.89),plan(z+shift*.65,0.),plan(z+shift,.89)],strength,fasteners=True)
    root,base,lip,tip,corner,rear=wing
    for sign in (-1,1):
        def wingpoint(f,g):
            return plan((1-f)*(root*(1-g)+g*rear)+f*(lip*(1-g)+g*corner),sign*(base+(tip-base)*f))
        def paint_strip(a,b,c,d,ink,strength,shine):
            film([wingpoint(*p) for p in (a,b,c,d)],ink,strength,shine)
        if not rotary:
            # Swept leading strip with a satin trailing repair, offset joint
            # at the wing root and staggered tip bands on both surfaces.
            paint_strip((.02,-.17),(.99,-.17),(.99,.105),(.02,.105),ivory,.56,.83)
            paint_strip((.05,.762),(.92,.762),(.93,.99),(.051,.884),graphite,.45,.46)
            paint_strip((.078,.113),(.179,.146),(.144,.682),(.049,.696),graphite,.39,-.12)
            break_at={'falcon':.807,'chengdu':.728,'flanker':.86,'phantom':.757}[name]
            for start,width,ink in ((break_at,.082,graphite),(break_at+.097,.028,ivory),(break_at+.138,.018,ochre)):
                paint_strip((start,-.08),(start+width,-.08),(start+width-.053,1.18),(start-.053,1.18),ink,.81,.51)
            # Asymmetric overlapped repairs, each with its own rolled border.
            for f,g in ((.256,.19),(.441,.51),(.623,.243)):
                q=f+.019*sign
                poly=[wingpoint(q,g),wingpoint(q+.12,g),wingpoint(q+.116,g+.151),wingpoint(q+.012,g+.133)]
                film(poly,ivory if q>.3 else graphite,.235,.47)
                seam(poly,.81,loop=True,fasteners=True)
            for t in (.173,.324,.488,.571,.691,.928):
                seam([wingpoint(t,.135),wingpoint(t-.022,.739)],.37)
        else:
            paint_strip((.03,.075),(.95,.075),(.95,.222),(.03,.222),graphite,.65,.67)
        for t in (.087,.76,.804):
            seam([wingpoint(v,t) for v in (.02,.43,.98)],1.01,fasteners=t!=.804)
        for f in (.21,.63,.9):
            seam([wingpoint(f,.087),wingpoint(f-.045,.51),wingpoint(f-.029,.78)],.84,fasteners=True)
        for k in range(9 if not rotary else 4):
            x,y=wingpoint(rng.uniform(.08,.89),rng.uniform(.15,.71))
            cv2.line(wear,(x,y),(x+int(rng.integers(19,119)),y+sign*3),rng.uniform(-35.,31.),int(rng.integers(4,21)))
    # Small contrasting pieces of tape and stencil residue grouped near
    # the sill, away from the registration and its reflected copy.
    for j,(z,y) in enumerate(profile[1:4:2]):
        x,v=side(z+.19,y+.175)
        cv2.fillConvexPoly(albedo,np.array([[x,v],[x+17,v],[x+9,v+16]]),(202,149,75) if j%2 else (177,87,58))
        for row in range(3):
            cv2.line(albedo,(x+21,v+row*5),(x+38-row*4,v+row*5),(183,184,165),2)
    seams+=cv2.GaussianBlur(wear,(31,17),6.8,sigmaY=3.2)*.7
    # Compensate for the vertical squeeze of both elevation charts.
    z,y,scale,ink=CODES[name]
    x,v=side(z,y)
    font=cv2.FONT_HERSHEY_DUPLEX
    label=np.zeros((42,119),'uint8')
    cv2.putText(label,code,(3,33),font,1.29,255,3,cv2.LINE_AA)
    width=int((len(code)*24+6)*scale)
    height=int((29 if rotary else 25)*scale*2)
    stamp=cv2.resize(label[:39,:len(code)*26+8],(width,height),interpolation=cv2.INTER_AREA)
    rect=slice(v-height//2,v-height//2+height),slice(x-width//2,x-width//2+width)
    alpha=stamp[:,:,None].astype('f')/255.
    if name=='hind':
        outer=cv2.dilate(stamp,np.ones((6,4),'uint8'))[:,:,None].astype('f')/255.
        albedo[rect]+=outer*(np.array([221,208,165])-albedo[rect])
    albedo[rect]+=alpha*(np.array(ink)-albedo[rect])
    if not rotary:
        for j,length in enumerate((.106,.073,.04)):
            a=wingpoint(.526+j*.022,.223)
            b=wingpoint(.526+j*.022,.223+length)
            cv2.line(albedo,a,b,ochre if j==0 else graphite,8,cv2.LINE_AA)
    return rect,satin
