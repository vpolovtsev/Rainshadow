"""[FICTIONAL] Fit the chin cup, soft webbing and buckles to each jaw."""
import numpy as np
from headwear_parts import (X,Y,Z,WEB,BAND,CASE,HARD,unit,along,curve,skin,
                            roundbox,ribbon,bolt)
from rig import smooth


class Fit:
    def __init__(self,triangles):
        # Work only on the sides of the head and the lower jaw.
        q=triangles[(triangles[:,:,1].min(1)<1904.)&(triangles[:,:,1].max(1)>1705.)]
        self.a=q[:,0]
        self.u=q[:,1]-self.a
        self.v=q[:,2]-self.a

    def skin(self,source,direction):
        d=unit(direction)
        # The artist's face is a shell. Start from within and find its
        # outermost crossing, which also handles the outer edge of the ear.
        c=source-self.a
        p=np.cross(d,self.v)
        q=np.cross(c,self.u)
        with np.errstate(divide='ignore',invalid='ignore'):
            inv=1./np.sum(p*self.u,axis=1)
            u=inv*np.sum(p*c,axis=1)
            v=inv*q.dot(d)
            t=inv*np.sum(q*self.v,axis=1)
        take=t[(u>=-.00001)&(v>=-.00001)&(u+v<=1.00001)&(t>0.)&(t<149.)]
        if len(take)==0: raise ValueError((source,d))
        return np.asarray(source)+d*take.max()


def mould(c,grid,reference,thickness=3.81,clearance=1.28):
    # Tailor each edge against the curved surface and roll both margins.
    # Keep enough clearance for the shader's breathing and skin relief.
    grid=np.asarray(grid)
    reference=np.asarray(reference)
    tangent,across=np.gradient(grid,axis=(0,1))
    n=unit(np.cross(tangent,across))
    reverse=np.sum(n*reference)>0.
    if not reverse: n=-n
    extra=np.asarray([.53,.97,1.,1.,.97,.53])
    inside=grid+n*clearance
    face=inside+n*(thickness*extra[None,:,None])
    side=inside[:,::-1]
    # One continuous profile through the cloth, lining and folded selvedge.
    ring=np.concatenate([face,side,face[:,:1]],axis=1)
    u=np.array([.047,.102,.361,.639,.898,.953,1.,.94,.67,.33,.06,.0,.047])
    uv=np.stack(np.meshgrid(u,along(face.mean(axis=1))/100.),axis=2)
    skin(c,ring,uv,WEB,.97,reverse,True)


def chin(c,fit):
    offsets=np.array([-1.,-.877,-.273,.273,.877,1.])
    points=[]
    normals=[]
    for s in np.linspace(-1.,1.,33):
        a=s*1.573
        direction=unit([np.sin(a),.0,np.cos(a)])
        y=1755.6+10.9*s**2+.86*np.sin(3.14*s)
        width=9.19-2.06*np.abs(s)
        row=[fit.skin([-3.5,y+j*width,59.],direction) for j in offsets]
        points.append(row)
        normals.append(direction)
    mould(c,points,np.asarray(normals)[:,None],3.92,2.26)
    ends=[np.mean(points[i],axis=0) for i in (0,-1)]
    points=[]
    normals=[]
    for s in np.linspace(-1.,1.,29):
        a=s*1.217
        row=[]
        for j in offsets:
            cast=[57.*np.sin(a),-47.*np.cos(a)+3.*s*s,36.-18.*s*s+j*8.74]
            row.append(fit.skin([-3.5,1776.,68.],cast))
        points.append(row)
        normals.append(unit([np.sin(a),-np.cos(a),.0]))
    mould(c,points,np.asarray(normals)[:,None],3.63,2.39)
    return ends


