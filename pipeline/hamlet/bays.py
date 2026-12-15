"""[FICTIONAL] Fit the exposed bays in a cut building.

The original mesh supplies wall spans, slab levels and the unbroken rear
plane. Coordinates below are in a room frame with the low corner at the
slab, +Y up, +Z away from the street. All of this geometry is art.
"""
from math import pi, sin, cos
from random import Random
import numpy as np

# Texture-array layer, shader finish group. 26 is the rough cut surface.
PAINT=(1,27)
WALL=(4,27)
WOOD=(6,28)
CLOTH=(1,29)
METAL=(3,30)
PAPER=(1,30)
SLATE=(4,30)
GLASS=(8,30)
BOARDS=(6,31)
TILES=(4,31)
MAT=(1,31)

def tone(code):
    # Hex values are sRGB. Carry linear light under the main wall
    # material's square-root vertex encoding.
    x=np.frombuffer(bytes.fromhex(code),dtype=np.uint8).astype(float)/255.
    return np.where(x<.04045,x/12.92,((x+.055)/1.055)**2.4)

PINE,TEAK,WALNUT,BLACK,IRON,SKY,WHITE,CREAM,BRASS,BRICK,BLUE,MOSS,BOOK,SLIP=map(tone,(
    'd6a878','995f37','66402e','302e2b','595d60','90a7a9','ebe6d8','dccba6','c89455',
    'a54d37','446574','818956','623f3b','c7b58c'))
WASH=list(map(tone,['d2c3a2','b5bbb1','a8bdba','ccc8b8','c4c0a2','e0c49f','c6b1a5','94a4a3','aec3bf']))
DYED=list(map(tone,['39505b','83734d','99563f','657366','98634b','54555c','537581','75443a']))
SPINES=list(map(tone,['7b4a2e','486466','653d38','ab8953','bc9153','9e703d','d3bf9b','575c51']))

# A row is one occupied floor, left to right as seen through the cut.
# The high sheds have no centre partitions and use a wider bay spacing.
PLAN={
    'estate':[('parlor','entry','kitchen'),('bed','dining','study'),('kitchen','hall','parlor'),('study','entry','bed')],
    'flats':[('kitchen','hall','dining'),('parlor','entry','bed'),('bed','study','kitchen')],
    'town':[('dining','entry','counter'),('study','hall','parlor'),('bed','entry','sewing')],
    'shop':[('produce','counter','shelves'),('sewing','entry','dining')],
    'plaza':[('shelves','counter','produce'),('dining','screen','divan')],
    'sand':[('pottery','hall','divan'),('bed','screen','sewing')],
    'adobe':[('divan','screen','pottery')],
    'lodge':[('stove','entry','dining'),('bunks','hall','bed')],
    'tin':[('bench','stores','lockers')],
    'timber':[('bunks','stove','joinery')],
    'birch':[('dining','stove','joinery'),('bed','entry','bunks')],
    'pine':[('joinery','entry','stove')],
    'stone':[('kitchen','entry','sewing')],
    'byre':[('stores','joinery','bench')],
    'lime':[('kitchen','stove','dining'),('study','entry','bed')],
    'chapel':[('pews','lectern','pews'),('shelves','hall','study')],
    'works':[('joinery','bench','stores')],
    'station0':[('files','entry','study'),('study','files','planning')],
    'station1':[('bunks','lockers','bunks')],
    'station2':[('lockers','bench','shelves')],
    'station3':[('stores','planning','bench')],
}
SHEDS={'works','station2','station3'}
WARM={'timber','birch','lodge','pine','tin','byre','station1'}
SUN={'adobe','plaza','sand'}

def rot(a):
    c,s=cos(a),sin(a)
    return np.array([[c,0.,-s],[0.,1.,0.],[s,0.,c]])

AXES=np.eye(3)

