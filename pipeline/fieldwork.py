"""[FICTIONAL] Rainshadow field kit, work crews, scaffolding and occupied lots.
Build with python -B pipeline/fieldwork.py. No runtime generator or network access.
"""
from pathlib import Path
from math import pi, sin, cos, atan2
import sys
import struct
import numpy as np
from scipy.spatial.transform import Rotation
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT / 'pipeline' / 'column'))
from detail import Detail,rgb
from export import visibility
from drape import cloth_grid, satchel, WEB, KHAKI, MOSS, SHALE
from workshop import hamper
OUT = ROOT / 'assets' / 'fieldwork'
OUT.mkdir(parents=True,exist_ok=True)

STEEL, ZINC, BLACK, GOLD, WOOD, ROPE, RED, CREAM, ORANGE, CLOTH = map(
    rgb,['615f59','a3a097','252424','d9a62b','aa8254','8b775b','ad402b','d5d2bc','e96422','686350'])
METAL, CANVAS, OAK, PAINT, MESH = range(5)


class Batch(Detail):
    def __init__(self):
        super().__init__()
        self.last = 0
        self.tags = []

    def mark(self, surface=METAL, start=0., end=2.):
        for p in self.parts[self.last:]:
            self.tags.append(np.tile([surface,start,end],(len(p.position),1)))
        self.last=len(self.parts)

    def beam(self,a,b,w,d,color):
        # Extruded tie with rolled top corners. Long axis along local X.
        axis=np.subtract(b,a)
        length=np.linalg.norm(axis)
        x=axis/length
        z=np.cross(x,[0,1,0] if abs(x[1])<.96 else [0,0,1])
        z/=np.linalg.norm(z)
        self.case(np.add(a,b)*.5,(length,w,d),color,min(w,d)*.126,np.stack([x,np.cross(z,x),z]).T)

    def save(self,name,scale=1.):
        self.mark()
        xyz=np.vstack([p.position for p in self.parts]).astype('f')
        normal=np.vstack([p.normal for p in self.parts]).astype('f')
        offset=np.cumsum([0]+[len(p.position) for p in self.parts[:-1]])
        tri=np.vstack([p.faces+n for p,n in zip(self.parts,offset)]).astype('i')
        shade=visibility(xyz*scale,normal,tri)[:,None]
        pigment=np.vstack(self.colours)*(.24+.76*shade)
        tags=np.vstack(self.tags)
        colors=np.c_[np.sqrt(np.clip(pigment,0,1)),np.ones(len(xyz))]
        uv=np.c_[tags[:,0],shade]
        with (OUT/(name+'.bin')).open('wb') as file:
            file.write(struct.pack('<II',len(xyz),tri.size))
            for arr in (xyz,normal,uv,tags[:,1:],colors):
                assert len(arr)==len(xyz) and np.isfinite(arr).all()
                file.write(arr.astype('<f4').tobytes())
            file.write(tri[:,::-1].astype('<u4').tobytes())
        print(name,len(tri),flush=True)