def strap(c,fit,end,s,n):
    # A tapered front length joins the folded piece across the jaw.
    # Each cheek gets a slightly different run under the temple.
    out=unit([s,.0,.429])
    front=unit(np.cross(out,Y)*s)
    root=end+out*5.43
    anchor=np.array([-3.5+87.*s,1896.,68.])
    top=anchor+[s*6.,6.,6.]
    line=[]
    for y in np.linspace(1766.,1894.,18):
        z=59.+5.63*np.sin((y-1766.)/134.*np.pi)
        body=fit.skin([-3.6,y,z],s*X)
        clear=4.25+4.1*smooth((y-1823.)/58.)+4.3*smooth((y-1871.)/23.)
        line.append(body+clear*X*s)
    line=np.asarray(line)
    line[0]=root
    line[-1]=anchor
    line[-2]=line[-2]*.33+anchor*.67-Y*4.4
    line[1:-1]=line[1:-1]*.512+.244*(line[:-2]+line[2:])
    width=15.9 if n in (1,2) else 14.69
    ribbon(c,line,width,out,WEB,.967,3.12)
    hinge=unit([s,.0,.527])
    roundbox(c,top-hinge*3.9,front*11.,Y*11.,hinge*3.8,CASE,.845,.46,12)
    bolt(c,top+hinge*.5,hinge,4.1)
    # Webbing passes behind a hollow black slider and turns down over
    # its centre bar. A physical double layer makes the free end thicker.
    p=line[6]+out*2.84
    t=unit(line[8]-line[4])
    f=unit(np.cross(out,t))*s
    for i in [-1,1]:
        roundbox(c,p+i*f*(width*.5+1.66),t*14.6,f*1.96,out*2.39,HARD,.95,.36,8)
        roundbox(c,p+i*t*11.74,f*(width*.5+1.973),t*2.41,out*2.31,HARD,.82,.42,10)
    roundbox(c,p,f*(width*.5+1.9),t*2.27,out*2.69,HARD,.884,.4,10)
    tongue=curve([line[10],line[9]+out*2.5,p+t*6.2+out*.11,p+out*3.58,
                  p-t*6.4+out*.24,line[3]+out*3.41,line[1]+out*4.],3)
    ribbon(c,tongue,width*.846,out,WEB,.862,1.73)
    # Flattened keeper across the two layers.
    mid=line[3]+out*5.36
    roundbox(c,mid,f*(width*.5+1.47),t*3.61,out*1.94,BAND,.963,.442,10)
    # A rear web drops from the liner and passes below the cup.
    yoke=curve([root+Y*2.,root-Z*18.-Y*2.,[-3.+70.*s,1766.,21.],
                [-3.+76.*s,1774.,-17.],[-3.+75.*s,1789.,-47.],
                [-3.+68.*s,1815.,-69.],[-3.+70.*s,1852.,-82.],
                [-3.+72.*s,1872.,-89.]],3)
    for i in range(len(yoke)-4):
        _,y,z=yoke[i]
        # Fit the *edges* as well as the centre, all the way to the pivot.
        # The jaw flares near the last span. A centreline alone can put the
        # upper edge inside the cheek when the wearer changes or breathes.
        if z>-60.:
            top=max(s*fit.skin([-3.6,y+h,z],s*X)[0] for h in [-7.,.0,7.])
            lift=4.75+1.79*smooth((z-14.)/22.)
            target=top+lift
            stand=.38*max(.0,yoke[i,0]*s-target)
            keep=smooth((59.-z)/5.)
            yoke[i,0]=s*(target+stand)*keep+(root[0]+s*2.14)*(1.-keep)
    yoke[0]=root+Y*1.21+X*s*1.94
    yoke[1,0]=.71*yoke[1,0]+.145*(yoke[0,0]+yoke[2,0])
    normals=unit(np.column_stack([s*np.ones(len(yoke)),np.zeros(len(yoke)),np.clip(yoke[:,2]*.009,-1.,1.)]))
    ribbon(c,yoke,width*.89,normals,WEB,.837,2.71)
    roundbox(c,root+out*3.41,front*9.2,Y*8.17,out*2.82,WEB,.784,.52,12)
    bolt(c,root+out*6.4,out,3.11)
    roundbox(c,yoke[11]+s*X*2.79,Y*8.62,Z*6.4,X*2.67,HARD,.931,.5,12)


def sew(c,n,face):
    fit=Fit(face)
    for s,end in zip((-1.,1.),chin(c,fit)):
        strap(c,fit,end,s,n)