class Furniture:
    """A compact polygon emitter. The shell and fall use the same faces."""
    def __init__(self,mesh,seed):
        self.mesh=mesh
        self.r=Random(seed)
        self.origin=np.zeros(3)
        self.frame=AXES
        self.stage=.5

    def use(self,p,angle=0.):
        self.origin=np.array(p,float)
        self.frame=rot(angle)

    def face(self,xyz,material,color):
        points=np.asarray(xyz)@self.frame+self.origin
        u=points[1]-points[0]
        n=np.cross(u,points[-1]-points[0])
        length=np.linalg.norm(n)
        if length<.000002: return
        n=n/length
        u=u/np.linalg.norm(u)
        v=np.cross(n,u)
        data=np.empty((len(points),14))
        data[:,:3]=points
        data[:,3:6]=n
        if material==WALL:
            data[:,6]=(points[:,0]-self.ox)/self.w+.5
            data[:,7]=(points[:,1]-self.y)/self.h
        elif material in (TILES,BOARDS):
            data[:,6:8]=points[:,[0,2]]
        else:
            data[:,6]=points@u
            data[:,7]=points@v
        data[:,8:10]=material
        data[:,10:13]=np.sqrt(np.clip(color,0,1))
        data[:,13]=self.stage
        self.mesh.push(data)

    def solid(self,center,axes,material,color):
        for i in range(3):
            a=axes[i]
            u=axes[(i+1)%3]
            v=axes[(i+2)%3]
            for sign in (-1.,1.):
                p=center+sign*a
                w=v*sign
                shade=1. if i!=1 else (.57 if sign<0 else 1.05)
                self.face([p-u-w,p+u-w,p+u+w,p-u+w],material,color*shade)

    def box(self,x,y,z,w,h,d,material,color,angle=0.):
        self.solid(np.array([x,y,z]),np.array([[w],[h],[d]])*.5*rot(angle),material,color)

    def beam(self,p,q,w,h,material,color):
        u=np.asarray(q)-p
        if np.linalg.norm(u)<1.e-5: return
        c=p+u*.5
        v=np.cross(u,AXES[np.abs(u).argmin()])
        v/=np.linalg.norm(v)
        n=np.cross(u/np.linalg.norm(u),v)
        self.solid(c,[u*.5,v*(w*.5),n*(h*.5)],material,color)


    def soften(self,first,cosine):
        # Keep the true perimeter of a fold or spun vessel. Blend the
        # incident normals between adjacent faces up to a crease angle.
        points=self.mesh.pts[first:]
        adjacency={}
        for face in points:
            for p in face: adjacency.setdefault(tuple(p[:3]),[]).append(p[3:6].copy())
        for face in points:
            for p in face:
                neighbours=adjacency[tuple(p[:3])]
                normals=[n for n in neighbours if n@p[3:6]>cosine]
                v=np.sum(normals,axis=0)
                p[3:6]=v/np.linalg.norm(v)

    def lathe(self,x,y,z,profile,material,color,sides=12,cap=True):
        first=len(self.mesh.pts)
        rings=[]
        for h,r in profile:
            rings.append(np.array([[x+r*cos(2*pi*i/sides),y+h,z+r*sin(2*pi*i/sides)] for i in range(sides)]))
        for lo,hi in zip(rings,rings[1:]):
            for i in range(sides):
                self.face([lo[i-1],hi[i-1],hi[i],lo[i]],material,color)
        if sides>=8: self.soften(first,.701)
        if cap:
            self.face(rings[-1][::-1],material,color*1.03)
            self.face(rings[0],material,color*.59)

    def pad(self,x,y,z,w,h,d,color,angle=0.):
        # Soft edges with a shallow crown, sewn perimeter and one
        # pressed-down corner. Corner positions remain joined at bends.
        first=len(self.mesh.pts)
        rings=[]
        turns=rot(angle)
        shift=self.r.random()*6.28
        for scale,level in ((.83,-.46),(1.,-.27),(1.,.17),(.917,.414),(.66,.505)):
            ring=[]
            for i,(a,b) in enumerate(((-.426,-.50),(.417,-.50),(.50,-.42),(.50,.414),(.423,.50),(-.42,.50),(-.50,.416),(-.50,-.412))):
                v=level+.069*sin(shift+i*1.833)
                ring.append(np.array([a*w*scale,h*v,b*d*scale])@turns+[x,y,z])
            rings.append(ring)
        for k,(lo,hi) in enumerate(zip(rings,rings[1:])):
            for i in range(8):
                tint=color*(.78,.97,1.,1.08)[k]
                self.face([lo[i-1],hi[i-1],hi[i]],CLOTH,tint)
                self.face([lo[i-1],hi[i],lo[i]],CLOTH,tint)
        for ring,tint in [(rings[-1][::-1],color),(rings[0],color*.62)]:
            middle=np.mean(ring,axis=0)
            for i in range(8): self.face([middle,ring[i-1],ring[i]],CLOTH,tint)

        self.soften(first,.514)

    def drape(self,x,y,z,w,depth,drop,color,angle=.0):
        # Top cloth sweeps over a real edge, with transverse folds
        # strengthening towards the hem. Face both sides of the fold.
        cross=rot(angle)
        phase=self.r.uniform(-pi,pi)
        rng=self.r
        waves=[rng.uniform(-.007,.008) for _ in range(11)]
        rows=[]
        for along,sag in ((.5,0.),(.12,0.),(-.46,0.),(-.5,.063),(-.525,.26),(-.53,.71),(-.534,1.)):
            row=[]
            for i in range(11):
                u=i*.1
                fold=sin(phase+u*17.42)+.6*cos(u*38.81+phase)
                lift=waves[i]+.009*fold
                v=[(u-.5)*w,lift-sag*drop*(.919+.069*cos(phase+u*6.44)),along*depth+fold*.041*sag]
                row.append(np.array(v)@cross+[x,y,z])
            rows.append(row)
        for j,(a,b) in enumerate(zip(rows,rows[1:])):
            for i in range(10):
                q=[a[i],a[i+1],b[i+1],b[i]]
                self.face(q,CLOTH,color*(.78 if j==5 else 1.))
                if j>=3: self.face(q[::-1],CLOTH,color*.7)

    def ledge(self,x,y,z,width,depth,color=PINE):
        self.box(x,y,z,width,.044,depth,WOOD,color)
        for sign in (-1,1):
            self.box(x+sign*width*.36,y-.095,z+depth*.39,.04,.176,.044,METAL,IRON)
            self.beam((x+sign*width*.36,y-.162,z+depth*.39),(x+sign*width*.36,y-.032,z-depth*.32),.022,.025,METAL,IRON)

    def books(self,x,y,z,length,scale=1.):
        x-=length*.5
        stop=x+length
        while x<stop-.06:
            h=self.r.uniform(.178,.34)*scale
            w=min(stop-x,self.r.uniform(.043,.104)*scale)
            d=.174*scale
            color=self.r.choice(SPINES)
            self.box(x+w*.5,y+h*.5,z,w,h,d,PAPER,color)
            if self.r.random()<.49:
                self.box(x+w*.5,y+h*.79,z-d*.5-.002,w*.791,.024,.006,PAPER,SLIP)
            x+=w+.004

    def print_frame(self,x,y,z,w,h,color):
        # A fallen fixing leaves a frame hanging at an angle.
        start=len(self.mesh.pts)
        self.box(x,y,z-.027,w,h,.036,WOOD,WALNUT)
        self.box(x,y,z-.053,w-.062,h-.062,.02,PAPER,CREAM)
        self.box(x,y,z-.067,w-.144,h-.15,.014,PAPER,color)
        # A torn landscape study, not text. Break the skyline into bands.
        for j in range(5):
            a=x+(j-2)*(w-.156)*.198
            tall=h*self.r.uniform(.136,.26)
            self.box(a,y-h*.28+tall*.5,z-.078,(w-.156)*.201,tall,.013,PAPER,MOSS*self.r.uniform(.42,1.03))

        if (self.j+self.n+len(self.key))%3==0:
            angle=.173 if self.j==0 else -.251
            c,s=cos(angle),sin(angle)
            shift=np.array([[c,s],[-s,c]])
            pivot=np.array([x+self.ox,y+self.y])
            for face in self.mesh.pts[start:]:
                face[:,:2]=(face[:,:2]-pivot)@shift+pivot
                face[:,3:5]=face[:,3:5]@shift

    def plant(self,x,y,z,scale):
        self.lathe(x,y,z,[(0.,.091*scale),(.19*scale,.141*scale),(.208*scale,.149*scale)],SLATE,BRICK)
        for j in range(9):
            angle=self.r.uniform(-pi,pi)
            direction=np.array([cos(angle),0,sin(angle)])
            side=np.array([direction[2],0.,-direction[0]])
            a=np.array([x,y+.188*scale,z])
            b=a+scale*(direction*.093+[0,self.r.uniform(.12,.27),0])
            c=b+scale*(direction*self.r.uniform(.056,.161)+[0,self.r.uniform(-.096,.138),0])
            q=[a,b-side*.033*scale,c,b+side*.033*scale]
            hue=MOSS*self.r.uniform(.32,.86)
            for tri in (q[:3],[q[0],q[2],q[3]]):
                self.face(tri,PAINT,hue)
                self.face(tri[::-1],PAINT,hue*.74)

    def chair(self,x,z,angle,up=True):
        matrix=rot(angle)
        def at(a,b,c):
            q=np.array([a,b,c])
            if not up: q=np.array([a,c+.264,.482-b])
            return q@matrix+[x,.015,z]
        wood=self.r.choice([TEAK,WALNUT,PINE])
        for u in (-1,1):
            for v in (-1,1):
                self.beam(at(.207*u,.0,.198*v),at(.171*u,.445,.177*v),.047,.041,WOOD,wood)
            self.beam(at(.168*u,.413,.171),at(.185*u,.883,.265),.049,.054,WOOD,wood)
        for y in (.686,.822):
            self.beam(at(-.194,y,.184+(y-.45)*.193),at(.194,y,.184+(y-.45)*.193),.081,.044,WOOD,wood)
        q=at(.0,.441,.0)
        self.box(*q,.441,.061 if up else .434,.429 if up else .061,WOOD,wood*1.12,angle)

    def desk(self,x,z,w,d,h=.754,wood=TEAK,angle=0.):
        self.box(x,h-.044,z,w,.088,d,WOOD,wood,angle)
        for u in (-1.,1.):
            for v in (-1.,1.):
                a,_,b=np.array([u*(w*.5-.064),0.,v*(d*.5-.064)])@rot(angle)
                self.box(x+a,h*.46,z+b,.079,h*.891,.079,WOOD,wood*.86,angle)
        self.box(x,h-.131,z,w-.091,.13,d-.121,WOOD,wood*.77,angle)

    def door(self,x,z,color):
        self.box(x,1.058,z-.053,1.03,2.092,.115,WOOD,WALNUT)
        self.box(x,1.058,z-.119,.902,2.045,.044,PAINT,BLACK*.28)
        tilt=self.r.uniform(-.036,-.33)
        dx=.421*(cos(tilt)-1.)
        c=x-.036+dx
        d=z-.168+.421*sin(tilt)
        self.box(c,1.057,d,.816,2.037,.058,WOOD,color,tilt)
        for y,h in ((.468,.632),(1.395,.924)):
            self.box(c+.039*sin(tilt),y,d-.039*cos(tilt),.65,h,.033,WOOD,color*.72,tilt)
        q=np.array([.301,0.,-.086])@rot(tilt)
        self.box(c+q[0],1.053,d+q[2],.147,.038,.043,METAL,BRASS,tilt)

    def papers(self,x,y,z,n,reach=.27):
        for i in range(n):
            xx=x+self.r.uniform(-reach,reach)
            zz=z+self.r.uniform(-reach*.58,reach*.58)
            c=self.r.choice([WHITE,SLIP,CREAM,WHITE])
            self.box(xx,y+.003*i+.008,zz,.152,.004,.217,PAPER,c*self.r.uniform(.64,.95),self.r.uniform(-1.,1.))

    def rack(self,x,z,w,h,supplies=False):
        color=IRON if supplies else WALNUT
        layer=METAL if supplies else WOOD
        for sign in (-1,1):
            self.box(x+sign*w*.49,h*.505,z,.058,h,.349,layer,color)
        self.box(x,h*.505,z+.176,w,h,.023,WOOD,color*.53)
        count=max(3,int(h/.396))
        for k in range(count+1):
            y=.05+k*(h-.08)/count
            self.box(x,y,z,w,.048,.369,layer,color*1.26)
            if k==count or self.r.random()<.21: continue
            if supplies or self.r.random()<.58:
                for j in range(3):
                    height=self.r.uniform(.159,.294)
                    self.box(x+(j-1)*w*.31,y+.026+height*.5,z-.011,w*.262,height,.267,
                             PAPER,self.r.choice([SLIP,SKY,TEAK,MOSS,PINE]))
                    self.box(x+(j-1)*w*.31,y+.05+height*.41,z-.148,w*.112,.066,.012,PAPER,WHITE)
            else: self.books(x,y+.023,z-.079,w*.78,1.09)

    def lamp(self,x,y,z,scale=1.):
        s=scale
        self.lathe(x,y,z,[(.0,.14*s),(.04,.154*s),(.06,.07*s)],METAL,IRON)
        self.box(x,y+.226*s,z,.025,.38*s,.025,METAL,BRASS)
        self.lathe(x,y+.35*s,z,[(0.,.193*s),(.22*s,.127*s)],CLOTH,CREAM,10)


