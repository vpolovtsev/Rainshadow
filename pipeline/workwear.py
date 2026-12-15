"""[FICTIONAL] Hard hat, work smock and sewn webbing in bone-local metres."""
from math import pi, sin, cos, tau
import numpy as np

from fieldkit import (Batch, rgb, ZINC, BLACK, ORANGE, STEEL, SHALE,
                      CANVAS, TAPE, SHELL, BIB, CREAM, PAINT, SEAM)
from drape import cloth_grid


DARK=rgb('373b39')
BIND=rgb('87391c')
TARNISH=rgb('b3b7aa')
FLAME=rgb('f36518')


def helmet():
    a=Batch()
    # The head has its own skin and silhouette. A cradle, a ratchet band,
    # the curved shell and the pressed bill are distinct pieces above it.
    angles=np.arange(88)*tau/88
    def ring(h,r,bill=0.,rib=0.):
        width=np.cos(angles)
        depth=-np.sin(angles)
        peak=np.maximum(0.,-depth)**4
        x=.117*r*width+.002
        z=.142*r*depth-.007-.039*peak*bill
        ridge=sum(np.exp(-((x-u)/(.009 if abs(u)<.01 else .006))**2) for u in [-.039,.002,.043])
        y=h-.006*peak*bill-.005*np.maximum(depth,0.)**2*r+.006*ridge*rib
        return np.c_[x,y,z]
    def panel(profile,color,finish):
        points=np.stack([ring(*p) for p in profile])
        cloth_grid(a,points[:,::-1,:],color,1.,True)
        a.mark(finish)
    panel([(.067,.887),(.072,.943),(.094,.958),(.105,.881)],DARK,CANVAS)
    for side in (-1.,1.):
        a.case((side*.104,.092,.016),(.012,.037,.059),SHALE,.004)
        a.case((side*.096,.085,.049),(.018,.026,.018),BLACK,.005)
    a.mark(CANVAS)
    panel([(.092,.866),(.095,.963),(.092,1.082,.478),(.089,1.145,1.)],rgb('754833'),PAINT)
    panel([(.089,1.145,1.),(.09,1.166,1.),(.095,1.165,1.),(.098,1.139,.98),
           (.104,1.024,.306),(.109,1.),(.12,.994),(.135,.985),(.156,.951,0.,.24),
           (.171,.899,0.,.76),(.189,.818,0.,1.),(.204,.723,0.,1.),(.218,.568,0.,1.),
           (.227,.394,0.,.81),(.232,.241,0.,.91),(.234,.131,0.,.73),(.235,.001)],ORANGE,SHELL)
    # Tape is slightly skewed, interrupted behind the ear and pieced at
    # the rear. Set the clips and vent slots on the local curve.
    for lo,hi in [(2,19),(24,41),(48,64),(67,84)]:
        band=[]
        for h in [.111,.123]:
            row=ring(h,1.004)[lo:hi+1].copy()
            row[:,1]+=.001*np.sin(angles[lo:hi+1]*4+.3)
            band.append(row)
        cloth_grid(a,np.stack(band)[:,::-1,:],TARNISH,1.)
    a.mark(TAPE)
    for sign in [-1,1]:
        a.case((.117*sign+.002,.113,-.009),(.009,.025,.051),BLACK,.003)
        a.case((.122*sign+.002,.116,-.009),(.004,.011,.032),ZINC,.001)
        for j in range(5):
            z=-.046+.016*j
            x=.1145-.5*((z+.007)/.141)**2*.116
            a.case((x*sign+.002,.147,z),(.004,.01,.008),SHALE,.0017)
    a.case((.002,.073,.129),(.091,.027,.019),SHALE,.007)
    a.rod((.002,.076,.137),(.002,.076,.148),.017,BLACK,16)
    a.rod((.002,.076,.147),(.002,.076,.151),.014,STEEL,12)
    a.mark(PAINT)
    a.save('helmet',5.)


# Workwear without a bulky pack beneath. Both panels follow the measured
# chest envelope, closing below the arms and easing into a bound V-neck.
LEVELS=np.array([-.207,-.129,-.066,-.018,.074,.124,.182,.224])
WIDTH=np.array([.246,.249,.248,.244,.23,.228,.222,.215])
FRONT=np.array([.223,.224,.218,.211,.197,.194,.196,.185])
BACK=np.array([.186,.19,.195,.19,.181,.18,.17,.155])