def carry(variant):
    # A single decorative carry silhouette in chest coordinates. No animation
    # channels, separate functional components or connection to gameplay.
    a=Batch()
    color=[rgb('393b36'),rgb('504f3b'),rgb('31332e'),rgb('483e33')][variant]
    broad=[.073,.079,.069,.076][variant]
    tone=rgb(['827257','696442','555343','795944'][variant])
    profile=[(-.477,.011),(-.477,.044),(-.325,.045),(-.304,.071),(.082,.071),
             (.12,.052),(.263,.042),(.286,.068),(.375,.057),(.377,-.074),
             (.285,-.067),(.24,-.019),(.105,-.027),(.136,-.142),(.091,-.15),
             (.044,-.058),(-.053,-.059),(-.078,-.172),(-.165,-.161),(-.14,-.035),
             (-.302,-.038),(-.342,.007)]
    # Triangulate the single concave art outline, preserving all recesses.
    shape=np.array(profile)
    def signed(a,b,c):
        v,w=b-a,c-a
        return v[0]*w[1]-w[0]*v[1]
    ids=list(reversed(range(len(shape))))
    faces=[]
    while len(ids)>2:
        for i,j in enumerate(ids):
            tri=[ids[i-1],j,ids[(i+1)%len(ids)]]
            x,y,z=shape[tri]
            if signed(x,y,z)<=0: continue
            if any(min(signed(x,y,shape[k]),signed(y,z,shape[k]),signed(z,x,shape[k]))>=0 for k in ids if k not in tri):
                continue
            faces.append(tri)
            ids.pop(i)
            break
        else: raise ValueError('outline cannot close')
    for sign in [-1,1]:
        for tri in faces:
            verts=np.c_[shape[tri],np.full(3,sign*broad*.5)]
            a.face(verts[::sign],color)
    edge=np.c_[shape,np.full(len(shape),-broad*.5)]
    a.loft(edge[::-1],(edge+[0,0,broad])[::-1],color*.81)
    a.case((-.034,.013,0),(.503,.093,broad+.004),color,.009)
    a.case((.142,.027,0),(.241,.042,broad*.89),color*.89,.006)
    a.case((.039,.088,0),(.11,.057,broad*.74),BLACK,.011)
    a.case((.029,.119,0),(.102,.011,broad*.82),STEEL,.003)
    for side in (-1,1):
        a.case((-.221,.009,side*(broad*.5+.004)),(.168,.07,.018),tone,.006)
        for j in range(7):
            a.case((-.282+j*.02,.011,side*(broad*.5+.014)),(.009,.06,.004),tone*.58,.001)
        for x in [-.034,.086,.307]:
            a.rod((x,.009,side*.031),(x,.009,side*.046),.005,STEEL,6)
    a.mark(PAINT)
    pts=[(.293,.047,.023),(.206,.114,.082),(.139,.177,.129),(.045,.158,.158),(-.019,.136,.16),
         (-.164,.119,.156),(-.239,.042,.048),(-.269,-.016,.037)]
    for p,q in zip(pts,pts[1:]):
        a.beam(p,q,.033,.008,WEB)
    a.mark(CANVAS)
    a.save('carry%d'%variant,4.)


def scout():
    # [FICTIONAL] Printed paper faces the reader (+Z). The outside is a
    # fabric wrap with reinforced corners, a spine and a small closing loop.
    a=Batch()
    for s in [-1,1]:
        tilt=Rotation.from_euler('y',-s*.116).as_matrix()
        center=np.array([.11*s,0.,0.])
        def at(x,y,z): return center+tilt@np.array([x,y,z])
        a.case(center,(.221,.282,.013),WEB,.005,tilt)
        a.case(at(0.,0.,-.007),(.199,.26,.006),KHAKI*.71,.003,tilt)
        for y in [-.127,.127]:
            a.case(at(0.,y,-.012),(.204,.006,.004),WEB*.6,.001,tilt)
        for x in [-.102,.102]:
            a.case(at(x,0.,-.012),(.007,.25,.004),WEB*.52,.001,tilt)
        for y in [-.11,.11]:
            a.case(at(s*.086,y,-.012),(.037,.042,.005),CLOTH,.002,tilt)
        if s>0:
            a.case(at(-.04,-.023,-.013),(.014,.212,.005),MOSS*.68,.001,tilt)
            a.case(at(-.04,.065,-.017),(.021,.012,.005),ZINC*.41,.001,tilt)
        a.case(at(0.,0.,.008),(.211,.267,.004),CREAM*.9,.0015,tilt)
        # Small irregular folds, shaded fields and a winding strip of blue.
        x,y=np.meshgrid(np.linspace(-.104,.104,34),np.linspace(-.132,.132,39),indexing='ij')
        z=.012+.0018*np.sin(40*x+7*y)**2+.0013*np.abs(np.sin(29*y))+.002*np.cos(34*y)*(x/.104)**6
        xyz=np.stack([x,y,z],-1)@tilt.T+center
        cloth_grid(a,xyz,CREAM,1.)
        u=x+.11*s
        colour=np.where((np.cos(49*u+np.sin(y*16))+np.sin(29*y+11*u)>.52)[...,None],
                        rgb('a6b191'),rgb('dfd7b8'))
        water=np.abs(y+.067*np.sin(u*22)+.009*np.sin(88*u))<.005
        colour[water]=rgb('709697')
        colour[(np.arange(x.shape[0])[:,None]%8==1)|(np.arange(x.shape[1])%10==1)]*=.69
        colour[(np.abs(x)>.096)|(np.abs(y)>.122)]=CREAM
        a.colours[-1]=colour.reshape(-1,3)
    a.rod((0.,-.141,-.013),(0.,.141,-.013),.011,rgb('524b37'),8)
    a.mark(CANVAS)
    a.save('folio',4.)


