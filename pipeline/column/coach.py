"""[FICTIONAL] Moving inspection subjects. The coordinates belong to the
Rainshadow art and fit the driver poses, suspension and split damage shells.
See reference/patrol/SOURCES.txt for credits and adjustments.
"""
import numpy as np

from foundry import (spin, daylight, rgb, unit, Skin, BOOT, DARK, DULL, PIN,
                     COAT, FIXED, RUBBER, PRISM)
from motor import Carrier, PEAT, stud
from source import Panel
from steelparts import grab, cable

# Half track, width, radius and rolling centres in the display meshes.
WHEELS = {
    130:(1.072, .413, .568, [-1.918, 1.985]),
    131:(.960, .349, .500, [-1.850, 1.850]),
    132:(.937, .407, .568, [-1.752, 1.752]),
    133:(1.062, .383, .574, [-1.930, 1.913]),
}
PAINT = {130:'b29b79', 131:'70764a', 132:'7d7f58', 133:'b2a285'}


class Patrol(Carrier):
    def __init__(self,key):
        super().__init__(key,PAINT[key])
        self.bind=WHEELS[key]
        self.guards=[]
        self.bolted=Skin()

    def write(self,quick=False):
        out=self.out
        for label,s in [('Lower',self.base),('Upper',self.upper),('Tube',self.rack)]:
            if not s.parts:
                assert quick
                continue
            mesh,colour=s.assembly(.44 if quick else .26)
            out.surface([mesh],'paint'+label,colour,ao=False)
        if self.trim.parts:
            self.trim.surface(out,'trim',ao=False)
        if self.bolted.parts:
            mesh,colour=self.bolted.assembly(.44 if quick else .26)
            out.surface([mesh],'trimLower',colour,ao=False)
        if self.cloth.parts:
            self.cloth.surface(out,'textile',ao=False)
        # Assemble first. Include the original paint in the shadow of
        # new door hardware, steps and spare. Keep the glazing clear.
        steel=[Panel(*s[:4],0) for s in out.surfaces]
        shade=daylight(steel,6 if quick else 54)
        cursor=0
        for s,p in zip(out.surfaces,steel):
            n=len(p.position)
            light=shade[cursor:cursor+n,None]
            if s[5]=='paintUpper':
                light=.205+.795*light
            s[4][:]*=light
            cursor+=n
        out.surface(self.panes,'glazing',ao=False)
        if self.guards: out.surface(self.guards,'visionUpper',ao=False)
        for xyz,n,uv,ix,tint,label,*_ in out.surfaces:
            assert all(np.isfinite(f).all() for f in (xyz,n,uv,tint)),label
            assert ix.min()>=0 and ix.max()<len(xyz)
        out.write()
        counts={s[5]:len(s[3]) for s in out.surfaces}
        print(self.key,sum(counts.values()),'faces',counts,flush=True)


def plate(a,rim,depth,c,mode=COAT,edge=.0):
    # Extrude a convex face into its seat. The narrow bevel leaves a
    # highlight on exposed folds even when looking almost straight on.
    p=np.array(rim,dtype=float)
    direction=np.asarray(depth)
    if np.cross(p[1]-p[0],p[2]-p[0])@direction>0:
        p=p[::-1]
    a.mode=mode
    n=unit(direction)
    a.face((p+direction)[::-1],c*.728)
    if edge>0:
        q=p+n*edge
        a.loft(p+direction,q,c*.887)
        v=unit(np.roll(p,-1,0)-p)
        inner=p+unit(v-np.roll(v,1,0))*edge*1.16
        a.loft(q,inner,c*1.133)
        p=inner
    else:
        a.loft(p+direction,p,c*.921)
    a.face(p,c)
    a.mode=COAT


def border(a,outer,inner,c,width):
    # Flush ring around the opening. Keep the aperture as an actual hole.
    p=np.array(outer)
    q=np.array(inner)
    a.loft(p,q,c)
    delta=np.asarray(width)
    a.loft(p+delta,p,c*.82)
    a.loft(q,q+delta,c*.532)
    a.loft(q+delta,p+delta,c*.415)


def gasket(m,rim,n,front=False,seal=.019,back=.036):
    p=np.asarray(rim)
    outward=np.asarray(n)
    if np.cross(p[1]-p[0],p[3]-p[0])@outward<0:
        p=p[[1,0,3,2]]
    m.glass(p,front)
    for u,v in zip(p,np.roll(p,-1,axis=0)):
        m.base.pin(u,v,seal,BOOT,9,RUBBER)
        m.base.pin(u-outward*back,v-outward*back,seal*1.4,m.c*.57,7,COAT)
        m.base.pin(u+outward*seal*.52,v+outward*seal*.52,seal*.42,PEAT,7,RUBBER)


def pin_line(a,start,end,count,n,r=.011,c=PIN):
    for v in np.linspace(start,end,count):
        stud(a,v,n,r,c)


def catch(a,s,x,y,z,c):
    a.box((s*x,y,z),(.043,.084,.191),c*.719,.009)
    a.box((s*(x+.02),y,z),(.017,.066,.122),DARK,.005,style=RUBBER)
    grab(a,(s*(x+.019),y+.017,z),(.0,.0,.151),(.049*s,.0,.0),PEAT,.014)
    stud(a,(s*(x+.027),y-.017,z+.082),(.009*s,.0,.0),.013)


