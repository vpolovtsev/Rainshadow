# [FICTIONAL] Small mesh features added around the original contact hulls.
# The dynamics bake handles the load-bearing shapes. Thin steel, torn wood
# and surface ridges share their parent's final motion and support point.
from math import cos,sin,pi
import numpy as np
from settle import TIMBER,STEEL,CEMENT,TIN,PLASTER,BRICK,SLATE,TILE,TAR

class Detail:
    def __init__(self,rng,partial):
        self.rng=rng
        self.partial=partial
        self.rows=[]

    def keep(self,local,triangles,layer,tag,shade,uv=None):
        pts=np.asarray(local)
        prim=pts[np.asarray(triangles)]
        world=prim@self.axes.T+self.pos
        if self.partial and world[:,:,2].max()>.259: return
        if world[:,:,1].min()>2.151: return
        # The winding order expected by the game is clockwise.
        n=np.cross(prim[:,1]-prim[:,0],prim[:,2]-prim[:,0])
        length=np.linalg.norm(n,axis=1)
        good=length>.000001
        n=n[good]/length[good,None]
        if not len(n): return
        prim=prim[good]
        if uv is None:
            side=np.argmax(abs(n),axis=1)
            s=np.where((side==0)[:,None],prim[:,:,2],prim[:,:,0])
            t=np.where((side==1)[:,None],prim[:,:,2],-prim[:,:,1])
            uv=np.stack((s,t),axis=2)*.862+self.seed
        else: uv=np.asarray(uv)[np.asarray(triangles)][good]
        self.rows.append((world[good,::-1],n@self.axes.T,uv[:,::-1],layer,shade,self.pos,self.times,tag))

    def splinter(self,p,q,width,depth,shade,tag=27):
        a=np.asarray(p)
        b=np.asarray(q)
        d=b-a
        u=np.cross(d,np.eye(3)[np.abs(d).argmin()])
        u*=width*.5/max(np.linalg.norm(u),1.e-6)
        v=np.cross(d,u)
        v*=depth*.5/max(np.linalg.norm(v),1.e-6)
        points=[a-u-v,a+u-v,a+u+v,a-u+v,b+v*.319,b-u*.418-v*.079]
        self.keep(points,[[0,2,1],[0,3,2],[0,1,4],[1,2,4],[2,3,5],[3,0,5],[0,4,5],[2,5,4]],
                  TIMBER,tag,shade)

    def cable(self,p,delta,width):
        axis=np.asarray(delta)
        unit=axis/np.linalg.norm(axis)
        u=np.cross(unit,np.eye(3)[np.abs(unit).argmin()])
        u=u/np.linalg.norm(u)
        v=np.cross(unit,u)
        n=5
        shape=np.stack([width*(cos(2*pi*k/n)*u+sin(2*pi*k/n)*v) for k in range(n)])
        rings=[]
        triangles=[]
        sag=self.rng.uniform(-.19,.16)
        turn=self.rng.uniform(-.24,.23)
        for i in range(6):
            t=i/5.
            shift=np.array([turn*t**2,sag*t*t-.051*t,.05*sin(t*6.)])
            rings.extend(p+axis*t+shift+shape)
            if i:
                for j in range(n):
                    a,b=(i-1)*n+j,(i-1)*n+(j+1)%n
                    triangles.extend([[a,b,a+n],[a+n,b,b+n]])
        self.keep(rings,triangles,STEEL,28,[.489,.329,.219])

    def sheet(self,size,cover):
        # Form one thin roof skin with a folded side and split, scalloped
        # ends. Keep a fixed rhythm to the ribs while varying their wear.
        w,h,d=size
        count=max(11,round(w/.054))
        points=[]
        faces=[]
        rng=self.rng
        theta=rng.uniform(0.,pi)
        side=rng.choice([-1.,1.])
        corner=rng.choice([-1.,1.])
        bend=rng.uniform(.098,.358)
        amount=rng.uniform(.017,.029)
        exposed=rng.choice([-1.,1.])
        start=rng.uniform(.521,.809)
        crease=rng.uniform(.09,.26)
        damaged=rng.integers(1,count)
        for i in range(count+1):
            u=i/count
            x=(u-.5)*w
            length=rng.uniform(-.017,.016)
            if abs(i-damaged)<3: length-=rng.uniform(.012,.116)
            for j in range(6):
                v=j/5.
                z=(v-.5)*d
                edge=max(0.,(side*x/w+.5-start)/(1.-start))
                tip=(corner*z/d+.5)
                split=max(0.,(tip-.65)/.35)
                z+=length*corner*split
                offset=amount*sin(i*pi*.772+theta)
                fold=bend*edge**1.42*(.185+.815*tip)
                shift=.415*fold+crease*split*edge*.198
                height=offset+.018*sin(x*4.15+z*3.13+theta)+fold*exposed
                points.append([x-side*shift,height,z])
                if i and j:
                    a=i*6+j
                    faces.extend([[a-7,a-6,a],[a-7,a,a-1]])
        both=faces+[face[::-1] for face in faces]
        # Both faces follow the same ridges even if the sheet lands inverted.
        a=np.asarray(points)
        if self.partial and (a@self.axes.T+self.pos)[:,2].max()>.244: return False
        if self.pos[1]>2.: return False
        shade=np.array([.711,.719,.725])*rng.uniform(.681,1.065)
        if rng.random()<.312: shade*=np.array([1.07,.81,.683])
        self.keep(a,both,cover,29,shade)
        return True

    def plate(self,points,material,tint,roof):
        # Retain the contact hull and interpolate its two faces at the same
        # perimeter samples. A variable number of inward cuts break up the
        # corners. Two more ridged rings expose the core along the edge.
        rng=self.rng
        w,_,d=np.ptp(points,axis=0)
        count_x=max(4,round(w/.179))
        count_z=max(3,round(d/.165))
        cx=np.arange(count_x)/count_x
        cz=np.arange(count_z)/count_z
        ring=np.vstack([np.c_[cx,cx*0],np.c_[1+cz*0,cz],
                        np.c_[1-cx,cx*0+1],np.c_[cz*0,1-cz]])-.5
        n=len(ring)
        radial=rng.uniform(.919,1.,n)
        corners=[0,count_x,count_x+count_z,count_x*2+count_z]
        radial[corners]=rng.uniform(.707,.924,4)
        for i in range(rng.integers(1,4)):
            c=rng.integers(n)
            depth=rng.uniform(.094,.241) if roof else rng.uniform(.188,.421)
            radial[c]-=depth
            radial[c-1]-=depth*.45
            radial[(c+1)%n]-=depth*.28
        outer=ring*np.maximum(radial,.438)[:,None]
        surface=points.reshape(2,2,2,3)
        base=np.array([0.,1.])
        layers=[]
        # Keep one continuous outside boundary even where the mortar
        # surface crumbles away from a surviving painted face.
        for y0,y1,r0,r1 in [(0.,.024,.913,1.),(.177,.421,.92,1.017),
                             (.556,.869,.946,1.028),(.974,1.,.892,.994)]:
            xy=outer*rng.uniform(r0,r1,(n,1))+.5
            y=rng.uniform(y0,y1,n)
            u,v=xy.T
            a=1.-np.abs(u[:,None]-base)
            b=1.-np.abs(y[:,None]-base)
            c=1.-np.abs(v[:,None]-base)
            layers.append(np.einsum('si,sj,sk,ijkm->sm',a,b,c,surface))
        centers=surface.mean(axis=(0,2))
        local=np.vstack(layers+[centers])
        world=local@self.axes.T+self.pos
        if (self.partial and world[:,2].max()>.253) or world[:,1].min()>2.11:
            return False
        i=np.arange(n)
        j=(i+1)%n
        k=i*0+4*n
        bottom=np.c_[k,i,j]
        top=np.c_[k+1,j+3*n,i+3*n]
        faces=np.vstack([bottom,top])
        tag=23
        layer=material
        if material==PLASTER:
            tag=30
        elif material==CEMENT:
            tag=33
        shade=np.array(tint)*rng.uniform(.86,.998)
        self.keep(local,faces,layer,tag,shade)
        strips=np.vstack([np.c_[i,i+n,j+n],np.c_[i,j+n,j]])
        sides=np.vstack([strips, strips+n, strips+2*n])
        # Thin tar and slate plates retain a dark core. Larger broken
        # walls reveal aggregate, clay and weathered mortar on the cut.
        core=np.array([.896,.851,.798])
        if material in (TAR,SLATE): core=np.array([.527,.523,.511])
        if material in (BRICK,TILE): core=np.array([.941,.619,.438])
        self.keep(local,sides,CEMENT,32,core*rng.uniform(.744,1.053))
        return True

    def chips(self,points,kind,c):
        # Mortar and aggregate interrupt the clean edges. Keep a few broad
        # undisturbed faces instead of putting the same facet on every side.
        for j in range(2 if kind=='block' else 5):
            corner=points[self.rng.integers(len(points))]
            u=corner*.829
            r=self.rng.uniform(.018,.064)
            p=corner*.988+self.rng.uniform(-r,r,3)
            vertex=[u,p,p+[r,.0,.0],p+[.0,r*.74,.0],p+[.0,-r*.21,r]]
            faces=[[0,1,2],[0,2,3],[0,3,4],[0,4,1],[1,3,2],[1,4,3]]
            self.keep(vertex,faces,CEMENT,24,np.array(c)*self.rng.uniform(.651,.922))

    def build(self,item,local,pos,axes,times):
        self.pos,self.axes,self.times=pos,axes,times
        self.seed=self.rng.random(2)
        self.rows=[]
        w,h,d=np.ptp(local,axis=0)
        kind=item['kind']
        material=item['layer']
        r=self.rng
        self.replaced=False
        if ((kind=='slab' and material in (CEMENT,BRICK,PLASTER))
                or (kind=='panel' and material in (SLATE,TAR,TILE))):
            self.replaced=self.plate(local,material,item['tint'],kind=='panel')
        if kind=='slab' and material in (CEMENT,BRICK,PLASTER):
            if material==CEMENT and r.random()<.85:
                side=r.choice([-1,1])
                for j in range(r.integers(2,5)):
                    start=np.array([w*.21*side,.0,d*(j-1.5)*.136])
                    delta=[side*r.uniform(.418,1.041),r.uniform(-.092,.174),r.uniform(-.131,.096)]
                    self.cable(start,delta,r.uniform(.009,.016))
            self.chips(local,kind,item['tint'])
        elif kind=='block' and w>.491 and r.random()<.547:
            self.chips(local,kind,item['tint'])
        elif kind in ('beam','batten') and material==TIMBER:
            side=r.choice([-1,1])
            for j in range(r.integers(2,6)):
                a=np.array([side*r.uniform(.292,.399)*w,r.uniform(-.12,.23)*h,r.uniform(-.268,.272)*d])
                b=a+[side*r.uniform(.167,.472),r.uniform(-.066,.071),r.uniform(-.067,.092)]
                self.splinter(a,b,r.uniform(.024,.071),r.uniform(.021,.052),[.893,.734,.543])
        elif kind=='panel' and material==TIN:
            self.replaced=self.sheet([w,h,d],material)
        return self.rows
