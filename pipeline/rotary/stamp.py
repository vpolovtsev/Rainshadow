"""[FICTIONAL] Conforming hatch rims, hinge lines and recessed inspection doors."""
import numpy as np
from embreex import rtcore_scene
from embreex.mesh_construction import TriangleMesh
from airframes import axis, unit, merged, PIN, RIM, FRAME, DARK, BOOT
from metalwork import X, UP, Z, WHITE, FLAT, INK, lamp
from seals import strip


def path(corners,pitch,closed=False):
    points=[]
    if closed:
        corners=[*corners,corners[0]]
    for a,b in zip(corners,corners[1:]):
        step=max(1,int(np.ceil(np.linalg.norm(np.array(a)-b)/pitch)))
        points.extend(np.linspace(a,b,step,endpoint=False))
    points.append(corners[-1])
    return np.array(points)


def rounded(z,y,w,h,rad):
    x,z0=w*.5-rad,z
    a=h*.5-rad
    return np.array([(z0+u*x+rad*np.cos(t),y+v*a+rad*np.sin(t))
                for i,(u,v) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)])
                for t in np.linspace(i*.5*np.pi,(i+1)*.5*np.pi,5)])


class Project:
    def __init__(self,m,indices,library):
        from airframes import imported
        src=imported(m.name,library)
        g=merged([src.panels[i] for i in indices])
        self.hull=m
        self.scene=rtcore_scene.EmbreeScene()
        self.geo=TriangleMesh(self.scene,g.position,g.faces)
        self.body=g

    def contact(self,s,coords):
        arr=np.array(coords,'f')
        pts=np.column_stack([np.full(len(arr),4*s),arr[:,1],arr[:,0]]).astype('f')
        d=np.zeros_like(pts)
        d[:,0]=-s
        hit=self.scene.run(pts,d,output=1)
        ids=hit['primID']
        mask=ids>=0
        p=pts+d*np.where(mask,hit['tfar'],4.)[:,None]
        a,b,c=self.body.normal[self.body.faces[ids].T]
        n=unit(a+hit['u'][:,None]*(b-a)+hit['v'][:,None]*(c-a))
        n[n[:,0]*s<0]*=-1.
        return p,n,mask

    def outline(self,s,corners,depth=.008,side=.006,step=.101,spacing=0.,
                closed=False,shade=None):
        t=self.hull.trim
        pts=path(corners,step,closed)
        p,n,ok=self.contact(s,pts)
        good=ok[1:] & ok[:-1] & (np.linalg.norm(np.diff(p,axis=0),axis=1)<step*1.9)
        if not good.any():
            return
        tangent=np.gradient(pts,axis=0)
        if closed:
            tangent[0]=tangent[-1]=(pts[1]-pts[-2])*.5
        cross=unit(np.cross(n,np.column_stack([np.zeros(len(pts)),tangent[:,1],tangent[:,0]])))
        base=self.hull.base
        shade=base if shade is None else shade
        prev=None
        for x,y,c in ((-1.,-.47,INK),(-1.12,.44,DARK),(-.842,.82,BOOT),
                      (-.762,1.,FRAME),(.541,1.,shade),(.876,.85,shade*1.45),(1.1,-.62,RIM)):
            cur=p+cross*x*side+n*y*depth
            if prev is not None:
                strip(t,np.stack([prev[:-1],prev[1:],cur[1:],cur[:-1]],axis=1)[good],c)
            prev=cur
        if spacing:
            # Keep a clear perimeter on the inside of the return. Reproject
            # at each fastening, since the panel itself can be compound curved.
            marks=[]
            perimeter=np.linalg.norm(np.diff(pts,axis=0),axis=1)
            lt=perimeter.sum()
            u=np.r_[0.,perimeter.cumsum()]
            for t0 in np.arange(spacing*.5,lt-spacing*.1,spacing):
                i=min(np.searchsorted(u,t0)-1,len(pts)-2)
                delta=unit(pts[i+1]-pts[i])
                marks.append(pts[i]+delta*(t0-u[i])+np.array([-delta[1],delta[0]])*.021)
            if marks:
                mark,v,valid=self.contact(s,marks)
                for a,b in zip(mark[valid],v[valid]):
                    if abs(b[0])>.34:
                        t.pin(a-b*.0038,a+b*.0054,.0072,shade*1.652,6)

    def hatch(self,s,z,y,w,h,r=.027,bolts=True):
        self.outline(s,rounded(z,y,w,h,min(r,h*.34,w*.34)),closed=True,
                     depth=.0072,side=.0062,spacing=.134 if bolts else 0.)
        for h0 in (-.26,.26):
            self.outline(s,[(z+h0*w-.09*w,y+h*.5),(z+h0*w+.09*w,y+h*.5)],
                         depth=.014,side=.016,step=.046,shade=RIM)

    def scoop(self,s,z,y,w,h,count=8):
        for a in np.linspace(-.42,.42,count)*h:
            self.outline(s,[(z-w*.44,y+a),(z+w*.44,y+a)],depth=.012,
                         side=.47*h/count,step=.076,shade=INK)
        self.hatch(s,z,y,w,h,.014,False)

    def grip(self,s,z,y,w,rise=.061):
        c,n,mask=self.contact(s,[(z-w*.5,y),(z+w*.5,y)])
        if not mask.all():
            return
        t=self.hull.trim
        for p,d in zip(c,n):
            t.pin(p-.016*d,p+.018*d,.025,BOOT,8)
            t.pin(p,p+rise*d,.014,RIM,8)
        a,b=c+n*rise
        t.pin(a,b,.0134,RIM,8)

    def light(self,s,z,y,r,colour):
        p,n,hit=self.contact(s,[(z,y)])
        if hit[0]:
            lamp(self.hull.trim,p[0]+.014*n[0],n[0],r,colour)
