"""[FICTIONAL] Fittings for these four hulls. Axes local to the model."""
from math import sin, cos, tau
import numpy as np
from PIL import Image

from source import Panel, REF
from foundry import spin, unit, rgb, BOOT, DULL, WEB, RED, AMBER, COAT, FIXED, PRISM, RUBBER, BARK, WOOD
from steelparts import cable, grab, lid
from stations import circle, sight


def rear(art, p, c):
    # Sealed lamp pods recessed in individual guards. Keep these on the
    # sprung deck while a neighbouring hanging skirt can break away.
    p = np.array(p)
    art.box(p-[.0,.0,.046],(.249,.113,.156), DULL,.008,style=RUBBER)
    for i, color in enumerate((RED, AMBER)):
        pt = p+[.067-.116*i,.0,.023]
        art.pin(pt,pt+[.0,.0,.026],.049,BOOT,18)
        art.pin(pt,pt+[.0,.0,.029],.04,color*1.13,18,PRISM)
        art.pin(pt+[.0,.0,.029],pt+[.0,.0,.033],.025,color*1.56,15,PRISM)
    for s in (-1.,1.):
        art.box(p+[.0,s*.061,.013],(.264,.013,.135),c,.005)
        q=p+[s*.128,.0,.039]
        art.pin(q+[.0,-.065,.0],q+[.0,.066,.0],.012,c,8)
    for k in range(4):
        x=(k-1.5)*.057
        a=p+[x,-.061,.063]
        art.pin(a,a+[.0,.129,.0],.005,c*.624,5)


def handholds(art, x, y, a, b, c):
    for z in (a,b):
        p=np.array([x,y,z])
        art.box(p,[.099,.022,.112],c*.743,.007)
        for s in (-.029,.029):
            q=p+[s,.0,.0]
            art.pin(q,q+[.0,.02,.0],.012,DULL,6)
    grab(art, (x,y,.5*(a+b)), (.0,.0,b-a), (.0,.072,.0),c,.012)


def abrams(body):
    deck, upper, c = body.hull, body.upper, body.coat
    for side in (-1.,1.):
        # Raised inspection strip and pinched fender edging.
        x=side*1.392
        deck.box((x,1.331,-2.749),(.544,.014,1.071),c*.86,.011)
        for dz in (-3.242,-2.251):
            for i in range(5):
                pt=np.array([x+.106*(i-2),1.338,dz])
                deck.pin(pt,pt+[.0,.012,.0],.012,c*.711,6)
        for i in range(6):
            p=np.array([x+side*.263,1.334,-3.228+.18*i])
            deck.pin(p,p+[.0,.0,.121],.017,c*.79,8)
        # Lifting eyes and tow plates with actual open centres.
        for h in (-.04,.04):
            v=np.array([side*.923+h,1.229,-3.107])
            ring=np.array([[.0,.071+.069*sin(d),.075*cos(d)] for d in np.arange(19)*tau/18])
            cable(deck, v+ring,.022,c*.871)
            deck.box(v,(.066,.064,.206),c,.012,spin('x',-.113))
        for i in range(6):
            z=-3.28+.178*i
            v=np.array([side*1.005,1.2+(z+3.28)*.122,z])
            deck.pin(v,v+[.0,.014,.0],.013,c*.69,7)
        # Thin angled wire guards over the lamp pair.
        for dz in (-3.667,-3.707):
            cable(deck,[(side*.697,1.155,dz),(side*.697,1.244,dz),(side*.749,1.279,dz),
                        (side*.973,1.279,dz),(side*1.031,1.249,dz),(side*1.031,1.151,dz)],.011,c)
        # Dark catches and tops to the bustle boxes.
        handholds(upper,side*1.129,2.288,.257,.561,c)
        handholds(upper,side*1.098,2.298,1.242,1.494,c)
        # The coiled lead runs across the deck behind the hatches.
        x=side*.937
        cable(upper,[(x,2.289,.396),(x,2.323,.632),(x,2.34,.954),(x+.137*side,2.324,1.213),
                     (x+.15*side,2.324,1.697),(x+.084*side,2.306,1.752)],.01,BOOT)
        for z in (.74,.934,1.335,1.713):
            upper.box((x+(.143*side if z>1.2 else 0.),2.321,z),(.071,.042,.024),c*.834)
        for z in (-1.433,-1.28):
            for i in range(3):
                pt=np.array([side*(.322+i*.119),2.204+(z+1.52)*.103,z])
                upper.pin(pt-[.0,.031,.0],pt+[.0,.019,.0],.011,c*.779,6)
    # Wire retaining loop, dust seal and the two ends of the mounting collar.
    bar = np.array([.004,1.981,-2.175])
    cable(upper,bar+np.array([[-.216,.109,.096],[-.192,.205,.086],
                                [-.143,.229,.048],[.142,.229,.048],[.193,.209,.079],[.216,.093,.098]]),.014,c*.684)


