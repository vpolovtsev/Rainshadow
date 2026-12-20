"""[FICTIONAL] Four road-borne exhibits. All sizes are artistic fits to the game rig.

Read reference/carriers/SOURCES.txt before replacing a donor or rebuilding
the original paint. Keep the axle map in code/column.gd and the lighting,
windshield, driver and presentation pivots aligned with these rest meshes.
"""
from math import pi, tau
import numpy as np

from column import groups
from detail import Detail
from export import Exhibit
from foundry import (Skin, BOOT, DARK, PIN, LENS, AMBER, RED, DULL,
                     COAT, FIXED, CASTING, PRISM, RUBBER, rgb, unit, daylight, spin)
from source import Panel
from drape import roll, satchel, KHAKI, MOSS, WEB
from workshop import plate
from steelparts import cable, grab, ring

CHROME = rgb("beb8a6")
PEAT = rgb("373933")
RUB = rgb("2b2b27")
RED_OXIDE = rgb("963f29")
IVORY = rgb("dfd9ba")
PITCH = rgb("131715")
BRASS = rgb("a18c60")


class Carrier:
    def __init__(self,key,colour):
        self.key = key
        self.c = rgb(colour)
        self.out = Exhibit("body"+str(key))
        self.base = Skin()
        self.upper = Skin()
        self.rack = Skin()
        self.trim = Detail()
        self.cloth = Detail()
        self.panes = []

    def glass(self,corners,front=False):
        # Each pane has a complete unit square. A vertical offset of two
        # enables rain trails and the sweep shadow on the front panes only.
        xy = np.asarray(corners,dtype='f')
        n = unit(np.cross(xy[1]-xy[0],xy[3]-xy[0]))
        uv = np.array([(0.,0.), (1.,0.), (1.,1.), (0.,1.)], 'f')
        if front:
            uv[:,1] += 2.
        ix = np.array([[0,1,2],[0,2,3]])
        self.panes.append(Panel(xy,np.tile(n,(4,1)),uv,ix,0))

    def imported_glass(self,p):
        # The side lights on 142 arrived with crossed faces and mixed
        # normal signs. Use the original bevel outline on a single plane.
        # That gives the moving reflection one continuous derivative.
        from scipy.spatial import ConvexHull
        g,lo,hi = groups(p)
        for i,(a,b) in enumerate(zip(lo,hi)):
            cloud = np.unique(p.crop(g==i).position,axis=0)
            middle = cloud.mean(0)
            basis = np.linalg.svd(cloud-middle,full_matrices=False)[2]
            n = basis[2]
            if n@(middle-[0.,2.59,-1.534]) < 0:
                n = -n
            u = unit(np.cross([0.,1.,0.],n))
            v = np.cross(n,u)
            xy = (cloud-middle)@np.stack([u,v],axis=1)
            xy = xy[ConvexHull(xy).vertices]
            # A few points differ by less than a millimetre at a corner.
            edge = np.linalg.norm(xy-np.roll(xy,1,0),axis=1)
            xy = xy[edge>.001]
            xyz = middle+np.outer(xy[:,0],u)+np.outer(xy[:,1],v)
            uv = (xy-xy.min(0))/np.ptp(xy,axis=0)
            if b[0]-a[0]>.67 and a[2]<-2.: uv[:,1]+=2.
            t = np.arange(1,len(xy)-1)
            faces = np.c_[t*0,t,t+1]
            assert len(t) and np.all(np.isfinite(uv))
            self.panes.append(Panel(xyz,np.tile(n,(len(xy),1)),uv,faces,0))


    def move_bed(self,distance):
        # Registration against the loaded chassis. Leave the cab and the
        # fixed bearing alone. Both visible moving groups share the offset.
        for layer in (self.upper,self.rack):
            for p in layer.parts:
                p.position[:,2] += distance

    def stow(self):
        # A few tied rolls and bags, light guards and folded lockers.
        # Trim and cloth are separable at loss. Keep them on the hull.
        t,f,c = self.trim,self.cloth,self.c
        if self.key==140:
            plate(t,'90',(-.0,.983,3.48),(0,0,1),.961)
            roll(t,f,(-.37,2.297,-1.779),1.056,.117,MOSS)
            satchel(t,f,(-1.112,2.266,-1.761),(.361,.256,.413),WEB,-.116)
            for s in [-1,1]:
                t.case((1.11*s,.984,-.246),(.274,.397,.657),c*.862,.026)
                t.case((1.254*s,.995,-.246),(.034,.379,.623),c*.939)
                for j in [-1,1]:
                    t.case((1.281*s,1.089,-.241+j*.214),(.027,.119,.063),PIN*.711)
                t.case((s*.99,.768,2.865),(.53,.178,.022),DULL*.912)
        elif self.key==141:
            plate(t,'91',(.0,1.432,5.558),(0,0,1))
            roll(t,f,(.61,3.29,-2.081),.913,.102,MOSS)
            satchel(t,f,(-.694,3.309,-2.131),(.667,.246,.413),MOSS*.878,-.07)
            for s in [-1,1]:
                x = s*1.435
                t.case((x,1.382,.491),(.029,.267,1.076),c)
                t.case((x,.868,4.622),(.037,.587,.283),DULL)
                for z in [.123,.797]:
                    t.case((x+s*.017,1.429,z),(.043,.139,.047),PIN*.467)
                t.case((x*1.036,1.569,1.576),(.038,.169,.568),c)
        elif self.key==142:
            plate(t,'92',(.0,1.208,4.227),(0,0,1),.987)
            satchel(t,f,(-.91,2.174,-.545),(.482,.263,.358),WEB,-.044)
            roll(t,f,(.955,2.143,-.512),.527,.104,KHAKI,.067)
            for s in [-1,1]:
                t.case((s*1.391,1.158,-.676),(.04,.509,.32),c*.639)
                t.case((s*1.363,1.505,2.061),(.068,.106,1.177),c)
                t.rod((s*1.398,1.495,1.478),(s*1.398,1.495,2.516),.021,PEAT,8)
                t.case((s*1.394,1.421,-.521),(.066,.079,.733),c*.819)
        elif self.key==143:
            plate(t,'93',(0,1.041,4.593),(0.,0.,1.),.986)
            roll(t,f,(.536,2.459,-1.914),.889,.134,WEB)
            satchel(t,f,(-.537,2.46,-1.991),(.543,.302,.448),KHAKI*.723,.188)
            for s in [-1,1]:
                t.case((s*1.145,1.258,3.362),(.117,.317,1.483),c*.839)
                t.case((s*1.192,1.264,3.371),(.047,.258,1.353),c)
                t.case((s*1.17,1.279,-.298),(.057,.18,1.47),c)
                for z in [2.875,3.865]:
                    t.case((s*1.221,1.246,z),(.034,.065,.238),DULL*.884)

    def rams(self):
        # [FICTIONAL] Cosmetic sliding sleeves share one pose on both sides.
        # A and B are the two clevises on the imported rest pose. See the
        # matching link endpoints in code/column/launcher.gd.
        x, ay, az, by, bz, r = {
            140:(.557,1.578,2.542,1.754,.987,.087),
            141:(.487,2.113,3.218,2.394,1.117,.115),
            142:(.584,1.861,2.878,2.028,1.061,.079),
            143:(.493,1.956,3.159,2.145,1.201,.093),
        }[self.key]
        jack, rod, c = Skin(),Skin(),self.c
        red = rgb("a37846")
        for s in [-1.,1.]:
            a,b = np.array([s*x,ay,az]),np.array([s*x,by,bz])
            v = b-a
            flank = np.array([s*r,0.,0.])
            # Large eyes with fork ends, steel washers and hex caps.
            for pos,layer in [(a,self.upper),(b,self.rack)]:
                layer.pin(pos-flank*1.52,pos+flank*1.52,r*.741,DULL,16)
                for side in (1.,-1.):
                    p = pos+side*flank
                    layer.box(p,(r*.56,r*1.91,r*1.918),c*.853,r*.143)
                    layer.pin(p+side*flank*.25,p+side*flank*.429,r*.786,PIN,16)
                    layer.pin(p+side*flank*.396,p+side*flank*.607,r*.481,PEAT,6)
            jack.pin(a-flank*.866,a+flank*.866,r*1.108,c*.85,18)
            jack.pin(a,a+v*.798,r,c*.947,24)
            for t,wide,colour,f in [(.042,1.116,c*.731,.054),(.13,1.017,PEAT,.011),
                                    (.671,1.037,c*.719,.016),(.732,1.112,PIN,.046),
                                    (.775,1.064,DULL,.026),(.793,.841,BOOT,.025)]:
                jack.pin(a+v*t,a+v*(t+f),r*wide,colour,20)
            # Return line below a pair of compression fittings, painted
            # with the cylinder. The bright inner stem moves with the eye.
            for t in [.113,.693]:
                jack.pin(a+v*t,a+v*t+flank*1.451,r*.244,red,6)
            jack.pin(a+v*.113+flank*1.309,a+v*.693+flank*1.309,r*.106,BOOT,10)
            rod.pin(b-flank*.839,b+flank*.839,r,c*.899,18)
            rod.pin(a+v*.226,b,r*.639,CHROME,24)
            rod.pin(a+v*.903,a+v*.962,r*.821,DULL,20)
            rod.pin(a+v*.891,a+v*.91,r*.857,PEAT,18)
        return jack,rod

    def write(self,quick=False):
        self.stow()
        out = self.out
        jack,rod = self.rams()
        for key,s in [('Lower',self.base), ('Upper',self.upper), ('Tube',self.rack),
                      ('Jack',jack), ('Rod',rod)]:
            p,tints = s.assembly(.42 if quick else (.383 if self.key in (141,143) else .328))
            out.surface([p],"paint"+key,tints,ao=False)
        self.trim.surface(out,"trim",ao=False)
        self.cloth.surface(out,"textile",ao=False)
        steel = [Panel(*s[:4],0) for s in out.surfaces]
        exposure = daylight(steel,8 if quick else 52)
        cursor = 0
        for s,p in zip(out.surfaces,steel):
            n = len(p.position)
            # Skylight occlusion changes when the outer plate rises. Allow
            # for indirect light on the newly exposed metal and piston.
            ao = exposure[cursor:cursor+n,None]
            if s[5] in ('paintRod','paintJack'):
                ao = .58+.42*ao
            elif s[5]=='paintUpper':
                ao = .267+.733*ao
            s[4][:] *= ao
            cursor += n
        out.surface(self.panes,"glazing",ao=False)
        for xyz,n,uv,faces,tint,name,*_ in out.surfaces:
            assert all(np.isfinite(f).all() for f in (xyz,n,uv,tint)),name
            assert faces.min()>=0 and faces.max()<len(xyz)
        out.write()
        counts = {s[5]:len(s[3]) for s in out.surfaces}
        print(self.key,sum(counts.values()),'faces',counts,flush=True)