class Bay(Furniture):
    def __init__(self,mesh,key,n,j,role,width,level,back,seed):
        super().__init__(mesh,seed)
        self.key,self.n,self.j,self.role=key,n,j,role
        self.shed=key in SHEDS
        self.stage=.48+n*.32/len(PLAN[key])
        if self.shed:
            a,b=[(-.365,-.17),(-.12,.12),(.155,.346)][j]
        else:
            a,b=[(-.5,-.156),(-.156,.156),(.156,.5)][j]
        self.ox=(a+b)*.5*width
        self.y=level
        self.w=(b-a)*width-(.241 if not self.shed else .052)
        self.d=back-.119
        self.use((self.ox,self.y,.0))
        self.z=(self.d+1.182)*.5
        self.h=3.17 if self.shed else 2.552
        self.wood=self.r.choice([TEAK,TEAK,PINE,WALNUT])
        self.felt=self.r.choice(DYED)
        self.paint=self.r.choice(WASH)
        if key in WARM:
            self.paint=self.r.choice([PINE,SLIP,WASH[0],WASH[4]])
        elif key in SUN:
            self.paint=self.r.choice([WASH[5],WASH[6],WASH[0],CREAM])
        if self.shed: self.paint=SKY*.54

    def floor(self,edge,knots):
        # Trace the cut with short runs of displaced flooring. The edge
        # is sampled from the same oblique courses as the exposed slab.
        room=self.role
        d=self.d
        tile=room in ('kitchen','produce','screen','pottery','counter','shelves','lockers','files') or self.key in SUN
        material=TILES if tile else BOARDS
        c=self.paint*.8 if tile else self.wood*1.39
        if self.shed: material,c=TILES,IRON
        left=-self.w*.5
        start=edge(self.ox+left,self.y+.021)
        # Include every change of slope in the cutter. Sampling a fixed
        # grid would occasionally bridge an actual gap in the slab.
        bends=knots(self.y+.021)-self.ox
        for right in [*(x for x in bends if left+.002<x<self.w*.5-.002),self.w*.5]:
            end=edge(self.ox+right,self.y+.021)
            a=[left,.019,start]
            b=[right,.019,end]
            self.face([a,[left,.019,d],[right,.019,d],b],material,c)
            self.face([a,b,[right,-.021,end],[left,-.019,start]],WOOD,WALNUT)
            left,start=right,end
        if self.shed: return
        # The underside, wainscot, wiring and skirting supply depth
        # in the dark end of the room, behind the surviving object.
        h=self.h
        self.box(.0,h*.5,d+.044,self.w+.059,h,.073,WALL,self.paint)
        self.box(.0,.088,d-.043,self.w,.147,.087,WOOD,self.wood*.65)
        self.box(.0,h-.079,d-.055,self.w,.081,.099,WOOD,PINE*.75)
        if self.key in WARM or room in ('entry','dining','pews','screen','lectern','hall'):
            self.box(.0,.521,d-.014,self.w,.912,.025,WOOD if self.key in WARM else PAINT,self.paint*.52)
            self.box(.0,.97,d-.061,self.w,.051,.065,WOOD,self.wood)
        if room in ('parlor','bed','bunks','entry','study','dining','divan','lectern'):
            self.box(.0,.033,self.z,self.w*.747,.022,min(2.4,d-1.08),MAT,self.felt,self.r.uniform(-.065,.065))

    def debris(self,edge):
        # Plaster chips, bits of wood, displaced paper on a supported floor.
        for i in range(self.r.randint(6,14)):
            x=self.r.uniform(-.414,.414)*self.w
            start=edge(x+self.ox,self.y)+.051
            z=self.r.uniform(start,min(self.d-.23,max(1.31,start+.26)))
            w=self.r.uniform(.047,.24)
            kind=self.r.random()
            h=self.r.uniform(.013,.068)
            self.box(x,.033+h*.5,z,w,h,w*self.r.uniform(.33,.89),SLATE if kind<.63 else WOOD,
                     self.r.choice([CREAM,SLIP,IRON,PINE])*.726,self.r.uniform(-1.22,1.22))
        if self.r.random()>.51:
            x=self.r.choice((-.41,.4))*self.w
            self.beam([x,.043,1.286],[.48*x,.19,self.z+.061],.047,.081,WOOD,PINE*.75)
        if self.j==1 and self.n%2==0: self.papers(.27,.032,1.34,5,.48)

    def parlor(self):
        w,d=self.w,self.d
        z=d-.798
        s=min(w*.615,2.26)
        x=-w*.062
        self.box(x,.253,z,s,.337,.864,WOOD,WALNUT)
        self.box(x,.596,z+.364,s,.704,.19,CLOTH,self.felt*.68)
        for sign in (-1,1):
            self.pad(x+sign*(s*.5-.087),.517,z,.236,.438,.876,self.felt)
            self.pad(x+sign*(s*.25-.036),.464,z-.066,s*.413,.233,.725,self.felt*1.19)
            self.pad(x+sign*(s*.25-.026),.744,z+.204,s*.448,.54,.262,self.felt*1.03)
        self.pad(x+s*.334,.656,z-.023,.345,.283,.367,CREAM,.28)
        self.drape(x-s*.25,.615,z-.131,.528,.56,.396,SLIP,.11)
        self.print_frame(x,1.706,d-.032,s*.65,.853,self.r.choice([SKY,SLIP,MOSS]))
        self.desk(.11,z-1.02,1.231,.611,.415,self.wood,.163)
        self.papers(.0,.42,z-1.02,4)
        self.lamp(w*.389,.026,z+.21,1.83)
        self.plant(-w*.398,.023,z-.409,1.29)

    def divan(self):
        w,d=self.w,self.d
        c=self.wood
        self.box(0.,.149,d-.535,w*.83,.292,.729,WOOD,c)
        for j in range(3):
            x=(j-1)*w*.256
            self.pad(x,.375,d-.541,w*.256,.204,.748,self.felt)
            self.pad(x,.574,d-.32,w*.231,.381,.296,self.r.choice([BRICK,CREAM,SKY]),self.r.uniform(-.18,.18))
        self.desk(.0,d-1.55,w*.39,.56,.343,WALNUT,-.134)
        self.lathe(.14,.35,d-1.51,[(0.,.085),(.117,.109),(.187,.064),(.22,.08)],METAL,BRASS,10)
        self.drape(w*.104,.499,d-.593,.317,.636,.447,BRICK,.111)
        self.ledge(.0,1.608,d-.154,w*.62,.184)
        for j in (-1,0,1):
            self.lathe(j*.379,1.633,d-.16,[(0.,.074),(.12,.13),(.21,.076),(.268,.053)],SLATE,
                       self.r.choice([BRICK,BLUE,WHITE]))

    def bed(self):
        w,d=self.w,self.d
        # Headboard against the back wall. In a short room it turns
        # across the room and the blanket hangs over the long edge.
        x=-w*.066
        length=min(2.04,d-1.476)
        cross=length<1.72
        if cross:
            width=min(2.06,w*.734)
            length=min(1.25,d-1.299)
        else: width=min(1.63,w*.553)
        z=d-.21-length*.5
        self.box(x,.226,z,width+.081,.263,length+.019,WOOD,self.wood)
        if cross: self.box(x-width*.5-.039,.602,z,.086,.979,length,WOOD,self.wood)
        else: self.box(x,.602,d-.155,width+.093,.979,.086,WOOD,self.wood)
        self.pad(x,.432,z,width,.222,length,CREAM)
        self.pad(x,.546,z-.057,width,.191,length*.778,self.felt)
        self.drape(x+width*.091,.671,z-length*.273,width*.73,length*.54,.512,self.felt*1.233,.083)
        if cross: self.pad(x-width*.351,.67,z,.47,.202,length*.68,WHITE,-.117)
        else:
            for sign in (-1.,1.): self.pad(x+sign*width*.231,.662,d-.477,width*.414,.191,.463,WHITE,sign*.098)
        a=x+width*.5+.32
        self.box(a,.293,d-.44,.42,.558,.473,WOOD,WALNUT)
        self.box(a,.507,d-.687,.314,.147,.064,WOOD,self.wood)
        self.lamp(a,.573,d-.437,.89)
        if not cross: self.print_frame(x,1.665,d-.035,.917,.581,SKY)

    def bunks(self):
        d=self.d
        w=min(self.w*.88,2.03)
        z=d-.656
        for x in [-w*.5,w*.5]:
            for side in [-.481,.481]:
                self.box(x,1.047,z+side,.095,2.063,.079,WOOD,PINE)
        for i,h in enumerate([.412,1.476]):
            self.box(.0,h-.102,z,w,.154,.951,WOOD,TEAK)
            self.pad(.0,h+.048,z,w*.967,.191,.926,SLIP)
            self.pad(-w*.343,h+.178,z,.472,.147,.716,CREAM,-.116)
            self.drape(.131,h+.186,z-.091,w*.467,.781,.442 if not i else .318,self.felt*1.48,.037)
        for i in range(4): self.box(w*.363,.275+.342*i,z-.566,.427,.056,.079,WOOD,PINE)
        for s in [-1,1]:
            self.box(w*.363+.207*s,.846,z-.577,.057,1.696,.065,WOOD,PINE)
        self.box(.0,1.872,z-.486,w,.097,.061,WOOD,PINE)

    def dining(self):
        z=self.z-.027
        w=min(self.w*.542,1.526)
        self.desk(.037,z,w,.882,.761,self.wood,.073)
        self.drape(.061,.788,z-.061,w*.754,.846,.323,WHITE,.094)
        self.plant(.08,.802,z,.77)
        self.chair(-w*.5-.161,z-.121,1.48)
        self.chair(w*.5+.135,z+.042,-1.53)
        if self.d>3.55: self.chair(.312,z-.747,2.92,False)
        self.ledge(-.11,1.546,self.d-.189,1.69,.257,TEAK)
        for i in range(4):
            self.lathe(.38*i-.69,1.573,self.d-.221,[(0.,.087),(.182,.098)],SLATE,self.r.choice([WHITE,BRICK,SKY]))

    def kitchen(self):
        d=self.d
        side=-1. if self.r.random()<.5 else 1.
        w=min(3.47,self.w-.18)
        x=side*(-w*.5+.396)
        self.box(x,.977,d-.535,.711,1.932,.736,METAL,SLIP*.7)
        for y,h in [(.668,1.247),(1.612,.603)]:
            self.box(x,y,d-.964,.726,h,.099,METAL,CREAM)
            self.box(x+.252*side,y,d-1.021,.044,h*.47,.048,METAL,IRON)
        x=.385*side
        span=w-.78
        self.box(x,.493,d-.46,span,.893,.687,WOOD,WALNUT)
        self.box(x,.943,d-.46,span+.037,.081,.744,SLATE,WHITE)
        c=BRICK if self.n%2==0 else BLUE
        for j in range(4):
            left=x+span*(j/4.-.375)
            self.box(left,.478,d-.826,span*.25-.022,.817,.05,PAINT,c*self.r.uniform(.83,1.109))
            self.box(left,.786,d-.861,.121,.033,.031,METAL,BRASS)
            if j==0: continue
            self.box(left,1.947,d-.297,span*.25-.017,.697,.406,WOOD,self.r.choice([self.wood,PINE]))
            self.box(left,1.678,d-.527,.117,.021,.052,METAL,IRON)
        self.box(x+.181,1.,d-.521,span*.247,.034,.442,METAL,IRON)
        self.lathe(x+.167,1.024,d-.533,[(0.,.146),(.167,.154),(.198,.123)],METAL,BLACK,10)
        self.lathe(x-.274,.99,d-.436,[(0.,.083),(.245,.079)],SLATE,SKY)
        if d>3.26: self.chair(x-.16,d-1.758,.433,False)
        if self.w>3.82: self.plant(-self.w*.421,.021,d-1.518,1.36)

    def study(self):
        d=self.d
        x=-self.w*.154
        z=d-.985
        self.rack(self.w*.282,d-.327,self.w*.291,2.063)
        self.desk(x,z,1.672,.685,.759,self.wood,.066)
        self.chair(x+.027,max(z-.593,1.814),-2.81,self.n%2==0 or d<3.25)
        self.papers(x-.162,.76,z,7,.514)
        self.lamp(x+.582,.774,z,.953)
        self.print_frame(x,1.63,d-.064,.791,.834,SLIP)

    def planning(self):
        z=self.z
        self.desk(.0,z,self.w*.72,.962,.804,self.wood,-.151)
        self.papers(.0,.809,z,12,.764)
        self.chair(-.447,z-.787,-2.624)
        self.chair(.572,z+.694,-.355,False)
        self.print_frame(.0,1.756,self.d-.07,self.w*.64,1.131,SKY)
        self.lamp(.724,.815,z,.757)

    def sewing(self):
        d=self.d
        z=d-.901
        self.desk(-.221,z,1.726,.693)
        self.box(-.111,.796,z,.676,.082,.366,METAL,IRON)
        self.box(.117,1.026,z,.154,.368,.215,METAL,BLACK)
        self.box(-.087,1.188,z,.61,.139,.139,METAL,BLACK)
        self.box(-.341,1.054,z,.081,.215,.102,METAL,BLACK)
        self.drape(-.672,.813,z-.041,.499,.697,.65,self.felt)
        self.chair(.037,z-.751,2.633)
        self.rack(self.w*.335,d-.391,.683,1.652,True)
        self.ledge(-.257,1.713,d-.213,1.367,.214)

    def entry(self):
        d=self.d
        self.door(.0,d-.027,self.wood)
        x=self.w*.321
        self.box(x,.669,d-.321,min(.794,self.w*.236),1.302,.391,WOOD,WALNUT)
        self.box(x,1.36,d-.326,min(.842,self.w*.247),.058,.422,WOOD,TEAK)
        self.plant(x,1.405,d-.35,.786)
        if self.w>3.1:
            self.print_frame(-x,1.183,d-.062,.658,.74,SKY)
            self.chair(-x,d-.753,-.318,False)

    def hall(self):
        d=self.d
        x=-.145*self.w
        self.door(x,d-.01,self.wood)
        self.chair(.214*self.w,d-.58,-.48)
        self.print_frame(self.w*.242,1.623,d-.071,self.w*.303,.698,SLIP)

    def screen(self):
        self.door(.0,self.d-.015,BLUE)
        for side in (-1,1):
            w=self.w*.217
            x=side*self.w*.352
            self.box(x,1.1,self.d-.442,w,2.107,.082,WOOD,TEAK)
            for i in range(8):
                self.box(x,1.02+.129*i,self.d-.506,w*.87,.075,.073,WOOD,PINE)
            self.plant(x,.021,self.d-.881,self.r.uniform(.7,1.38))

    def stove(self):
        d=self.d
        x=-.13*self.w
        z=d-.77
        self.box(x,.052,z,1.19,.061,1.111,SLATE,IRON)
        self.box(x,1.123,d-.139,1.093,2.162,.037,METAL,SKY*.64)
        self.box(x,.421,z,.73,.716,.621,METAL,BLACK)
        self.box(x,.47,z-.331,.525,.433,.088,METAL,IRON)
        self.box(x,.488,z-.379,.411,.289,.021,GLASS,BLACK*.35)
        self.box(x+.167,.445,z-.403,.056,.165,.041,METAL,BRASS)
        self.lathe(x,.752,z+.074,[(0.,.13),(.11,.13),(.121,.106),(1.888,.106)],METAL,BLACK,10)
        for j in range(7):
            level=.146+.193*(j//3)
            a=x+.493+(j%3)*.177
            self.beam([a,level,z-.313],[a+.035,level,z+.203],.149,.167,WOOD,self.r.choice([TEAK,PINE,WALNUT]))

    def joinery(self):
        # Trestle bench, vice, moulding and an old wall rack.
        d=self.d
        w=min(2.27,self.w*.86)
        z=d-.608
        self.desk(.0,z,w,.775,.87,PINE)
        self.box(.0,.264,z,w*.94,.064,.618,WOOD,TEAK)
        for i in range(3):
            self.box(-w*.091,.339+.082*i,z-.015,w*.692,.081,.366,WOOD,self.wood*(.7+i*.2),i*.03)
        self.box(.0,1.537,d-.123,w,1.07,.091,WOOD,WALNUT)
        self.ledge(.0,2.113,d-.244,w,.312,PINE)
        for i in range(7):
            x=w*(i-3)*.124
            a=self.r.uniform(1.423,1.718)
            self.box(x,a+.081,d-.218,.057,.224,.083,WOOD,TEAK if i%2 else PINE)
            h=self.r.uniform(.12,.325)
            self.box(x,a-.028-h*.5,d-.215,.037,h,.045,METAL,SKY)
        self.box(.0,1.244,d-.262,w*.934,.056,.142,WOOD,PINE)
        x=-.271*w
        self.box(x,.872,z-.33,.326,.185,.222,METAL,BLUE)
        self.box(x,.934,z-.469,.36,.12,.048,METAL,IRON)
        self.beam([x-.17,.776,z-.512],[x+.193,.91,z-.512],.024,.023,METAL,SKY)
        for i in range(4):
            x=w*.091
            self.box(x,.899+i*.054,z-.048,w*.503,.052,.102,WOOD,self.r.choice([PINE,TEAK,SLIP]),-.23+i*.09)
        if self.w>2.66:
            for i in range(4):
                x=w*.569+i*.076
                self.beam([x,.046,z-.455],[x-.221-i*.114,2.061+i*.13,d-.164],.102,.037,WOOD,self.wood)

    def bench(self):
        w=min(2.53,self.w*.848)
        z=self.d-.631
        color=BLUE if self.shed else self.felt
        self.box(.0,.461,z,w,.806,.784,METAL,color*.43)
        self.box(.0,.926,z,w+.042,.126,.826,WOOD,PINE)
        for x in [-.25*w,.25*w]:
            for i in range(4):
                dz=-.519 if i==2 and x>0 else -.411
                self.box(x,.196+i*.188,z+dz,w*.5-.025,.17,.071 if dz>-.47 else .244,METAL,color*1.162)
                self.box(x,.243+i*.188,z+dz-(.059 if dz>-.47 else .15),.286,.035,.058,METAL,SKY)
        self.ledge(.0,1.797,self.d-.239,w*.96,.322,WALNUT)
        for i in range(6):
            x=(i-2.5)*w*.147
            y=1.824
            h=self.r.uniform(.155,.317)
            self.lathe(x,y,self.d-.254,[(.0,.092),(h,.092),(h+.018,.076)],METAL,
                       self.r.choice([BLUE,BRICK,CREAM,IRON,TEAK]))
            self.box(x,y+h*.5,self.d-.346,.113,.081,.01,PAPER,WHITE)
        self.box(-w*.232,1.103,z,.505,.224,.266,METAL,BRICK)
        self.box(-w*.232,1.21,z,.531,.049,.303,METAL,IRON)
        self.drape(w*.185,1.019,z-.021,.487,.811,.536,SLIP,.031)

    def crate(self,x,y,z,w,h,d,c,angle=.0):
        self.box(x,y+h*.5,z,w-.047,h,d-.032,WOOD,c*.47,angle)
        for i in range(3):
            q=np.array([0.,0.,-.5*d])@rot(angle)
            self.box(x+q[0],y+(i+.5)*h/3,z+q[2],w,.283*h,.044,WOOD,c*(1.-i*.096),angle)
        for s in [-1,1]:
            q=np.array([s*.402*w,0.,-.5*d-.028])@rot(angle)
            self.box(x+q[0],y+h*.5,z+q[2],.071,h,.051,WOOD,c*.737,angle)

    def stores(self):
        z=self.d-.621
        w=min(self.w*.393,.913)
        for j in range(2):
            for i in range(3-j):
                self.crate((2*j-1)*w*.534,.022+i*.457,z,w,.457,.75,self.r.choice([PINE,TEAK,SLIP]),self.r.uniform(-.09,.09))
        for i in range(3):
            self.pad(w*.583,.993+i*.166,z-.072,w*.91,.201,.568,CREAM,self.r.uniform(-.149,.113))
        if self.d>3.5:
            self.crate(-w*.64,.021,z-1.221,w*.853,.627,.81,PINE,.283)
            self.drape(-w*.64,.679,z-1.211,w*.61,.838,.38,BLUE,.284)

    def lockers(self):
        n=max(3,int(self.w/.519))
        width=min(.507,self.w*.887/n)
        z=self.d-.458
        c=self.r.choice([BLUE,SKY,MOSS])
        self.box(.0,.99,z,n*width,1.927,.566,METAL,IRON*.433)
        self.box(.0,1.951,z,n*width+.059,.033,.629,METAL,IRON)
        for i in range(n):
            x=(i+.5-n*.5)*width
            a=-.738 if i==1 else .0
            u=x+(cos(a)-1.)*width*.5
            t=z-.326+sin(a)*width*.5
            self.box(u,1.014,t,width-.021,1.789,.041,METAL,c*self.r.uniform(.841,1.178),a)
            for y in [1.691,1.617,1.543,.291,.221]:
                self.box(u+.031*sin(a),y,t-.031*cos(a),width*.564,.031,.025,METAL,IRON*.49,a)
            self.box(u+.147*cos(a)+.053*sin(a),.961,t+.147*sin(a)-.053*cos(a),.038,.182,.054,METAL,BLACK,a)
            self.box(u+.028*sin(a),1.263,t-.028*cos(a),.177,.086,.014,PAPER,SLIP,a)
        if self.d>3.:
            self.desk(-.091,z-1.147,self.w*.674,.324,.467,PINE,-.081)
            self.pad(-.228,.585,z-1.146,.533,.241,.355,SLIP,.137)

    def jar(self,x,y,z,scale,color):
        profile=[(0.,.162),(.072,.208),(.39,.27),(.495,.199),(.588,.102),(.63,.103),(.646,.126),(.671,.124),(.674,.095),(.588,.086)]
        self.lathe(x,y,z,[(h*scale,r*scale) for h,r in profile],SLATE,color,16,False)
        self.lathe(x,y+scale*.562,z,[(0.,.086*scale),(.027*scale,.094*scale)],SLATE,BLACK*.22)

    def shelves(self):
        w=self.w
        self.rack(-w*.201,self.d-.353,w*.485,2.22,True)
        self.rack(w*.253,self.d-.433,w*.371,1.754)
        if self.key=='chapel': return
        self.crate(-w*.207,.024,self.z-.112,1.041,.426,.724,PINE,-.164)
        self.jar(-w*.184,.459,self.z-.097,.915,BLUE)
        self.chair(w*.277,self.z,.274,False)

    def counter(self):
        d=self.d
        w=min(self.w*.879,3.78)
        z=min(self.z-.241,d-1.)
        self.box(.0,.494,z,w,.962,.616,WOOD,WALNUT)
        for j in range(3):
            x=w*(j-1)/3
            self.box(x,.525,z-.322,w*.316,.779,.044,WOOD,TEAK)
            self.box(x,.525,z-.351,w*.258,.638,.018,WOOD,self.wood*.78)
        self.box(.0,.998,z,w+.068,.088,.768,SLATE,CREAM)
        self.box(-w*.21,1.131,z,.47,.16,.438,METAL,IRON)
        self.box(-w*.21,1.286,z,.379,.174,.262,METAL,SLIP)
        self.box(-w*.21,1.313,z-.14,.257,.067,.025,GLASS,BLACK)
        self.papers(.21,1.052,z,6)
        self.jar(w*.327,1.046,z,.76,BRICK)
        self.ledge(.0,1.57,d-.24,w*.93,.335,TEAK)
        for j in range(6):
            x=(j-2.5)*w*.149
            self.box(x,1.796,d-.254,w*.121,.407,.213,PAPER,self.r.choice(SPINES))
            self.box(x,1.823,d-.374,w*.068,.151,.041,PAPER,SLIP)
            self.box(x,1.863,d-.398,w*.051,.018,.012,PAPER,BOOK)
            self.box(x,1.789,d-.398,w*.04,.011,.012,PAPER,TEAK)
            self.box(x,1.943,d-.367,w*.118,.023,.015,PAPER,CREAM)

    def produce(self):
        d=self.d
        w=min(self.w*.739,2.69)
        self.desk(.0,d-.726,w+.083,.842,.734,PINE)
        for i in range(3):
            x=w*(i-1)/3
            self.crate(x,.738,d-.72,w*.32,.296,.672,PINE)
            c=self.r.choice([BRICK,BRASS,MOSS])
            for j in range(7):
                a=x+((j%3)-1)*w*.085 if j<6 else x
                z=d-.721 if j>=6 else d-.821+(j//3)*.212
                self.lathe(a,1.002 if j<6 else 1.118,z,[(0.,.065),(.092,.106),(.177,.044)],PAINT,c*self.r.uniform(.72,1.23),6)
        self.ledge(-.162,1.797,d-.243,w*.812,.27,TEAK)
        for j in [-1,0,1]:
            self.jar(-.16+j*.515,1.828,d-.241,.512,self.r.choice([BRICK,BLUE,CREAM]))
        self.crate(w*.136,.026,d-1.652,w*.391,.339,.673,TEAK,.157)
        self.pad(w*.112,.434,d-1.674,w*.372,.241,.628,SLIP,.241)

    def pottery(self):
        w,d=self.w,self.d
        self.desk(.061,d-.685,w*.814,.849,.58,TEAK)
        for j,c in enumerate([BRICK,CREAM,BLUE]):
            self.jar((j-1)*w*.252+.054,.581,d-.691,self.r.uniform(1.026,1.367),c)
        self.jar(-w*.241,.026,d-1.612,1.561,TEAK)
        self.jar(.026,.026,d-1.667,1.,CREAM)
        self.ledge(.021,1.83,d-.249,w*.72,.346,PINE)
        self.lathe(-.21,1.853,d-.271,[(0.,.142),(.049,.258),(.124,.277)],SLATE,BLUE,12)

    def pews(self):
        width=self.w*.841
        for j in range(2):
            z=self.d-.613-.998*j
            self.box(.0,.484,z,width,.107,.477,WOOD,self.wood)
            for s in [-1,1]:
                self.box(s*width*.445,.402,z,.123,.766,.536,WOOD,WALNUT)
                self.box(s*width*.445,.797,z,.149,.065,.658,WOOD,TEAK)
            self.box(.0,.766,z+.203,width,.408,.091,WOOD,TEAK)
            self.box(.0,.984,z+.213,width+.057,.063,.128,WOOD,PINE)
            self.pad(.0,.594,z-.067,width*.799,.129,.383,self.felt)
        self.print_frame(.0,1.726,self.d-.071,.822,1.062,SLIP)

    def lectern(self):
        z=self.z
        self.box(.0,.093,z,self.w*.814,.153,1.497,WOOD,WALNUT)
        self.box(.0,.242,z,.793,.146,.592,WOOD,TEAK)
        self.box(.0,.698,z,.527,.847,.432,WOOD,TEAK)
        self.box(.0,1.115,z,.763,.123,.617,WOOD,WALNUT)
        self.box(.0,1.23,z,.546,.107,.329,PAPER,CREAM,.11)
        self.drape(.0,1.204,z-.144,.361,.368,.572,self.felt)
        self.print_frame(.0,1.698,self.d-.021,1.026,1.382,BRICK)
        for side in [-1,1]: self.plant(self.w*side*.309,.181,z,1.468)

    def files(self):
        w=self.w
        z=self.d-.573
        color=self.r.choice([SKY,IRON,BLUE])
        for i in range(3):
            x=(i-1)*.787
            self.box(x,.785,z,.764,1.528,.735,METAL,IRON*.482)
            for j in range(4):
                y=.246+j*.364
                off=.262 if i==1 and j==2 else .0
                self.box(x,y,z-.396-off*.5,.733,.341,.047+off,METAL,color*self.r.uniform(.816,1.197))
                self.box(x,y+.082,z-.429-off,.243,.091,.021,PAPER,WHITE)
                self.box(x,y-.014,z-.458-off,.19,.037,.078,METAL,IRON)
            if i!=2: self.books(x,1.551,z-.121,.582,1.09)
        self.papers(.0,.037,z-1.204,13,.956)
        if w>3.: self.chair(w*.24,z-1.221,-1.896,False)

    def drop_light(self):
        # A clipped lead remains at the original joist. The shade is gone
        # from part of the stock and a short, kinked line remains.
        if self.shed or self.r.random()<.473: return
        x=self.r.uniform(-.26,.26)*self.w
        z=self.r.uniform(1.359,self.z)
        y=2.787
        u=self.r.uniform(-.14,.14)
        point=[x,y,z]
        self.box(x,y+.017,z,.176,.055,.115,METAL,BLACK)
        h=self.r.uniform(.24,.63)
        for j in range(6):
            f=(j+1)/6.
            end=[x+u*f+.022*sin(f*6.45),y-f*h,z-.128*f]
            self.beam(point,end,.014,.014,METAL,BLACK)
            point=end
        if self.r.random()<.318: return
        x,y,z=point
        self.lathe(x,y-.139,z,[(0.,.193),(.064,.165),(.112,.053),(.141,.035)],METAL,self.r.choice([BLUE,SLIP,WHITE]),10,False)
        self.lathe(x,y-.19,z,[(.0,.018),(.017,.051),(.084,.044),(.105,.037)],GLASS,CREAM,8)

    def scars(self):
        # Expose either lath or old brick beneath curled plaster. The rows
        # end on a broken contour instead of a rectangular wall decal.
        if self.shed: return
        d=self.d
        w=self.w
        r=self.r
        side=r.choice((-1.,1.))
        oak=self.key in WARM or self.key in ('lime','chapel','town','shop','station0')
        if r.random()<(.64 if self.key in WARM else .513):
            x=w*side*r.uniform(.279,.442)
            top=self.h-.109
            depth=r.uniform(.47,1.834)
            wide=min(w*.418,r.uniform(.486,1.514))
            run=.063 if oak else .112
            n=max(5,round(depth/run))
            c=BLACK*.78
            for i in range(n):
                y=top-i*run
                t=i/n
                drift=-.33*side*wide*t
                half=wide*(1.-t)**.62*r.uniform(.27,.61)
                a=max(-w*.499,x+drift-half*r.uniform(.671,1.303))
                b=min(w*.499,x+drift+half*r.uniform(.76,1.216))
                if b-a<.022: continue
                u=(a+b)*.5
                self.box(u,y-run*.45,d-.007,b-a+.082,run*1.393,.037,PAINT,SLIP*.781)
                self.box(u,y-run*.5,d-.028,b-a,run+.009,.017,SLATE,c)
                if oak:
                    if r.random()<.121: continue
                    self.box(u,y-run*.5,d-.046,b-a+.017,run*.713,.019,WOOD,TEAK*r.uniform(.43,.861))
                    if i%3==0:
                        self.box(a+.012,y-run*.5,d-.066,.018,.018,.022,METAL,IRON)
                else:
                    length=.252
                    begin=a
                    while begin<b-.011:
                        end=min(b,begin+(r.uniform(.061,.293) if begin==a else length))
                        self.box((begin+end)*.5,y-run*.5,d-.045,end-begin-.007,run*.871,.022,SLATE,
                                 self.r.choice([BRICK,WALNUT,TEAK,BOOK])*r.uniform(.52,.981))
                        begin=end
                if i>2 and r.random()<.221:
                    q=[[a-.029,y,d-.024],[a+.062,y+.034,d-.025],[a+.139,y-run*2.,d-.136]]
                    self.face(q,PAPER,self.paint*.817)
                    self.face(q[::-1],PAPER,SLIP*.73)
            # Hairline branches run down from the disturbed lining.
            for _ in range(r.randint(1,3)):
                y=top-r.uniform(.173,.525)*depth
                a=np.array([x,y,d-.073])
                width=r.uniform(.009,.022)
                direction=r.uniform(-.141,.141)
                for j in range(r.randint(4,11)):
                    b=a+[direction+r.uniform(-.069,.075),-r.uniform(.041,.176),.0]
                    if b[1]<.135 or abs(b[0])>.481*w: break
                    self.beam(a,b,width*.49,width,SLATE,IRON*.431)
                    a=b
                    width*=.896
        # A broken service line can hang free of the wall in the near bay.
        if r.random()<.39:
            y0=self.h+.241
            z=r.uniform(1.33,min(2.419,d-.17))
            a=np.array([-.463*w,y0,z])
            sag=r.uniform(.316,1.371)
            for i in range(1,14):
                t=i/13
                b=np.array([(t-.51)*w*.892,y0-4*t*(1-t)*sag,z+.14*sin(t*5.)-.083*t])
                self.beam(a,b,.017,.018,METAL,BLACK)
                a=b

    def spalls(self,edge):
        # Accumulate fragments at a corner or under the torn slab. Each
        # fragment has an irregular rim, a plaster face and a darker core.
        r=self.r
        side=r.choice([-1,1])
        center=side*self.w*r.uniform(.11,.351)
        z0=edge(center+self.ox,self.y)+.388
        for i in range(r.randint(17,38)):
            x=np.clip(r.gauss(center,.293),-.417*self.w,.417*self.w)
            z=max(edge(x+self.ox,self.y)+.065,r.gauss(z0,.267))
            z=min(self.d-.257,z)
            dist=min(1.,abs(center-x)*1.81+abs(z0-z)*1.271)
            width=r.uniform(.041,.218)*(1.312-.656*dist)
            top=r.uniform(.051,.126)+.11*(1.-dist)
            base=.02
            count=r.randint(4,6)
            phase=r.uniform(-pi,pi)
            mat=r.choice([SLIP,CREAM,WASH[0],IRON,TEAK,BRICK])
            crown=[]
            for j in range(count):
                a=j*2*pi/count+phase
                crown.append(np.array([x+width*cos(a)*.773,top+r.uniform(-.022,.023),z+width*sin(a)*.526]))
            for j in range(count):
                a,b=crown[j-1],crown[j]
                self.face([[x,top+.017,z],b,a],SLATE,mat*r.uniform(.716,1.06))
                self.face([a,[a[0],base,a[2]],[b[0],base,b[2]],b][::-1],SLATE,mat*r.uniform(.38,.616))
        # One possible loose joist per storey. Its upper end reaches
        # a real side wall and its lower end rests on the exposed boards.
        side_bay=(sum(map(ord,self.key))+self.n*5)%3
        if not self.shed and self.j==side_bay and r.random()<.826:
            z=1.292
            x=side*self.w*.394
            length=r.uniform(.688,2.507)
            # A length of joist rests on the remaining floor and the jamb.
            low=np.array([x*r.uniform(-.564,.341),.073,z+r.uniform(-.019,.217)])
            high=np.array([x*1.261,length,z+r.uniform(-.218,.361)])
            self.beam(low,high,.084,.136,WOOD,self.wood*.671)
            for i in range(3):
                start=high+(low-high)*r.uniform(.012,.065)
                end=high+np.array([r.uniform(-.117,.033),r.uniform(.01,.184),r.uniform(-.108,.122)])
                self.beam(start,end,.031,.036,WOOD,PINE*.717)


def assemble(key,mesh,v,edge,knots,seed):
    # The rear plane identifies the support and exact storey heights. A
    # width change in the intact asset cannot silently detach the floors.
    back=v[(v[:,8]==13)&(v[:,9]==0)&(v[:,2]>1.5)]
    width=np.ptp(back[:,0])
    depth=back[:,2].max()
    levels=np.unique(back[:,1])
    assert len(PLAN[key])*4==len(back) and len(levels)==len(PLAN[key])+1,key
    assert np.isclose(back[:,0].mean(),0.,atol=.001) and np.ptp(back[:,2])<.001,key
    fitted=[]
    for n,row in enumerate(PLAN[key]):
        assert len(row)==3
        for j,role in enumerate(row):
            first=mesh.count
            bay=Bay(mesh,key,n,j,role,width,levels[n],depth,21581+seed*37+n*13+j*5)
            bay.floor(edge,knots)
            start=len(mesh.pts)
            getattr(bay,role)()
            items=np.vstack(mesh.pts[start:])[:,:3]
            gap=items[:,2]-edge(items[:,0],levels[n]+.021)
            assert gap.min()>.005,(key,n,role,gap.min())
            assert np.max(abs(items[:,0]-bay.ox))<bay.w*.5+.079,(key,n,role)
            bay.drop_light()
            bay.debris(edge)
            bay.scars()
            bay.spalls(edge)
            points=np.vstack(mesh.pts[start:])[:,:3]
            low=points.min(0)
            high=points.max(0)
            assert low[2]>.005 and high[2]<depth+.09 and high[1]<=levels[n+1],(key,n,j,role,low,high)
            assert low[0]>-width*.5 and high[0]<width*.5,(key,n,j,role,low,high)
            fitted.append(dict(floor=n,slot=j,role=role,vertices=mesh.count-first))
    return fitted