def rollpack():
    a=Batch()
    from drape import roll
    roll(a,a,(.0,.02,.0),.612,.118,rgb('4e5944'),0.)
    a.mark(CANVAS)
    for s in (-1.,1.):
        a.case((s*.167,.00,.083),(.042,.105,.046),KHAKI,.008)
        a.case((s*.167,-.039,.1),(.033,.027,.019),STEEL,.004)
    a.save('roll',3.)
    a=Batch()
    a.case((0,-.041,0),(.503,.284,.261),rgb('706b46'),.022)
    a.case((0,.056,0),(.511,.098,.271),rgb('82784e'),.017)
    for sign in (-1,1):
        a.case((.17*sign,-.052,0),(.038,.296,.278),WEB,.005)
        a.case((.17*sign,.016,-.143),(.046,.052,.016),STEEL,.004)
        a.case((.17*sign,.01,-.154),(.02,.032,.012),SHALE,.003)
    a.case((.0,-.076,-.133),(.172,.057,.01),rgb("bfb181"),.003)
    for j in range(7):
        a.case((.016*(j-3),-.077,-.141),(.011,.025,.007),WEB,.003)
    a.mark(PAINT)
    a.save("case",3.)


def baggage(medic):
    a=Batch()
    if medic:
        satchel(a,a,(0,-.163,.0),(.395,.235,.219),rgb('7e4330'),0.,0.)
        a.mark(CANVAS)
        for x in (-.114,.114):
            a.case((x,-.163,-.115),(.03,.209,.012),CREAM,.003)
        for s in (-1,1):
            a.beam((0,-.106,-.124),(.059*s,-.178,-.124),.021,.012,CREAM)
    else:
        a.case((0,-.151,0),(.403,.217,.229),WEB,.023)
        a.case((0,-.096,0),(.418,.082,.238),rgb('bd8126'),.014)
        for sign in (-1,1):
            a.case((.143*sign,-.159,0),(.036,.226,.245),SHALE,.006)
            a.case((.143*sign,-.114,-.132),(.03,.063,.016),ZINC,.004)
        a.case((0,-.159,-.117),(.116,.045,.011),CREAM,.003)
        a.case((0,-.159,-.124),(.089,.026,.008),WEB,.002)
    a.mark(PAINT)
    for x in [-.087,.087]:
        a.rod((x,-.083,0),(x,0,0),.011,BLACK,7)
    a.rod((-.087,0,0),(.087,0,0),.016,BLACK,9)
    a.save('aid' if medic else 'toolbox',4.)