def axles(a,half,stations,r,deck,paint):
    # Model the exposed dark differential, leaf springs, hangers and trailing
    # bits of the chassis inside the clearance allowed for the turning wheels.
    for z in stations:
        a.pin((-half+.09,r,z),(half-.09,r,z),r*.171,PEAT,12)
        a.pin((-.228,r,z),(.228,r,z),r*.288,PEAT,18)
        a.pin((.016,r,z-.123),(.016,r,z+.188),r*.345,BOOT,18)
        for s in (-1,1):
            a.pin((s*(half-.33),r,z),(s*(half-.16),r,z),r*.263,DULL,12)
            x = s*.452
            for j in range(3):
                a.box((x,r+.103+j*.029,z),(.142,.026,.836+j*.114),PEAT*(.89+j*.105))
            for t in (-1,1):
                a.box((x,r+.188,t*.126+z),(.152,.213,.037),paint*.63)
                a.box((x,(deck+r)*.5,t*.449+z),(.169,deck-r-.113,.116),paint*.6,.011)
            a.pin((x,r,z-.13),(x*1.24,deck-.072,z+.242),.041,DULL,8)


def clasp(a,x,y,z,c,side):
    a.box((x,y,z),(.041,.148,.071),c*.69)
    a.box((x+side*.024,y+.001,z),(.022,.094,.044),DULL*1.3)
    a.pin((x+side*.039,y+.024,z-.027),(x+side*.039,y+.024,z+.027),.013,PIN,7)
    a.box((x+side*.036,y-.051,z),(.026,.088,.026),PIN*.88)


