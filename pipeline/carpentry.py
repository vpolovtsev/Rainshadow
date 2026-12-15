"""[FICTIONAL] Workbench props, joinery and scaffold. All sizes in game space."""
from math import sin, cos, pi, tau
import numpy as np
from scipy.spatial.transform import Rotation
from fieldkit import (Batch, rgb, STEEL, ZINC, BLACK, GOLD, WOOD, RED, CREAM,
                      ORANGE, METAL, CANVAS, OAK, PAINT, MESH, GRIP, PIN, SHALE)
from drape import cloth_grid

DARK=rgb('36363a')
BRIGHT=rgb('bdbeb7')
HEAD=rgb('626568')
OIL=rgb('51372a')
VARNISH=rgb('bd8b55')
BLUE=rgb('285170')
Z_AXIS=np.array([[0.,1.,0.],[0.,0.,1.],[1.,0.,0.]])


def end_checks(a,center,half,seed):
    """Small saw marks on the two end faces and a faded pencil line."""
    rng=np.random.default_rng(seed)
    w,h,d=half
    x0,y0,z0=np.asarray(center)
    for side in [-1.,1.]:
        x=x0+side*(w+.00039)
        for i in range(9):
            y=y0+rng.uniform(-.76,.78)*h
            z=z0+rng.uniform(-.82,.82)*d
            length=rng.uniform(.008,.036)
            slant=rng.uniform(-.002,.006)
            a.face([(x,y,z),(x,y+.0016,z),(x,y+slant,np.clip(z+length,z0-.91*d,z0+.91*d))],OIL*.82)
        for z in [z0+.018,z0+.024]:
            y=y0+h+.00041
            length=rng.uniform(.019,.077)
            a.face([(x,y,z),(x,y,z+.0017),(x-side*length,y,z+.0014)],OIL)
    x=x0+.441
    y=y0+h+.00042
    for delta,span in [(0.,.053),(.002,.033),(.032,.028)]:
        u=x+delta
        a.face([(u,y,z0-span),(u+.001,y,z0+span),(u+.0024,y,z0+span),(u+.0014,y,z0-span)],OIL*.57)


def handle(a):
    # Shaped ash, overmould and an oval eye. The constant section between
    # the two collars is also the hand contact surface used in tests/joinery.gd.
    angle=np.arange(20)*tau/20
    def loft(levels,colour,cap=False):
        shape=np.array([np.column_stack([rx*np.cos(angle),np.full_like(angle,y),
                       z+rz*np.sin(angle)]) for y,rx,rz,z in levels])
        cloth_grid(a,shape,colour,1.,True)
        if cap:
            a.face(shape[0],colour*.83)
            a.face(shape[-1,::-1],colour)
    loft([(-.12,.013,.018,.002),(-.116,.019,.024,.002),(-.111,.02,.024,.002),
          (-.1,.018,.022,.0),(-.084,.015,.018,.0),(.077,.014,.017,.0),
          (.099,.0155,.019,.0),(.147,.012,.014,-.001),(.186,.013,.016,.0),
          (.219,.015,.019,.0),(.256,.013,.016,.0)],VARNISH,True)
    a.mark(OAK)
    loft([(-.111,.0196,.0245,.002),(-.096,.019,.022,.0006),(-.087,.017,.020,.0),
          (.081,.017,.02,.0),(.088,.016,.019,.0),(.093,.0156,.019,.0)],DARK)
    for y in np.linspace(-.089,.079,14):
        loft([(y-.0011,.017,.02,0.),(y,.0175,.0205,0.),(y+.0024,.017,.02,0.)],DARK*1.34)
    a.mark(GRIP)
    for y in [-.105,.088,.095]:
        rx=.0197 if y<0 else .0166
        rz=.0243 if y<0 else .0202
        loft([(y-.002,rx,rz,.0009),(y+.002,rx,rz,.0009)],rgb('a26639'))
    a.mark(PAINT)
    loft([(.184,.013,.016,0.),(.189,.016,.018,0.),(.204,.017,.019,0.),(.217,.017,.023,0.)],HEAD*.68)
    a.case((0.,.255,0.),(.019,.005,.029),WOOD*.47,.002)
    a.case((0.,.258,0.),(.003,.002,.018),ZINC,.001)