def ppe():
    # Visor with an oval crown over the original helmet and a short turned lip.
    a=Batch()
    # Rolled brim, shaped crown, raised ribs, nape clasp and reflective tape.
    # Use a shared strip for each curved shell and a crease at the tape.
    angles=np.arange(40)*2*pi/40
    def ring(level,r,bias=0.):
        bill=np.maximum(0.,np.sin(angles))**5
        return np.c_[.152*r*np.cos(angles),level-.017*bias*bill,
                     -.18*r*np.sin(angles)-.013-.034*bill*bias]
    def shell(rings,color):
        xyz=np.stack([ring(*values) for values in rings])
        # The crown rises toward +Y, with a pressed lip at the edge.
        cloth_grid(a,xyz[:,::-1,:],color,1.,True)
    shell([(.076,.952),(.078,1.049),(.082,1.128,1.)],SHALE*.78)
    shell([(.082,1.128,1.),(.086,1.14,1.),(.092,1.124,.97),(.103,1.008,.23),(.114,1.)],ORANGE*.91)
    shell([(.114,1.),(.117,1.003),(.13,.988),(.132,.976)],CREAM*.92)
    shell([(.132,.976),(.147,.964),(.173,.912),(.197,.808),(.213,.691),
           (.226,.462),(.232,.247),(.234,.004)],ORANGE*.897)
    for x in [-.046,0.,.046]:
        profile=[(-.136,.195),(-.113,.212),(-.091,.222),(-.051,.233),
                 (.002,.236),(.061,.228),(.09,.218),(.107,.203)]
        # The ribs follow the dome and disappear into the brim.
        profile=np.array(profile)
        profile[:,1]-=.007*abs(x)/.046
        for (z,y),(p,q) in zip(profile,profile[1:]):
            a.beam((x,y,z),(x,q,p),.009,.014,ORANGE*.959)
    for sign in [-1,1]:
        a.case((.149*sign,.119,-.026),(.008,.032,.058),SHALE,.003)
        a.case((.154*sign,.12,-.026),(.007,.016,.036),ZINC,.003)
        for j in range(3):
            a.case((.147*sign,.153,-.023+.017*j),(.006,.011,.006),SHALE,.002)
    a.case((0.,.094,.171),(.082,.034,.021),SHALE,.006)
    a.case((0.,.093,.182),(.028,.025,.009),STEEL,.003)
    a.mark(PAINT)
    a.save('helmet',3.)
    # Contoured high-visibility bib. The shoulder bands join the rear panel
    # above the collar, then wrap around the short pouch on the shirt back.
    a=Batch()
    def jacket(u,v,back):
        radius=.197 if back else .162
        x=u*radius
        y=v+.005*sin(u*4.2+v*32.)
        amount=abs(u)
        wave=.0037*sin(u*26.+v*19.)+.0027*cos(u*8.-v*17.)+.0042*sin(11.*u-28.*v)*cos(v*17.)
        if back:
            z=np.interp(v,[-.179,-.09,-.047,.049,.13,.178],[.172,.206,.24,.239,.216,.193])
            return (x,y,z-.098*amount**3+wave)
        z=np.interp(v,[-.179,-.074,.016,.053,.18],[.247,.242,.263,.283,.276])
        return (x,y,-z+.015*amount**2+wave)
    for back in [True,False]:
        v=[-.172,-.16,-.127,-.117,-.084,-.072,-.051,-.019,-.01,.004,.049,.083,.122,.164,.171]
        for j,(y0,y1) in enumerate(zip(v,v[1:])):
            for i in range(32):
                u0=i/16.-1.
                u1=u0+1./16.
                color=CREAM if j in (3,6) else (ORANGE*.58 if j in (0,13) else ORANGE*.932)
                if not back and i in (15,16):
                    color=ORANGE*.54
                if abs(u0)>.84 and j>10: continue
                corners=[jacket(u,v,back) for u,v in [(u0,y0),(u1,y0),(u1,y1),(u0,y1)]]
                a.face(corners if back else corners[::-1],color*(.95+.041*cos(i*.64)))
    for side in [-1.,1.]:
        route=[(.113,.093,-.286),(.122,.169,-.283),(.133,.236,-.217),(.139,.276,-.138),
               (.144,.28,-.011),(.144,.278,.087),(.143,.229,.152),(.127,.132,.207)]
        for start,end in zip(route,route[1:]):
            for lo,hi,c in [(-.037,-.016,ORANGE),(-.016,.016,CREAM),(.016,.037,ORANGE)]:
                corners=[]
                for extent,(x,y,z) in [(lo,start),(hi,start),(hi,end),(lo,end)]:
                    corners.append(((x+extent)*side,y-extent*.23,z))
                a.face(corners,c)
        for h in [-.118,-.028]:
            points=[(.157,h,-.227),(.183,h,-.141),(.19,h,.055),(.186,h,.118)]
            for p,q in zip(points,points[1:]):
                a.beam(np.array(p)*[side,1.,1.],np.array(q)*[side,1.,1.],.035,.009,ORANGE*.73)
    # Narrow bound edges and pocket flaps. Fold irregularities follow the
    # edge all the way across the high-visibility bands.
    for back in [True,False]:
        for u in [-.96,.96]:
            for v0,v1 in zip(v[:11],v[1:12]):
                p=np.array(jacket(u,v0,back))
                q=np.array(jacket(u,v1,back))
                a.beam(p,q,.005,.009,ORANGE*.68)
        for h in [-.165,-.076,.004]:
            for j in range(20):
                p=np.array(jacket(.098*j-.98,h,back))
                q=np.array(jacket(.098*j-.882,h,back))
                bias=.002 if back else -.002
                a.beam(p+[0.,0.,bias],q+[0.,0.,bias],.003,.004,CLOTH*.79)
    a.mark(CANVAS)
    for side in [-1,1]:
        a.case((.121*side,.127,-.291),(.069,.022,.011),SHALE,.003)
        a.case((.121*side,.13,-.297),(.041,.011,.006),STEEL,.002)
    a.save('vest',3.)


