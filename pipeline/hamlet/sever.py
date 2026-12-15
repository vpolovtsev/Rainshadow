"""[FICTIONAL] Make an irregular breach without changing the playable footprint.

The source half-plane is still the limit of the passable front. Subdivide a
narrow band *behind* it along oblique courses. On each course the broken edge
is a plane, so both sides of every intersection use identical points and
texture coordinates. Only the breach variant gets exposed core geometry.
"""
from pathlib import Path
from struct import pack
import numpy as np

EDGE=26
MORTAR=4
WOOD=6
IRON=3
RUST=5
PITCH=.303
MAX_CUT=1.23


def halves(p,d):
    """Clip a convex face. Return both halves and their common segment."""
    left=[]
    right=[]
    seam=[]
    for j,b in enumerate(p):
        a=p[j-1]
        if d[j-1]*d[j]<0.:
            q=a+(b-a)*(d[j-1]/(d[j-1]-d[j]))
            left.append(q)
            right.append(q)
            seam.append(q[:3])
        if d[j]<=0.: left.append(b)
        if d[j]>=0.: right.append(b)
        if d[j]==0.: seam.append(b[:3])
    return np.asarray(left),np.asarray(right),seam


class Faces:
    def __init__(self):
        self.pts=[]
        self.faces=[]
        self.count=0

    def push(self,p):
        if len(p)<3: return
        self.pts.append(p)
        v=self.count
        for k in range(1,len(p)-1): self.faces.append((v,v+k+1,v+k))
        self.count+=len(p)

    def arrays(self):
        return np.concatenate(self.pts),np.asarray(self.faces,dtype='<i4')