def hammer():
    a=Batch()
    handle(a)
    # Local -Z is the working face. Seat its centre on the visible fixing.
    # A ground lip and turned neck catch different parts of the highlight.
    sections=[(-.075,0.,BRIGHT),(-.075,.0176,BRIGHT*.84),(-.073,.0192,BRIGHT),
              (-.069,.0197,ZINC),(-.062,.0196,HEAD*1.36),(-.057,.0181,HEAD),
              (-.05,.0137,HEAD*.7),(-.044,.0127,HEAD*.56),(-.036,.0133,HEAD*.81),
              (-.028,.018,HEAD),(-.022,.020,HEAD*1.1)]
    a.turned((0.,.231,0.),sections,26,Z_AXIS)
    a.case((0.,.231,-.001),(.043,.048,.062),HEAD,.008)
    for side in (-1.,1.):
        a.case((side*.02135,.23,.001),(.0017,.026,.034),HEAD*.74,.001)
        for y in (.226,.232,.238):
            a.case((side*.02227,y,.001),(.0008,.0016,.019),ZINC*.61,.0003)
        # Split, arched claw with a narrow chamfer along the worn outer edge.
        rings=[]
        for z,y,inner,outer,depth in [
                (.013,.232,.0,.018,.019),(.028,.237,.0,.019,.015),
                (.042,.237,.0,.019,.012),(.055,.233,.0005,.018,.009),
                (.066,.225,.0015,.018,.006),(.075,.214,.0024,.017,.004),
                (.084,.198,.004,.016,.002),(.085,.196,.0044,.015,.001)]:
            r=min(.0015,.4*depth)
            outline=[(inner,-depth+r),(inner+r,-depth),(outer-r,-depth),(outer,-depth+r),
                     (outer,depth-r),(outer-r,depth),(inner+r,depth),(inner,depth-r)]
            ring=np.array([(side*x,y+h,z) for x,h in outline][::int(side)])
            if rings: a.loft(rings[-1],ring,HEAD if z<.073 else ZINC*.87)
            rings.append(ring)
        a.face(rings[-1],BRIGHT)
    a.save('mallet',6.)


def timber():
    a=Batch()
    a.case((0.,0.,0.),(1.276,.065,.122),VARNISH,.003)
    a.mark(OAK)
    end_checks(a,(0.,0.,0.),(.638,.0325,.061),23)
    a.mark(PAINT)
    for x in (-.516,.516):
        for z in (-.03,.03):
            a.rod((x,.031,z),(x,.03297,z),.0048,OIL,10)
            a.rod((x,.0328,z),(x,.03333,z),.0034,HEAD,9)
    a.save('timber',3.)
    hammer()


def fasteners(a):
    # Geometry is stored with its highest point on the bench plank. In
    # the shader each pin receives its own remaining distance above it.
    for j in range(4):
        x=.134+.064*j
        z=.114
        a.rod((x,.911,z),(x,.943,z),.00195,STEEL,9)
        a.rod((x,.941,z),(x,.9435,z),.0055,HEAD,15)
        a.rod((x,.9434,z),(x,.944,z),.0051,BRIGHT,15)
        a.mark(PIN+j)


def measure(a,x,y,z):
    # Soft corners on a cloth-wrapped pocket tape, with a reel hub, thumb
    # lock, spring clip and slack woven loop resting against the work.
    a.case((x,y+.022,z),(.078,.044,.069),BLACK,.012)
    a.case((x+.008,y+.021,z-.023),(.074,.041,.035),BLACK,.008)
    a.case((x+.003,y+.026,z),(.071,.04,.064),BLUE,.012)
    a.case((x+.041,y+.022,z-.022),(.009,.024,.019),GOLD,.003)
    a.case((x-.022,y+.045,z-.016),(.017,.008,.023),BLACK,.003)
    a.rod((x+.004,y+.044,z+.003),(x+.004,y+.047,z+.003),.023,BLACK,18)
    a.rod((x+.004,y+.046,z+.003),(x+.004,y+.049,z+.003),.0175,ZINC,18)
    a.case((x+.004,y+.05,z+.002),(.019,.002,.009),BLUE,.0006)
    a.mark(PAINT)
    a.beam((x-.025,y+.011,z+.036),(x+.021,y+.011,z+.036),.012,.005,STEEL)
    a.rod((x-.037,y+.01,z-.018),(x-.05,y+.011,z-.018),.005,BLACK)
    a.mark(METAL)
    t=np.linspace(0.,tau,23)
    def track(r):
        return np.c_[x-.043-.051*(1-np.cos(t))+r*np.cos(t),
                     y+.0017+.009*(.5+.5*np.cos(t))**4+.0021*np.sin(2*t)**2,
                     z-.018+(.011+r)*np.sin(t)-.016*(1-np.cos(t))+.007*np.sin(2*t)]
    cloth_grid(a,np.stack([track(.002),track(-.002)]),DARK,1.)
    a.mark(CANVAS)