def timber():
    a=Batch()
    a.case((0.,0.,0.),(1.276,.065,.122),WOOD,.004)
    for x in (-.516,.516):
        for z in (-.03,.03): a.rod((x,.031,z),(x,.034,z),.005,BLACK,6)
    a.mark(OAK)
    a.save('timber',2.)
    a=Batch()
    a.case((0.,.076,0.),(.032,.347,.036),WOOD*.712,.007)
    a.mark(OAK)
    a.case((0.,.226,0.),(.174,.059,.056),STEEL,.009)
    a.case((0.,-.011,0.),(.039,.174,.048),BLACK,.006)
    a.save('mallet',4.)


def scaffold():
    # Prefabricated paired bays. Individual parts enter and leave by course.
    a=Batch()
    xs=[-2.58,0.,2.58]
    for i,x in enumerate(xs):
        t=.045+.035*i
        for z in [-.397,.397]:
            a.case((x,.039,z),(.296,.115,.292),WOOD*.77,.014)
            a.rod((x,.011,z),(x,.244,z),.054,SHALE)
            a.rod((x,.244,z),(x,3.109,z),.031,ZINC,8)
            for y in (.271,1.801,2.427,3.059):
                a.rod((x,y-.052,z),(x,y+.052,z),.052,STEEL)
                a.rod((x-.057,y,z),(x+.057,y,z),.019,GOLD)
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
        a.mark(METAL,t,.925-i*.008)
        for j in range(4):
            z=-.296+j*.195
            a.case((mid,1.822,z),(right-left-.063,.062,.185),WOOD*(.76+.057*j),.006)
            a.mark(OAK,t+.023*j,.91-.026*j)
        a.case((mid,1.945,-.374),(right-left-.06,.174,.039),ORANGE*.78,.007)
        a.mark(PAINT,t+.047,.912)
        for j in range(11):
            x0=left+.032+j*(right-left-.057)/11
            x1=x0+(right-left-.057)/11
            def end(x,y):
                return (x,y,-.423-.028*cos(x*6+y*2.1))
            a.face([end(x0,1.947),end(x0,2.963),end(x1,2.963),end(x1,1.947)],ORANGE*(.71+.214*sin(x0*3+.7)))
        a.mark(MESH,.182+i*.219,.82-i*.027)
    # Free-standing access ladder, offset ties and stacked supplies.
    for x in [1.729,2.181]:
        a.beam((x,.016,-1.137),(x,2.872,-.291),.047,.079,ZINC)
    for i in range(10):
        y=.153+i*.267
        z=-1.137+.846*y/2.88
        a.rod((1.721,y,z),(2.188,y,z),.022,STEEL,7)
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
                a.case((.015,.916,(i-1.)*.135),(1.276,.061,.122),WOOD*.91,.004)
        else:
            # The front piece stays in place for the worker while the next arrives.
            a.case((-.019,.914,.114),(1.26,.06,.135),WOOD*.87,.003)
        a.mark(OAK,.001,.989)
        for s in [-1,1]:
            for z in [-1.,1.]:
                a.case((s*.488,.617,z*.141),(.126,.107,.035),ZINC,.004)
                a.rod((s*.488,.617,z*.144),(s*.488,.617,z*.173),.016,STEEL,7)
        a.mark(METAL,.001,.989)
        a.save(job)


def supplies():
    a=Batch()
    for y in [.023,.138]:
        for i in range(5):
            a.case((0.,y,(i-2)*.195),(1.39,.038,.174),WOOD*(.82+i*.044),.004)
    for x in (-.528,0.,.528):
        a.case((x,.079,.0),(.136,.088,1.),WOOD*.71,.008)
    a.mark(OAK,.001,.974)
    rng=np.random.default_rng(438)
    for row in range(4):
        for i in range(4):
            p=(rng.uniform(-.026,.026),.195+.063*row,(i-1.5)*.209)
            a.case(p,(1.91,.059,.2),WOOD*rng.uniform(.77,1.12),.004)
        a.mark(OAK,.004,.873-row*.151)
    for j in range(3):
        x=.167+.386*j
        a.rod((x,.023,1.024),(x,.615,1.024),.176,RED if j==2 else ZINC,11)
        for y in [.133,.46,.605]:
            a.rod((x,y,1.024),(x,y+.019,1.024),.182,SHALE,12)
    a.mark(PAINT,.015,.941)
    for j in range(2):
        hamper(a,(-.571,.195+j*.374,1.024),(.752,.347,.557),KHAKI*.86)
        a.mark(OAK,.012,.728-j*.247)
    a.save('pallet')