class Core:
    """Small lips, splintered rafters and exposed courses, grouped for collapse."""
    def __init__(self,faces,rng):
        self.faces=faces
        self.rng=rng
        self.bays={}
        self.heights=[]
        self.ribs=0
        self.cases=0
        self.sheets=0
        self.walls=0

    def facet(self,corners,layer,tone,back=False):
        p=np.array(corners)
        p[:,2]=np.maximum(p[:,2],.011)
        tangent=p[1]-p[0]
        n=np.cross(tangent,p[-1]-p[0])
        norm=np.linalg.norm(n)
        if norm<.000001: return
        n/=norm
        tangent/=np.linalg.norm(tangent)
        uv=np.stack((p@tangent,p@np.cross(n,tangent)),axis=1)/1.12
        v=np.empty((len(p),14))
        v[:,:3]=p
        v[:,3:6]=n
        v[:,6:8]=uv
        v[:,8:10]=[layer,EDGE]
        v[:,10:13]=np.sqrt(np.clip(tone,0,1))
        v[:,13]=.47
        self.faces.push(v)
        if back:
            q=v[::-1].copy()
            q[:,3:6]*=-1.
            self.faces.push(q)

    def timber(self,start,tip,width,height,layer,shade):
        axis=tip-start
        up=np.array([0.,1.,0.])
        across=np.cross(axis,up)
        across/=max(.0001,np.linalg.norm(across))
        up=np.cross(across,axis)
        up/=max(.0001,np.linalg.norm(up))
        side=across*width*.5
        half=up*height*.5
        lo=[start+side-half,start+side+half,start-side+half,start-side-half]
        # The bare end is skew, with two shorter splinters beside it.
        hi=[tip+.83*(p-start)+axis*self.rng.uniform(-.073,.086) for p in lo]
        for i in range(4):
            self.facet([lo[i-1],lo[i],hi[i],hi[i-1]],layer,shade,True)
        self.facet(hi,layer,shade*1.39,True)
        self.ribs+=1
        if layer!=WOOD: return
        for j in range(2):
            anchor=hi[j]
            end=anchor+axis*self.rng.uniform(.11,.29)-up*self.rng.uniform(.005,.084)
            self.facet([anchor,anchor+(hi[j+1]-anchor)*.48,end],layer,shade*1.47,True)

    def block(self,p,size,material,tint,angle=0.):
        mid=np.array(p)
        c,s=np.cos(angle),np.sin(angle)
        axes=np.array([[c,s,0.],[-s,c,0.],[0.,0.,1.]])*np.asarray(size)[:,None]*.5
        for i in range(3):
            u=axes[(i+1)%3]
            for d in (-1.,1.):
                at=mid+axes[i]*d
                side=axes[(i+2)%3]*d
                face=[at-u-side,at+u-side,at+u+side,at-u+side]
                self.facet(face,material,tint*(.86 if i==1 and d<0. else 1.))

    def cable(self,start,stop,slack,tint):
        a=start
        for j in range(1,12):
            t=j/11.
            p=start+t*(stop-start)-[0.,slack*4.*t*(1.-t),0.]
            u=np.cross([0.,0.,1.],p-a)
            u=u*.009/max(.001,np.linalg.norm(u))
            self.facet([a+u,p+u,p-u,a-u],RUST,tint,True)
            a=p

    def cabinet(self,center):
        # The shallow cases in houses.py survive as complete objects. Open
        # drawers and shelf frames read through the cut even at command height.
        x,y,z=center
        ground=y-.53
        front=z-.275
        wall=z*(.43/.19)-.042
        rng=self.rng
        pale=np.array([.88,.813,.692])
        oak=np.array([.729,.56,.401])
        iron=np.array([.179,.154,.119])
        if front<1.2:
            self.block([x,ground-.033,z+.24],[1.659,.058,1.13],MORTAR,pale*.62)
        for j in range(3):
            left=x-.48+j*.48
            pushed=rng.choice([.043,.037,.038,.127,.205])
            self.block([left,y-.026,front-.022],[.455,.897,.055],WOOD,oak*rng.uniform(.37,.64))
            self.block([left,y+.248,front-pushed*.5-.044],[.425,.184,pushed],WOOD,oak*.69)
            self.block([left,y+.252,front-pushed-.087],[.123,.039,.041],RUST,iron)
        # Shelves sit just in front of the remaining wall plane.
        y0=ground+1.56
        self.block([x,y0+.382,wall-.024],[1.279,.787,.043],WOOD,oak*.314)
        for sign in [-1.,1.]:
            self.block([x+.618*sign,y0+.398,wall-.113],[.057,.82,.245],WOOD,oak)
        for j in range(3):
            step=y0+j*.385
            self.block([x,step,wall-.118],[1.28,.054,.234],WOOD,pale)
            if j<2:
                for k in range(rng.integers(1,5)):
                    h=rng.uniform(.141,.27)
                    self.block([x-.434+k*.214,step+.023+h*.5,wall-.152],[.179,h,.165],
                               MORTAR,pale*rng.uniform(.31,.85),rng.uniform(-.074,.072))
        for _ in range(8):
            r=rng.uniform(.054,.183)
            self.block([x+rng.uniform(-.61,.61),y+.6+rng.uniform(.0,.029),z+rng.uniform(-.181,.154)],
                       [r,.054,r*.672],MORTAR,pale*rng.uniform(.4,1.12),rng.uniform(-.17,.17))
        if rng.random()<.76:
            sign=np.sign(x)
            self.timber(np.array([x-.53*sign,y+.612,z]),np.array([x+.49*sign,y0+.49,wall-.179]),
                        .124,.066,WOOD,pale)
        if rng.random()<.83:
            self.cable(np.array([x-.61,y0+.39,wall-.163]),np.array([x+.592,y0+.752,wall-.133]),
                       rng.uniform(.398,1.019),iron)
        self.cases+=1

    def _course(self,a,b,axis,dark,layer,lo):
        rng=self.rng
        center=.5*(a+b)
        if center[2]<.055: return
        # Step each fragment forward a little. Keep the edge behind the
        # walk, with the cut surface carried around the near corner.
        lip=min(center[2]*.46,rng.uniform(.014,.138))
        def extend(p):
            return p-axis*dark+np.array([0.,0.,-min(p[2]*.74,lip*rng.uniform(.58,1.2))])
        x,y=extend(a),extend(b)
        shade=lo*rng.uniform(.52,1.19)
        self.facet([a,b,y,x],layer,shade,True)
        if lip>.052:
            shift=np.array([0.,0.,.108])
            self.facet([x,y,y+shift,x+shift],layer,shade*.72,True)
            self.facet([a,x,x+shift],layer,shade*.83,True)
            self.facet([b,y+shift,y],layer,shade*.77,True)

    def expose(self,segment,kind,layer,n):
        if len(segment)!=2: return
        a,b=segment
        length=np.linalg.norm(b-a)
        if length<.007: return
        center=.5*(a+b)
        x,y,z=center
        if y<.25 or kind in [7,12]: return
        if 32<=kind<64 and abs(n[0])>.83 and n[0]*x>.6:
            mineral=layer in [0,1,4]
            hue=np.array([.765,.527,.379]) if mineral else np.array([.692,.563,.443])
            core=MORTAR if mineral else WOOD
            self._course(a,b,n,.19 if mineral else .115,core,hue)
            self.walls+=1
            self.heights.append(z)
        if y<2.16 or n[1]<.63: return
        if kind>=64 or layer in [2,3,8,9] or (kind==0 and layer==6):
            thickness=.096 if layer in [0,1,2,9] else .053
            metal=layer in [3,5,10]
            tone=np.array([.54,.472,.414]) if metal else np.array([.646,.543,.449])
            self._course(a,b,n,thickness,RUST if metal else MORTAR,tone)
            self.sheets+=1
            self.heights.append(z)
            # Group tiny edges from roof corrugations in one physical bay.
            # A high lip wins over a joist or ceiling at the same station.
            u=int(np.floor(x/.472))
            if u not in self.bays or self.bays[u][1]<y: self.bays[u]=center

    def finish(self):
        rng=self.rng
        timber=np.array([.642,.52,.408])
        metal=np.array([.47,.423,.375])
        for bay,p in sorted(self.bays.items()):
            x,y,z=p
            if z<.21 or rng.random()<.16: continue
            # Short rafters drawn from the cut surface, followed by a few
            # torn strips that sag at their free ends. No part touches the walk.
            length=rng.uniform(.61,.98)
            tip=-min(z-.029,rng.uniform(.282,.761))
            drop=rng.uniform(.055,.29)
            start=p+np.array([0.,-.073,.13])
            end=p+np.array([rng.uniform(-.067,.067),-drop,tip*length])
            if rng.random()<.69:
                self.timber(start,end,.108,.143,WOOD,timber*rng.uniform(.49,1.12))
            else:
                self.timber(start,end,.17,.041,IRON,metal)
            if rng.random()<.62:
                a=end
                for j in range(rng.integers(2,6)):
                    b=a+np.array([rng.uniform(-.04,.045),-rng.uniform(.06,.16),
                                  max(.018-a[2],rng.uniform(-.051,.061))])
                    self.timber(a,b,.043,.019,RUST,metal*.62)
                    a=b