def cloth(u,h,rear=False,lift=0.):
    sign=1. if rear else -1.
    width=np.interp(h,LEVELS,WIDTH)
    depth=np.interp(h,LEVELS,BACK if rear else FRONT)
    collar=max(0.,min(1.,(h-.031)/.19))
    neck=max(0.,1.-abs(u)*2.01)
    # A shallow rear yoke, deeper open V in front.
    y=h-(.012 if rear else .156)*collar*neck
    hole=max(0.,min(1.,(h-.004)/.175))
    taper=hole*hole*(3.-2.*hole)
    angle=u*(1.589-.496*taper)
    wave=.0041*sin(23.*angle+17.*h)+.0035*cos(11.*angle-39.*h)
    wave+=.0039*sin(43.*h+12.*angle)*cos(angle*9.)+.0016*sin(72.*h-14.*angle)
    if not rear: wave*=.77+.23*abs(u)
    r=wave+lift
    x=(width+r)*sin(angle)
    z=sign*(depth+r)*cos(angle)-.012*abs(sin(angle))
    y+=.0054*cos(5.78*u+14.*h)+.0022*sin(16.3*u+h*19.)
    return np.array([x,y,z])


def cut(a,rear,us,heights,lift,colour,kind):
    points=np.array([[cloth(u,v,rear,lift) for u in us] for v in heights])
    cloth_grid(a,points[:,::-1] if rear else points,colour,1.)
    a.mark(kind)


def seam(a,path,across,normal,dye):
    # Two turned edges with a centre ridge. Record distance along the seam
    # so each stitch keeps its length around a bend and across a UV split.
    path=np.array(path)
    def unit(v):
        return v/np.maximum(np.linalg.norm(v,axis=1,keepdims=True),1.e-10)
    n=unit(np.array(normal))
    edge=unit(np.array(across))
    row=path[:,None,:]+edge[:,None,:]*np.array([-.00084,.0,.00084])[None,:,None]
    row+=n[:,None,:]*np.array([.00019,.00058,.00019])[None,:,None]
    if np.dot(np.cross(row[1,0]-row[0,0],row[0,1]-row[0,0]),n[0])<0:
        row=row[:,::-1]
    cloth_grid(a,row,dye,1.)
    a.mark(SEAM)
    lengths=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))]
    a.tags[-1][:,1]=np.repeat(lengths,3)


def topstitch(a,path,columns,dye):
    # Follow the curved shoulder bridge or the bound edge of a pocket.
    for k in columns:
        track=path[:,k].copy()
        edge=path[:,k+1]-path[:,k-1]
        normal=np.cross(np.gradient(track,axis=0),edge)
        radial=track*np.array([1.,.0,1.])
        radial[:,1]=np.maximum(.0,track[:,1]-.21)
        normal*=np.sign(np.sum(normal*radial,axis=1))[:,None]
        seam(a,track,edge,normal,dye)


def strap(a,side):
    # Uninterrupted shoulder return from bib to yoke. Extend the tape
    # down the front in a separate strip to keep a crisp bound edge.
    rows=[]
    u=np.linspace(-1.,1.,13)
    for rear in (False,True):
        flank=[]
        for h in np.linspace(.019,.219,24):
            w=.214-.01*max(0.,h)
            centre=.397+.227*min(1.,h*5.4)
            row=[cloth((centre+x*w)*side,h,rear,.0093) for x in u]
            flank.append(row)
        rows.append(np.array(flank))
    bridge=[]
    for h,z,w,x in [(.244,-.149,.039,.143),(.285,-.128,.038,.156),(.331,-.084,.036,.169),
                     (.356,-.051,.035,.168),(.363,-.012,.035,.166),(.36,.044,.035,.166),
                     (.346,.079,.034,.164),(.318,.11,.037,.151),(.264,.127,.04,.145)]:
        row=np.c_[side*(x+w*u),h-u*.027+.0024*np.sin(6.*u+z*26.),z-.009*u*np.sign(z)]
        bridge.append(row)
    path=np.concatenate([rows[0],bridge,rows[1][::-1]])
    for k,l,dye,tag in [(0,1,BIND,CANVAS),(1,3,FLAME,BIB),(3,9,TARNISH,TAPE),
                        (9,11,FLAME,BIB),(11,12,BIND,CANVAS)]:
        points=path[:,k:l+1]
        cloth_grid(a,points[:,::side,:],dye,1.)
        a.mark(tag)
    topstitch(a,path,[2,10],rgb('ffba69'))