def type99(body):
    deck, upper, c = body.hull,body.upper,body.coat
    for side in (-1.,1.):
        rear(deck,(1.233*side,1.073,3.285),c)
        handholds(deck,1.414*side,1.266,-2.884,-2.61,c*.753)
        # Slightly raised seams on the clipped glacis panels.
        for k in range(6):
            edge=np.array([side*(.457+.153*k), 1.148,-2.783])
            if k<2:
                lid(deck,edge+np.array([0.,.02,.023]),(.127,.171),c*.94,clips=1)
        x=.589*side
        for j in range(5):
            p=np.array([x+.132*(j-2),2.213,-.697+.066*j])
            upper.pin(p,p+[.0,.021,.0],.011,c*.681,7)
        handholds(upper,side*1.058,2.212,.043,.348,c*.81)
        circle(upper,(side*.566,2.276,.284),.278,.011,19,DULL)
        for z in (.516,.633):
            upper.box((side*.56,2.308,z),(.112,.054,.083),c*.77,.014)
        for j in range(5):
            z=.641+.229*j
            upper.box((side*1.227,2.216,z),(.092,.015,.133),c*.719,.009)
    lid(upper,np.array([.036,2.22,-.613]),(.371,.472),c*.943)
    lid(upper,np.array([.048,2.22,.177]),(.312,.351),c*.827)


def log(art):
    # [FICTIONAL] Give the silhouette its own relief. Sample either end
    # continuously at the boundary and preserve a hard break at the cut.
    path=REF/'coats/bark_brown_02_diff_1k.jpg'
    material=np.asarray(Image.open(path).convert('RGB').resize((36,69)),dtype='f')/255.
    angles=np.arange(36)*tau/36
    x=np.linspace(-1.663,1.58,142)
    col=material[np.arange(len(x))%69]
    light=col.mean(axis=2)
    r=.133+.023*(light-.4)+.003*np.sin(angles*3.+x[:,None]*5.13)
    pos=np.stack([np.broadcast_to(x[:,None],r.shape),.657+r*np.cos(angles),3.476+r*np.sin(angles)],axis=2)
    n=unit(np.stack([-.24*np.gradient(light,axis=0),np.broadcast_to(np.cos(angles),r.shape),
                     np.broadcast_to(np.sin(angles),r.shape)],axis=2))
    ix=np.arange(r.size).reshape(r.shape)[:-1].ravel()
    other=ix+(np.where(ix%36==35,-35,1))
    f=np.vstack([np.c_[ix,other,ix+36],np.c_[other,other+36,ix+36]])
    piece=Panel(pos.reshape(-1,3),n.reshape(-1,3),np.zeros((r.size,2),'f'),f,0)
    art.donor(piece,rgb('716556'),BARK)
    for index,sign in ((0,-1.),(-1,1.)):
        p=np.vstack([pos[index],[x[index],.657,3.476]])
        k=np.arange(36)
        fan=np.stack((k,(k+1)%36,np.full(36,36)),axis=1)
        if sign<0: fan=fan[:,::-1]
        cap=Panel(p,np.tile([sign,.0,.0],(37,1)),np.zeros((37,2),'f'),fan,0)
        art.donor(cap,rgb('99775a'),WOOD)
    for a in (-1.084,.947):
        mid=np.array([a,.657,3.476])
        art.pin(mid-[.031,.0,.0],mid+[.031,.0,.0],.146,WEB,27,FIXED)


def karrar(body):
    deck, upper, c = body.hull, body.upper, body.coat
    for s in (-1.,1.):
        rear(deck,(1.496*s,1.19,3.336),c)
        for x in (1.187,1.237,1.721,1.771):
            p=np.array([x*s,1.248,3.211])
            deck.pin(p,p+[0.,.009,.014],.013,DULL,7)
        for x in (1.153,1.788):
            cable(deck,[(s*x,1.245,3.186),(s*x,1.17,3.304),(s*x,1.082,3.355),
                        (s*x,.952,3.33)],.009,c*.77)
        handholds(deck,1.436*s,1.279,-2.241,-1.945,c)
        circle(upper,(s*.55,2.194,.316),.292,.01,21,DULL)
        upper.box((.55*s,2.218,.574),(.186,.071,.055),c,.011)
        handholds(upper,s*.98,2.127,.426,.79,c*.931)
        for j in range(3):
            x=s*(.18+j*.289)
            lid(upper,np.array([x,2.131,.99]),(.253,.423),c*(.799+.081*j))
        cable(upper,[(s*.183,2.127,-.353),(s*.177,2.17,-.188),(s*.177,2.162,.418),
                     (s*.19,2.153,.722),(s*.535,2.16,.715),(s*.744,2.144,.708)],.012,BOOT)
    lid(upper,np.array([.0,2.13,-.508]),(.292,.445),c*.83)
    sight(upper,(-.813,2.279,.716),.216,.187,c,rgb('29393b'),-.34)
    grab(upper,(.0,2.139,.083),(.195,.0,.0),(.0,.052,.0),DULL)
    circle(upper,(.0,2.133,.52),.134,.011,14,c*.774)
    upper.pin((.0,2.125,.52),(.0,2.16,.52),.106,c*.846,22,COAT)