def pencil(a,x,y,z,sign):
    start=np.array([x,y+.004,z])
    axis=np.array([.931,0.,sign*.364])
    a.rod(start,start+.134*axis,.0044,RED,6)
    a.rod(start+.094*axis,start+.1*axis,.0046,CREAM,6)
    a.mark(PAINT)
    a.rod(start+.134*axis,start+.145*axis,.0029,VARNISH,6)
    a.mark(OAK)
    a.rod(start+.145*axis,start+.149*axis,.0012,BLACK,5)


def clamp(a,x,y):
    # One bent clamp hooks below the planks at the outside edge.
    for z,w,h,t in [(.205,.043,.019,.091),(.264,.034,.018,.066),(.29,-.05,.21,.029),(.241,-.144,.027,.103)]:
        a.case((x,y+w,z),(.031,h,t),BLUE,.005)
    a.case((x,y+.052,.228),(.018,.01,.094),BLUE*.71,.003)
    a.rod((x,y+.038,.168),(x,y+.001,.168),.014,BLUE)
    a.mark(PAINT)
    a.rod((x,y-.224,.212),(x,y-.118,.212),.007,STEEL,10)
    a.rod((x,y-.125,.212),(x,y-.117,.212),.019,ZINC,12)
    for j in range(7):
        u=y-.209+.006*j
        a.rod((x,u,.212),(x,u+.003,.212),.0085,ZINC,9)
    a.rod((x-.035,y-.218,.212),(x+.071,y-.218,.212),.0047,ZINC)
    a.rod((x+.068,y-.218,.212),(x+.074,y-.218,.212),.007,DARK)
    a.mark(METAL)


def curls(a,base,seed):
    rng=np.random.default_rng(seed)
    for i in range(19):
        radius=rng.uniform(.002,.008)
        origin=np.add(base,(rng.uniform(-.074,.074),0.,rng.uniform(-.019,.019)))
        width=rng.uniform(.001,.005)
        turn=Rotation.from_euler('y',rng.random()*tau).as_matrix()
        t=np.linspace(0,rng.uniform(1.3,1.98)*pi,11)[:,None]
        u=np.array([-width,width])
        data=np.stack(np.broadcast_arrays(np.sin(t)*radius,
                              (1.-np.cos(t))*radius+.00053, u+t*.002),axis=-1)
        cloth_grid(a,data@turn.T+origin,VARNISH*rng.uniform(.85,1.41),1.)
    a.mark(OAK)


def fittings(a,job):
    for s in [-1,1]:
        for z in [-1.,1.]:
            x=s*.494
            a.case((x,.617,z*.141),(.092,.107,.031),ZINC,.004)
            for v in [-.036,.036]:
                a.rod((x,.617+v,z*.153),(x,.617+v,z*.162),.009,STEEL,6)
            a.rod((x,.617,z*.154),(x,.617,z*.169),.019,HEAD,10)
            a.rod((x,.617,z*.168),(x,.617,z*.177),.014,ZINC,6)
            for h in (.263,.756):
                a.rod((x+s*.028,h,z*.143),(x+s*.052,h,z*.143),.013,HEAD,7)
        for i in range(4):
            z=(i-1.5)*.114
            for offset in (-.027,.027):
                a.rod((s*.494,.883,z+offset),(s*.494,.885,z+offset),.0052,STEEL,9)
    a.mark(METAL)
    if job=='bench':
        end_checks(a,(-.019,.914,.114),(.63,.03,.0675),42)
        a.mark(PAINT)
        measure(a,-.491,.944,.117)
        pencil(a,-.488,.884,.032,-1.)
        clamp(a,.521,.944)
        fasteners(a)
        curls(a,(-.236,.884,.01),64)
        curls(a,(.579,.884,-.007),20)
    else:
        measure(a,.465,.884,.155)
        pencil(a,-.289,.884,.114,1.)
        curls(a,(-.556,.884,.08),95)