def area(v,t):
    a,b,c=v[t,:3].transpose(1,0,2)
    return np.linalg.norm(np.cross(b-a,c-a),axis=1).sum()*.5


def reduce_shell(key,v,tri,folder):
    if key in ('station4','station5'): return v,tri
    # A one-dimensional change of section keeps a shared cut through
    # tile, felt, the timber directly below it and both faces of every wall.
    seed=sum((i+6)*ord(c) for i,c in enumerate(key))
    rng=np.random.default_rng(99287+seed)
    table=np.arange(-96,97,dtype=float)
    z=.47+.17*np.sin(.39*table+.72*seed)+.145*np.sin(.84*table+seed)
    z+=rng.uniform(-.26,.28,len(table))
    z+=.285*np.exp(-((table-rng.uniform(-12,12))/5.)**2)
    z=np.clip(z,.141,MAX_CUT)
    stride=np.array([1.,rng.uniform(.67,.854),0.])/PITCH
    pieces=Faces()
    skin=Core(pieces,rng)
    anchors,first,counts=np.unique(tri[:,0],return_index=True,return_counts=True)
    cabinets=set()
    for start,i,count in zip(anchors,first,counts):
        poly=v[start:start+count+2]
        layer,kind=poly[0,8:10]
        near=poly[:,2].min()
        far=poly[:,2].max()
        # Keep a full case and its shallow top together. Match the complete
        # footprint from houses.py so no unrelated door or table is captured.
        if layer==WOOD and kind==0 and count==2 and start+48<=len(v):
            face=np.ptp(poly[:,:3],axis=0)
            if abs(face[0]-1.5)<.0001 and abs(face[1]-1.04)<.0001 and face[2]<.001:
                case=v[start:start+24,:3]
                top=v[start+24:start+48,:3]
                if (np.allclose(np.ptp(case,axis=0),[1.5,1.04,.55],atol=.0001)
                        and np.allclose(np.ptp(top,axis=0),[1.59,.09,.62],atol=.0001)):
                    cabinets.update(range(start,start+48,4))
                    skin.cabinet((case.min(0)+case.max(0))*.5)
        if start in cabinets or layer>=16 or kind in [7,12] or near>=MAX_CUT:
            pieces.push(poly)
            continue
        if far<.14:
            p=poly.copy()
            p[:,8]+=16
            pieces.push(p)
            continue
        us=poly[:,:3]@stride+96
        low=int(np.floor(np.min(us)))
        high=int(np.floor(np.max(us)))+2
        assert low>=0 and high<=len(z),(key,low,high)
        if near>=np.max(z[low:high]):
            pieces.push(poly)
            continue
        if far<=np.min(z[low:high]):
            p=poly.copy()
            p[:,8]+=16
            pieces.push(p)
            continue
        for a,b,c in tri[i:i+count]:
            # Preserve the original diagonals across nonplanar courses.
            rest=v[[a,c,b]]
            while len(rest)>=3:
                u=rest[:,:3]@stride+96
                k=int(np.floor(u.min()+1.e-8))
                if u.max()>k+1+1.e-8:
                    p,rest,_=halves(rest,u-(k+1))
                else:
                    p=rest
                    rest=()
                if len(p)<3: continue
                t=p[:,:3]@stride+96-k
                d=p[:,2]-(z[k]+t*(z[k+1]-z[k]))
                if d.min()>=0.:
                    pieces.push(p)
                elif d.max()<=0.:
                    front=p.copy()
                    front[:,8]+=16
                    pieces.push(front)
                else:
                    front,rear,seam=halves(p,d)
                    front[:,8]+=16
                    pieces.push(front)
                    pieces.push(rear)
                    skin.expose(seam,kind,layer,p[0,3:6])
    skin.finish()
    data,faces=pieces.arrays()
    edge=data[:,9]==EDGE
    assert np.isfinite(data).all()
    source_area=area(v,tri)
    partitioned=area(data,faces[~edge[faces[:,0]]])
    assert np.isclose(source_area,partitioned,rtol=.000003),(key,source_area,partitioned)
    retained=(data[:,8]<16.)&(data[:,9]!=12)
    rear=faces[retained[faces[:,0]]]
    assert np.all(retained[rear]) and data[retained,2].min()>=-1.e-5,(key,data[retained,2].min())
    used,map_to=np.unique(rear,return_inverse=True)
    subset=data[used]
    core_count=edge[used].sum()
    assert core_count>=48,(key,skin.sheets,skin.walls)
    # Store the open building separately. Intact streets keep their original
    # small meshes and the extra triangles are needed only after a breach.
    with (Path(folder)/(key+'.opening')).open('wb') as file:
        file.write(pack('<IIIII',len(used),rear.size,int(core_count),skin.ribs,skin.walls))
        for chunk in (subset[:,:3],subset[:,3:6],subset[:,6:8],subset[:,8:10],subset[:,10:14]):
            file.write(chunk.astype('<f4').tobytes())
        file.write(map_to.astype('<i4').tobytes())
    print('Torn',key,len(used),'vertices',skin.sheets,'roof',skin.walls,'wall',skin.ribs,'ribs',skin.cases,'cases',flush=True)
    return data,faces
