"""[FICTIONAL] Shared shapes for the four new field headsets.

The shop works in millimetres in the Y-up artist chart used by the face.
Keep the original bind position in CUSTOM0.xyz. Tags in w select finishes.
"""
from math import cos, sin, pi
import numpy as np

COVER, LINER, WEB, BAND, CORD, CUSHION, CASE, HARD, FRAME, BRIGHT, FOAM, STEM, PATCH, SEAM = range(16,30)
X=np.array([1.,0.,0.])
Y=np.array([0.,1.,0.])
Z=np.array([0.,0.,1.])
TAU=2.*pi


def unit(v):
    a=np.asarray(v,dtype=float)
    return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1.e-9)


def along(line):
    return np.r_[.0,np.cumsum(np.linalg.norm(np.diff(line,axis=0),axis=1))]


def curve(keys,n=4):
    """Cardinal interpolation with unevenly spaced user knots."""
    base=np.asarray(keys,dtype=float)
    a=np.vstack((2.*base[0]-base[1],base,2.*base[-1]-base[-2]))
    t=np.sqrt(along(a)[1:]-along(a)[:-1])
    tangents=(a[2:]-a[:-2])/(t[:-1]+t[1:])[:,None]
    u=(np.arange(n)/n)[None,:,None]
    fall=u**2*(3.-2.*u)
    start=base[:-1,None]
    end=base[1:,None]
    spans=t[1:-1,None,None]*u*(1.-u)
    p=start+(end-start)*fall+spans*((1.-u)*tangents[:-1,None]-u*tangents[1:,None])
    return np.vstack([p.reshape(-1,3),base[-1]])


def oval(n=16,power=.68):
    a=np.arange(n)*TAU/n
    uv=np.column_stack([np.cos(a),np.sin(a)])
    return np.sign(uv)*np.abs(uv)**power


def skin(c,rows,uv,tag,tone=1.,reverse=False,closed=False):
    """Join adjacent rows. The last vertex repeats at a closed meridian."""
    rows=np.asarray(rows,dtype=float)
    r,w=rows.shape[:2]
    i=(np.arange(r-1)[:,None]*w+np.arange(w-1)).ravel()
    f=np.vstack((np.stack([i,i+1,i+w+1],axis=1),np.stack([i,i+w+1,i+w],axis=1)))
    if closed:
        j=np.arange(1,w-2)
        zeros=np.zeros_like(j)
        f=np.vstack((f,np.stack([zeros,j+1,j],1),np.stack([zeros,j,j+1],1)+w*(r-1)))
    start=len(c.v)
    c.add(rows.reshape(-1,3)*.001,np.asarray(uv).reshape(-1,2),f[:,::-1] if reverse else f,'Head',tone)
    c.finish_tags.append((start,len(c.v),tag))


def pipe(c,rings,tag,tone=1.,cap=True,profile=None):
    rings=np.asarray(rings)
    n,w=rings.shape[:2]
    center=rings.mean(axis=1)
    # Find the face with the largest projected area. The penultimate row
    # of a turned lip can face inward, so test the whole sweep.
    diff=np.diff(rings,axis=0)
    vec=np.cross(np.roll(rings[:-1],-1,axis=1)-rings[:-1],diff)
    out=rings[:-1]-center[:-1,None]
    reverse=(vec*out).sum()<0.
    v=profile if profile is not None else along(center)/100.
    uv=np.stack(np.meshgrid(np.arange(w+1)/w,v),axis=2)
    skin(c,np.concatenate([rings,rings[:,:1]],axis=1),uv,tag,tone,reverse,cap)


def boss(c,p,depth,u,v,sections,tag,n=16,power=.74,tone=1.):
    a,b=oval(n,power).T
    ring=a[:,None]*u+b[:,None]*v
    layers=[np.asarray(p)+np.asarray(depth)*z+ring*scale for z,scale in sections]
    pipe(c,layers,tag,tone)


def roundbox(c,p,u,v,d,tag,tone=1.,power=.36,n=12):
    boss(c,p,d,u,v,[(-1.,.84),(-.67,1.),(.67,1.),(1.,.84)],tag,n,power,tone)


def bolt(c,p,out,r,tone=1.):
    out=unit(out)
    u=unit(np.cross(out,Y if abs(out[1])<.8 else Z))
    v=unit(np.cross(out,u))
    boss(c,p,out,r*u,r*v,[(-1.,.91),(.21,1.),(.83,.77)],FRAME,12,1.,tone)
    boss(c,p+out*.76,out,u*r*.451,v*r*.451,[(-.12,1.),(.12,1.)],HARD,6,.92,.62)


def tubular(c,points,r,tag=CORD,tone=1.,axis=None,n=7,cap=True):
    points=np.asarray(points)
    tangents=unit(np.gradient(points,axis=0))
    if axis is None: axis=X if abs(tangents[0,0])<.8 else Z
    # Parallel transport avoids a sudden twist as the curve changes sign.
    bases=[]
    for t in tangents:
        axis=unit(axis-np.dot(axis,t)*t)
        bases.append(axis)
    left=np.array(bases)
    right=np.cross(tangents,left)
    u,v=oval(n,1.).T
    radius=np.broadcast_to(r,(len(points),))
    rings=points[:,None,:]+radius[:,None,None]*(u[:,None]*left[:,None,:]+v[:,None]*right[:,None,:])
    if not cap and np.linalg.norm(points[-1]-points[0])<.2:
        # A transported frame can accumulate twist around a closed loop.
        # Weld the final profile to the nearest turn of the initial one.
        j=np.argmin(np.linalg.norm(rings[0]-rings[-2,0],axis=1))
        rings[-1]=np.roll(rings[0],-j,axis=0)
    pipe(c,rings,tag,tone,cap)


def ribbon(c,path,width,normal,tag=WEB,tone=1.,thick=2.4,closed=False):
    """A turned edge, a slight convex face and a physical reverse."""
    p=np.asarray(path)
    t=unit(np.gradient(p,axis=0))
    if closed: t[0]=t[-1]=unit(p[1]-p[-2])
    u=unit(np.cross(normal,t))
    up=unit(np.cross(t,u))
    w=np.broadcast_to(width,(len(p),))
    # A projected chart makes a single edge thread on both rounded sides.
    line=np.array([[-.95,-.77],[-1.,.29],[-.939,.91],[0.,1.16],
                   [.939,.91],[1.,.29],[.95,-.77],[.0,-1.],[-.95,-.77]])
    rows=p[:,None]+u[:,None]*(w*.5)[:,None,None]*line[None,:,0,None]+up[:,None]*thick*.5*line[None,:,1,None]
    uv=np.stack(np.meshgrid(.5+.5*line[:,0],along(p)/100.),axis=2)
    # u points across the strap, up is tangent cross u.
    skin(c,rows,uv,tag,tone,True,not closed)
    return u,up