def locker(a,x,y,z,w,h,d,c,hinges=True):
    s = np.sign(x)
    face = x+s*.5*w
    a.box((x,y,z),(w,h,d),c*.77,.038)
    a.box((face,y,z),(.037,h-.064,d-.048),BOOT)
    a.box((face+s*.021,y,z),(.056,h-.083,d-.065),c,.017)
    a.box((face+s*.049,y,z),(.007,h-.143,d-.13),c*.92,.005)
    if hinges:
        for t in (-1,1):
            clasp(a,face+s*.052,y+h*.32,z+t*d*.319,c,s)
            a.pin((face+s*.047,y-h*.406,z+t*d*.259-.072),
                  (face+s*.047,y-h*.406,z+t*d*.259+.072),.023,c*.9,8)


def step(a,x,y,z,w,c):
    s = np.sign(x)
    for t in (-1,1):
        j = z+t*(w*.5-.024)
        cable(a,[(x,y,j),(x,y+.32,j),(x-.18*s,y+.453,j)],.023,c*.64)
    a.box((x,y,z),(.167,.038,w),c)
    for i in range(max(int(w*12),1)):
        a.box((x,y+.022,z-w*.43+i*.083),(.134,.011,.029),PEAT)


def aperture(a,start,radius,rows,vec=(0.,0.,1.),n=22,style=COAT):
    # A turned, continuous return gives the circular lip a bright edge and a
    # shaded step. Leave a dark flat plug a short way inside deep openings.
    axis = unit(np.asarray(vec,'f'))
    right = unit(np.cross(np.array([0.,1.,0.]),axis))
    up = np.cross(axis,right)
    th = np.arange(n)*tau/n
    ring_points = radius*(np.outer(np.cos(th),right)+np.outer(np.sin(th),up))
    last = None
    a.mode = style
    for u,r,c in rows:
        edge = np.asarray(start)+u*axis+ring_points*r
        if last is not None:
            a.loft(last,edge,c)
        last = edge
    a.mode = COAT