def scaffold():
    # Prefabricated paired bays. Individual parts enter and leave by course.
    a=Batch()
    xs=[-2.58,0.,2.58]
    for i,x in enumerate(xs):
        t=.045+.035*i
        for z in [-.397,.397]:
            a.case((x,.039,z),(.296,.115,.292),WOOD*.77,.014)
            a.case((x,.105,z),(.173,.017,.176),STEEL,.004)
            a.rod((x,.103,z),(x,.244,z),.027,SHALE,12)
            # Exposed screw, split adjustable nut and the folded return.
            for j in range(6):
                h=.119+.011*j
                a.rod((x,h,z),(x,h+.005,z),.033,ZINC*.75)
            a.rod((x,.176,z),(x,.202,z),.049,HEAD,6)
            a.beam((x-.093,.189,z),(x+.093,.189,z),.012,.025,ZINC)
            a.rod((x,.202,z),(x,.25,z),.04,STEEL)
            a.rod((x,3.104,z),(x,3.121,z),.035,DARK)
            a.rod((x,.244,z),(x,3.109,z),.031,ZINC,8)
            for y in (.271,1.801,2.427,3.059):
                a.rod((x,y-.052,z),(x,y+.052,z),.052,STEEL)
                a.rod((x-.057,y,z),(x+.057,y,z),.019,GOLD)
                side=-1 if z<0. else 1
                a.rod((x,y,z+.023*side),(x,y,z+.063*side),.026,SHALE,9)
                a.rod((x,y,z+.062*side),(x,y,z+.077*side),.018,ZINC,6)
                a.rod((x,y+.043,z),(x,y+.054,z),.056,ZINC*.76)
            for y in (.62,1.512,2.84):
                a.rod((x,y,z),(x,y+.041,z),.033,RED*.71)
        a.mark(METAL,t,.971-i*.012)
        for y in (.232,1.753,2.432,3.059):
            a.rod((x,y,-.465),(x,y,.465),.031,ZINC)
        a.mark(METAL,t+.019,.952-i*.01)
    for i in range(2):
        left,right=xs[i:i+2]
        mid=.5*(left+right)
        t=.104+i*.066
        for z in [-.384,.383]:
            a.rod((left,.221,z),(right,.221,z),.023,STEEL)
            a.rod((left,1.74,z),(right,1.74,z),.041,ZINC)
            a.rod((left,.27,z),(right,1.81,z),.026,STEEL)
            a.rod((left,1.81,z-.038),(right,.27,z-.038),.026,ZINC)
            a.rod((left,3.,z),(right,3.,z),.023,ORANGE)
            a.rod((left,2.413,z),(right,2.413,z),.023,ZINC)
            a.rod((mid,1.04,z+.044),(mid,1.04,z-.076),.038,HEAD,8)
            for d in [-1.,1.]:
                a.rod((mid,1.04,z-.016+.06*d),(mid,1.04,z-.016+.075*d),.023,ZINC,6)
            for x in (left+.112,right-.112):
                for y in (.221,1.74,2.413,3.):
                    a.rod((x-.041,y,z),(x+.041,y,z),.047 if y==1.74 else .034,STEEL if y!=3. else RED,9)
        a.mark(METAL,t,.925-i*.008)
        for j in range(4):
            z=-.296+j*.195
            a.case((mid,1.822,z),(right-left-.063,.062,.185),WOOD*(.76+.057*j),.006)
            a.mark(OAK,t+.023*j,.91-.026*j)
        a.case((mid,1.945,-.374),(right-left-.06,.174,.039),ORANGE*.78,.007)
        for edge in (left+.176,right-.228):
            for j in range(3):
                u=edge+(j-1)*.091
                a.face([(u,1.891,-.3947),(u+.079,2.003,-.3947),(u+.121,2.003,-.3947),(u+.042,1.891,-.3947)],CREAM*.81)
        a.mark(PAINT,t+.047,.912)
        for x in (left+.071,right-.071):
            a.case((x,1.947,-.398),(.043,.179,.016),HEAD,.004)
            for y in (1.894,1.99):
                a.rod((x,y,-.397),(x,y,-.413),.012,ZINC,6)
        a.mark(METAL,t+.047,.912)
        # Point ties restrain both margins. The safety mesh has a softer
        # catenary between them and more freedom in the wind at mid-height.
        start,stop=.182+i*.219,.82-i*.027
        pitch=(right-left-.114)/12
        for j in range(13):
            x=left+.057+j*pitch
            for y,h in [(1.955,1.88),(2.952,3.026)]:
                a.rod((x,h,-.39),(x,y,-.433),.006,ZINC,5)
                a.rod((x,y,-.433),(x,h,-.414),.005,RED*.54,5)
                a.rod((x,y,-.417),(x,y,-.441),.011,STEEL,8)
        a.mark(METAL,start,stop)
        def net(x,u):
            arc=sin(pi*u)
            slack=sin(tau*(x-left-.057)/pitch/2.)**2
            return (x,1.947+1.016*u-.024*slack-.019*arc*cos(5.*x),
                    -.426-.015*slack-(.036+.034*cos(6*x+2.1*u))*arc)
        xs_net=np.linspace(left+.057,right-.057,49)
        rows=np.linspace(0.,1.,13)
        knots=np.array([[net(x,v) for x in xs_net] for v in rows])
        dye=.69+.11*np.sin(xs_net*4.13)+.08*np.cos(xs_net*11+rows[:,None]*3.11)
        cloth_grid(a,knots,ORANGE,dye)
        a.mark(MESH,start,stop)
        for u in (0.,.978):
            trim=np.array([[net(x,v) for x in xs_net] for v in (u,u+.022)])
            cloth_grid(a,trim-[0.,0.,.005],RED,.94)
        a.mark(CANVAS,start,stop)
    # Free-standing access ladder, offset ties and stacked supplies.
    for x in [1.729,2.181]:
        a.beam((x,.016,-1.137),(x,2.872,-.291),.047,.079,ZINC)
        a.case((x,.034,-1.135),(.095,.056,.089),DARK,.006)
        a.case((x,2.869,-.29),(.079,.041,.055),RED,.004)
        for h in (1.37,1.429,1.478):
            a.beam((x,h,-1.153+.846*h/2.88),(x,h+.032,-1.143+.846*h/2.88),.053,.084,GOLD)
    for i in range(10):
        y=.153+i*.267
        z=-1.137+.846*y/2.88
        a.rod((1.721,y,z),(2.188,y,z),.022,STEEL,9)
        for x in (1.724,2.186):
            a.rod((x-.039,y,z),(x+.039,y,z),.028,HEAD,9)
        a.beam((1.772,y+.020,z),(2.134,y+.020,z),.007,.021,ZINC*.91)
    a.mark(METAL,.202,.887)
    for x in [-2.58,0.,2.58]:
        for h in [.371,.829]:
            a.case((x,h,-.423),(.073,.212,.071),ORANGE,.007)
    a.mark(PAINT,.153,.916)
    a.save('platform')


def stations():
    # Matched trestles and a source rack on the other end of the carry path.
    for job in ['bench','rack']:
        a=Batch()
        for s in [-1,1]:
            x=s*.494
            for z in [-1,1]:
                a.beam((x,.025,z*.247),(x,.782,z*.091),.071,.061,WOOD*.75)
                a.case((x,.023,z*.247),(.109,.049,.078),SHALE,.005)
            a.case((x,.785,0.),(.095,.087,.523),WOOD,.006)
            a.case((x,.263,0.),(.055,.072,.407),WOOD*.882,.005)
        a.case((0.,.368,0.),(1.086,.088,.05),WOOD*.876,.008)
        for i in range(4):
            a.case((.0,.855,(i-1.5)*.114),(1.419,.058,.109),WOOD*(.75+.054*i),.003)
        if job=='rack':
            for i in range(2):
                a.case((.0,.914,(i-1.)*.114),(1.276,.061,.111),WOOD*.91,.004)
        else:
            # The front piece stays in place for the worker while the next arrives.
            a.case((-.019,.914,.114),(1.26,.06,.135),WOOD*.87,.003)
        a.mark(OAK)
        fittings(a,job)
        a.save(job,2.)