def pocket(a,side):
    # Patch breast pockets. One has a turned flap and a short pencil,
    # the other a narrow line of pleats and a sewn-on dark label.
    start=.309 if side<0 else .274
    x=np.linspace(start,.734,15)*side
    rows=[]
    for k,h in enumerate([.027,.031,.046,.066,.082,.095,.107,.122]):
        pts=[]
        for j,u in enumerate(x):
            amount=sin(pi*j/(len(x)-1.))
            bulge=.016+.012*amount*sin(pi*k/10.)
            if side==1: bulge+=.0032*sin(38.*u)
            pts.append(cloth(u,h,False,bulge))
        rows.append(pts)
    cloth_grid(a,np.array(rows)[:,::side,:],FLAME*.71,1.)
    a.mark(BIB)
    topstitch(a,np.array(rows),[1,13],rgb('ea9a51'))
    topstitch(a,np.array(rows).transpose(1,0,2),[1,6],rgb('eb923d'))
    for u in (x[0],x[-1]):
        for i in range(7):
            j=0 if u==x[0] else -1
            a.rod(rows[i][j],rows[i+1][j],.0019,BIND,5)
    a.mark(CANVAS)
    if side<0:
        cut(a,False,x[::-1],[.098,.102,.121,.13],.031,BIND,CANVAS)
        cut(a,False,x[::-1],[.105,.121,.136],.033,FLAME,BIB)
        p=cloth(-.53,.112,False,.033)
        a.rod(p,p+[0.,0.,-.004],.006,DARK,8)
    else:
        cut(a,False,x[3:-3],[.059,.087],.034,DARK,CANVAS)
        cut(a,False,x[4:-5],[.065,.073],.036,TARNISH,TAPE)
        p=cloth(.49,.125,False,.0175)
        a.rod(p-[.004,.019,.0],p+[.007,.036,.004],.0041,rgb('d39326'),6)
        a.rod(p+[.006,.032,.003],p+[.008,.042,.005],.0042,SHALE,6)
    a.mark(PAINT)


def vest():
    a=Batch()
    u=np.linspace(-1.,1.,49)
    for rear in [True,False]:
        heights=np.linspace(-.207,.22,37)
        cut(a,rear,u,heights,0.,FLAME,BIB)
        for y in (-.144,-.059):
            for delta,h,finish,colour in [(-.005,.005,CANVAS,BIND),(0.,.041,TAPE,TARNISH),
                                           (.041,.005,CANVAS,BIND)]:
                cut(a,rear,u,np.linspace(y+delta,y+delta+h,5),.004,colour,finish)
            # Stitch both hems to the orange shell, just off the tape.
            for h in (y-.002,y+.043):
                stripe=np.array([[cloth(x,h+off,rear,.004) for off in (-.002,.0,.002)] for x in u])
                topstitch(a,stripe,[1],rgb('db8558'))
        for y in [-.207,.208]:
            cut(a,rear,u,[y,y+.007,y+.012],.0043,BIND,CANVAS)
        for side in (-1,1):
            cut(a,rear,sorted([side*.967,side*.994]),heights,.004,BIND,CANVAS)
    for side in [-1,1]:
        strap(a,side)
        pocket(a,side)
    # Bound front closure and a brass slider. Small ridges on each side
    # displace the cloth under the pull.
    y=np.linspace(-.2,.213,35)
    cut(a,False,[-.05,-.024,.024,.05],y,.009,BIND,CANVAS)
    cut(a,False,[-.025,.0,.025],y,.013,DARK,CANVAS)
    for s in (-1.,1.):
        bound=np.array([[cloth(u*s,h,False,.009) for u in (.031,.038,.046)] for h in y])
        topstitch(a,bound,[1],rgb('e07847'))
    for h in np.linspace(-.184,.153,38):
        p=cloth(.0,h,False,.016)
        a.face([p+[-.004,.0,.0],p+[-.004,.002,.0],p+[.004,.002,.0],p+[.004,.0,.0]],STEEL)
    p=cloth(0.,.185,False,.018)
    a.case(p,(.017,.014,.008),STEEL,.002)
    a.beam(p,p+[.003,-.024,-.01],.008,.004,ZINC)
    a.save('vest',5.)


def ppe():
    helmet()
    vest()