def stud(a,point,v,r,c=PIN):
    p = np.array(point)
    a.pin(p,p+np.array(v),r,c,6)


def tail(a,half,y,z,c):
    a.box((0,y,z),(2*half,.217,.181),c*.72,.026)
    a.box((0,y+.089,z+.041),(2*half+.058,.043,.187),c)
    a.box((0,y-.154,z+.233),(.374,.101,.092),PEAT)
    for s in (-1.,1.):
        x = half*s
        a.box((x*.79,y,z+.114),(.426,.216,.119),c*.73,.02)
        for j,col in enumerate([AMBER,RED,RED,IVORY*.58]):
            pos = x*.79+s*(.144-j*.096)
            a.box((pos,y,z+.174),(.085,.125,.039),col,style=PRISM)
            if j<3:
                a.box((pos,y+.031,z+.195),(.076,.029,.005),col*1.41,style=PRISM)
        a.box((.426*s,y-.016,z+.075),(.137,.286,.137),c*.89)
        grab(a,(.426*s,y-.013,z+.142),(.0,.158,.0),(.0,.0,.161),PIN*.6,.028)
        a.pin((.327*s,y-.028,z+.094),(.327*s,y-.028,z+.126),.023,PIN,6)

def mark_port(a,first,index,kind=None):
    # [FICTIONAL] Preserve the material in the low three bits. The high
    # bits bind the two lips to the same per-instance cosmetic state.
    assert 0 <= index < 40 and first < len(a.styles)
    for j in range(first,len(a.styles)):
        style = a.styles[j] if kind is None else kind
        assert 0 <= style <= 7
        a.styles[j] = 8*(1+index)+style