def stalk(a,s,x,h,z,base,w=.167,height=.328):
    # A long bent arm, rubber bellows, mirror casing and reflective face.
    c=np.array([x*s,h,z])
    plate(a,[base+np.array((.0,i,j)) for i,j in [(-.089,-.07),(.089,-.07),(.089,.07),(-.089,.07)]],
          [-.022*s,.0,.0],DULL,FIXED,.004)
    end=c+[.0,-height*.31,-.052]
    cable(a,[base,base+[.051*s,.0,-.015],end+[-.084*s,-.034,-.041],end],.018,BOOT,9)
    a.pin(base,base+[.069*s,.0,-.018],.033,DULL,12)
    a.pin(end,c+[.0,height*.24,-.052],.031,PEAT,12)
    rot=spin('y',-.337*s)
    a.box(c,(w,height,.084),BOOT,.029,rot,RUBBER)
    a.box(c+rot@[.0,.0,.044],(w-.026,height-.031,.011),rgb('76929a'),.006,rot,PRISM)


def service(a,s,x,y,z,c):
    # Paired hinge knuckles and a polished centre pin.
    a.box((x*s,y,z),(.052,.122,.167),c*.95,.01)
    p=np.array([(x+.034)*s,y,z])
    a.pin(p-[.0,.069,.0],p+[.0,.069,.0],.021,PIN,9)
    for t in [-1,1]:
        f=p+[.0,t*.045,.0]
        a.pin(f-[.0,.022,.0],f+[.0,.022,.0],.03,c,10,COAT)
        for d in [-1.,1.]:
            stud(a,(s*(x+.024),y+.034*t,z+d*.063),(.011*s,0,0),.011,c*.619)


def underfloor(m,bottom,body):
    # A recessed centre tray and a dark independent support at each hub.
    # Preserve daylight under the nose, below the sills and between arms.
    half,w,r,axles=m.bind
    a,c=m.base,m.c
    z0,z1=axles
    mid=(z0+z1)*.5
    p=z1-z0
    a.box((0,bottom-.071,mid),(.79,.167,p+.64),PEAT,.041)
    a.box((0,bottom-.168,mid),(.464,.087,p-.46),BOOT,.032)
    for s in [-1,1]:
        a.box((s*.345,bottom-.152,mid),(.11,.077,p+.791),BOOT,.031)
        a.pin((s*.241,r-.014,z0),(s*.241,r-.014,z1),.052,PEAT,12)
        a.pin((s*.241,r-.014,z0+.76),(s*.241,r-.014,z1-.35),.094,DULL*.731,12)
        for i,z in enumerate(axles):
            a.pin((0,r,z),(s*(half-.116),r,z),.068,PEAT,10)
            a.pin((s*(half-.282),r,z),(s*(half-.144),r,z),.148,BOOT,14)
            a.pin((0,r,z),(s*.174,r,z),.164,DULL*.71,18)
            for t in [-1,1]:
                for h in [-.097,.096]:
                    a.pin((s*.279,r+h,z+.24*t),(s*(half-.191),r+h,z+.053*t),
                          .039,PEAT,9)
                pos=np.array([s*(half-.301),r-.036,z+t*.088])
                end=np.array([s*(half-.43),body,z+t*.109])
                a.pin(pos,end,.043,PIN*.59,12)
                a.pin(pos+(end-pos)*.44,end,.073,BOOT,12)
                for j in range(6):
                    p0=pos+(end-pos)*(.515+.073*j)
                    a.pin(p0,p0+[0,.012,0],.084,DULL*.842,9)


def window(p,rim,depth=.229,forward=.006):
    """Clip a convex aperture, retaining UV interpolation at the jamb.

    Some of the artist meshes have a closed shell as well as an opaque
    window. Use the orientation of the actual glazing, including its rake.
    """
    from foundry import merged
    points=np.asarray(rim,dtype='d')
    normal=unit(np.cross(points[1]-points[0],points[-1]-points[0]))
    center=points.mean(0)
    inward=unit(np.cross(normal,np.roll(points,-1,axis=0)-points))
    planes=[(n,v) for n,v in zip(inward,points)]
    planes+=[(normal,center-normal*depth),(-normal,center+normal*forward)]
    dirs=np.array([q[0] for q in planes])
    levels=np.array([q@v for q,v in planes])
    span=(p.position@dirs.T-levels)[p.faces]
    outside=(span.max(1)<=.0).any(1)
    empty=(span.min(1)>=.0).all(1)
    if outside.all():
        return p
    cloud=np.c_[p.position,p.normal,p.uv]
    corners=[]
    triangles=[]
    for face in p.faces[~(outside|empty)]:
        poly=list(cloud[face])
        for n,h in zip(dirs,levels):
            inner,outer=[],[]
            for j,b in enumerate(poly):
                a=poly[j-1]
                va,vb=n@a[:3]-h,n@b[:3]-h
                if va*vb<0:
                    edge=a+(b-a)*(va/(va-vb))
                    inner.append(edge)
                    outer.append(edge)
                if vb>=0:
                    inner.append(b)
                if vb<=0:
                    outer.append(b)
            if len(outer)>=3:
                base=len(corners)
                corners.extend(outer)
                triangles.extend((base,base+t,base+t+1) for t in range(1,len(outer)-1))
            poly=inner
            if len(poly)<3:
                break
    if not triangles:
        return p.crop(outside)
    data=np.array(corners)
    f=np.array(triangles)
    a,b,c=data[f.T,:3]
    f=f[np.linalg.norm(np.cross(b-a,c-a),axis=1)>1.e-8]
    lip=Panel(data[:,:3],unit(data[:,3:6]),data[:,6:],f,p.material)
    result=merged([p.crop(outside),lip])
    result.material=p.material
    return result