def sacks():
    # [FICTIONAL] The visual courses fill one bag at a time. Slumped corners,
    # fabric highlights, folds and loose ends follow the flood relief studies.
    a=Batch()
    rng=np.random.default_rng(835)
    for layer in range(4):
        count=5-layer%2
        for i in range(count):
            length=.674
            center=(i-(count-1)*.5)*length+rng.uniform(-.018,.018)
            angle=rng.uniform(-.113,.113)
            flip=1 if rng.integers(2) else -1
            phase=rng.uniform(0.,6.)
            u=np.array([-1.,-.974,-.93,-.831,-.71,-.56,-.32,-.095,.13,.38,.56,.73,.861,.954,1.])[:,None]
            v=np.arange(16)[None,:]*(2*pi/16)
            # One end is gathered, the other is a turned and sewn edge.
            neck=np.clip((u-.64)/.36,0.,1.)
            base=np.clip((-u-.65)/.35,0.,1.)
            radius=np.maximum(.041,1.-u**6)**.305
            pinches=1.-.19*np.sin(v*5+phase+u*4)**4*(base+neck)
            fold=np.sin(u*13.+v*1.89+phase)
            wrinkle=np.sin(22.*u-4*v+phase)
            x=(u*length*.534+(.002+.018*(base+neck))*np.sin(3*v+phase))*flip
            y=np.sin(v)*radius*pinches*.126*(1.-.73*base**2-.35*neck)
            y+=.0063*fold+.006*wrinkle-.034*neck+.017*base+.016*np.sin(u*3.+phase)
            z=np.cos(v)*(.217*radius*pinches*(1.-neck*.592)+.138*base**2)
            z+=.011*fold+.008*np.cos(17*u+4*v+phase)+.016*np.sin(12*u+phase)*(neck+base)
            rotation=Rotation.from_euler('yx',[angle, rng.uniform(-.105,.105)]).as_matrix()
            pos=[center,.078+layer*.204,.031*layer+rng.uniform(-.036,.036)]
            xyz=np.stack([x,y,z*flip],axis=2)@rotation.T+pos
            dye=rng.choice([WEB,KHAKI*.82,MOSS,CLOTH,rgb('777862'),rgb('697064')])
            shading=1.+.17*wrinkle-.066*np.sin(u*32+phase+v*3)**2-.12*(base+neck)
            cloth_grid(a,xyz,dye,shading,True)
            for front in [0,8]:
                edge=xyz[:,front]
                sign=1 if front==0 else -1
                strip=np.stack([edge+[0.,.008,0.],edge+[0.,-.002,.009*flip*sign],edge+[0.,-.009,0.]],1)
                cloth_grid(a,strip,dye*.76,np.array([[.92,1.36,.66]]))
            top=xyz[-1].mean(0)
            a.rod(top,top+[.022*flip,.009,0.],.026,ROPE*.79,6)
            # Stitched lips at both ends, including the bit of slack over the knot.
            for j in [0,-1]:
                rim=xyz[j]
                c=rim.mean(0)
                edge=rim-c
                out=.012 if j==0 else .081
                final=c+edge*[.3,.14,1.11]+np.array([(-1 if j==0 else 1)*flip*out,.001 if j==0 else -.025,.004])
                if j==-1: final[:,2]+=np.sin(v[0])*.048
                cloth_grid(a,np.stack([rim,final]),dye*.9,1.,True)
                a.face([final[0],final[4],final[8],final[12]],dye*.68)
            a.mark(CANVAS,layer*.225+i*.035,1.5)
    a.save('parapet')

if __name__=='__main__':
    for v in range(4): carry(v)
    ppe()
    scout()
    rollpack()
    baggage(True)
    baggage(False)
    timber()
    scaffold()
    stations()
    supplies()
    sacks()