def barrel(a,x,y,r,front,rear,c,segments,*,port,covered=False,style=COAT):
    # Long silhouette with regular axial samples. A pair of very long
    # skinny triangles would leave bright bands across the contact shadows.
    lo,hi = front+.016,rear-.016
    q = np.arange(segments)*tau/segments
    samples = np.linspace(lo,hi,int(np.ceil((hi-lo)/.249))+1)
    t = np.tile(q,len(samples))
    n = np.c_[np.cos(t),np.sin(t),np.zeros_like(t)]
    p = n*r+np.array([x,y,0.])
    p[:,2] = np.repeat(samples,segments)
    j = np.arange(len(p)-segments)
    k = j+1-(j%segments==segments-1)*segments
    faces = np.vstack([np.c_[j,k,k+segments],np.c_[j,k+segments,j+segments]])
    a.donor(Panel(p,n,np.zeros((len(p),2)),faces,0),c,style)
    for s,z in [(-1,lo),(1,hi)]:
        first = len(a.styles)
        rim = [(0.,.995,c),(.004,1.067,c*.87),(.016,1.067,c*.99),(.02,.992,c*1.33),
               (.02,.901,PIN*.694),(-r*1.317,.888,PITCH)]
        aperture(a,(x,y,z),r,rim,(0.,0.,s),segments,style)
        # The back of the recess stays after its front disc clears.
        a.mode = FIXED
        a.face(np.c_[x+.914*r*np.cos(q),y+.914*r*np.sin(q),
                     z+np.zeros_like(q)-s*r*1.23][::s],PITCH*.16)
        a.mode = COAT
        mark_port(a,first,port)
        if covered and s<0:
            first = len(a.styles)
            a.pin((x,y,z-.003),(x,y,z-.014),r*.884,c*.84,segments)
            a.pin((x,y,z-.014),(x,y,z-.021),r*.803,c*.915,segments)
            a.pin((x,y,z-.018),(x,y,z-.024),r*.116,c*.757,12)
            for n in range(8):
                t = n*pi*.25
                u,v = x+r*.707*np.cos(t),y+r*.707*np.sin(t)
                a.pin((u,v,z-.019),(u,v,z-.024),r*.039,c*.46,8)
            mark_port(a,first,port,7)


def band(a,x,y,z,r,width,c,n=20):
    profile = [(0.,.989,c),(.004,1.052,c*1.22),(width-.004,1.052,c),(width,.989,c*.822)]
    aperture(a,(x,y,z-.5*width),r,profile,n=n)


def hood(a,y,r,start,end,half,w,c):
    # Formed fenders with a rolled outer edge and two stay brackets.
    for s in [-1,1]:
        x = half*s
        a.box((x,y,(end+start)*.5),(w,.065,end-start),c,.021)
        a.box((x+s*w*.476,y-.028,(end+start)*.5),(.034,.082,end-start),c*.79)
        for t,z in [(-1.,start),(1.,end)]:
            a.box((x,y-.103,z+t*.082),(w,.064,.285),c*.89,.014,spin('x',t*.819))
            a.pin((x-s*w*.6,y-.242,z-t*.113),(x+s*w*.29,y-.054,z-t*.116),.022,DULL)
        depth = y-r*.575-.194
        a.box((x,y-depth*.5-.177,end+.175),(w,depth,.047),RUB,style=RUBBER)
        a.box((x,y-.237,end+.201),(w-.046,.065,.026),DULL,style=FIXED)
        for j in range(4):
            stud(a,(x+w*(j-1.5)*.198,y-.237,end+.212),(0,0,.016),.015)


def pads(a,x,y,z,r,c):
    # Spare in a cradle behind the cab. No tread contact simulation here.
    center = np.array((x,y,z))
    a.pin(center-[0.,0.,.184],center+[0.,0.,.184],r*.952,BOOT,30,RUBBER)
    for j in range(34):
        angle = tau*j/34
        u = spin('z',angle)
        for side in [-1.,1.]:
            q = center+u@np.array([r*.956,.018*side,.093*side])
            a.box(q,(.052,.085,.177),RUB,.017,u@spin('x',side*.356),RUBBER)
    for s in [-1.,1.]:
        a.pin(center+[0.,.0,.182*s],center+[0.,0.,.211*s],r*.586,c*.747,28)
        a.pin(center+[0.,.0,.208*s],center+[0.,0.,.224*s],r*.343,DULL,18)
        a.pin(center+[0.,.0,.218*s],center+[0.,0.,.241*s],r*.177,c*.926,16)
        for j in range(8):
            v = center+[np.cos(j*pi/4)*r*.248,np.sin(j*pi/4)*r*.248,.223*s]
            stud(a,v,(0,0,.028*s),r*.029)
