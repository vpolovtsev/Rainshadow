"""Exterior trim fitted over the transformed CC BY donor, in scene metres.

The two reference photographs show a rolled, oval shoulder with a recess
and an inset around each of the six separate panels of glazing. Derive
registration from the actual donor panels so edits to their fit propagate.
"""
# [FICTIONAL] Exterior detail follows the game art direction.
import numpy as np
from scipy.interpolate import PchipInterpolator
from shapes import Surface
from source import islands


def grid(rings):
    # Close rings around the profile; the first and last rings are the ends.
    a=rings[:-1]
    b=rings[1:]
    c=np.roll(b,-1,axis=1)
    d=np.roll(a,-1,axis=1)
    return np.stack((a,d,c,a,c,b),axis=2).reshape(-1,3,3)


def cord(path,radius,sides=8):
    # Parallel-transport a round bead around the boundary of the trim.
    tangent=np.gradient(path,axis=0)
    tangent/=np.maximum(np.linalg.norm(tangent,axis=1,keepdims=True),1e-8)
    basis=np.eye(3)[np.argmin(abs(tangent[0]))]
    along=[]
    for direction in tangent:
        basis=basis-direction*np.dot(basis,direction)
        basis/=np.linalg.norm(basis)
        along.append(basis)
    around=np.cross(tangent,along)
    angle=np.arange(sides)*2*np.pi/sides
    rim=np.array(along)[:,None,:]*np.cos(angle)[None,:,None]+around[:,None,:]*np.sin(angle)[None,:,None]
    return grid(path[:,None,:]+radius*rim)


def curtain(points):
    # Rounded, inset seal strips on each boundary. Retain joints between
    # panes, but never turn the original triangulation into a visible grid.
    p,ids=np.unique(points.reshape(-1,3),axis=0,return_inverse=True)
    ids=ids.reshape(-1,3)
    face=np.cross(points[:,1]-points[:,0],points[:,2]-points[:,0])
    face/=np.linalg.norm(face,axis=1,keepdims=True)
    pair=np.stack((ids,np.roll(ids,-1,1)),axis=2).reshape(-1,2)
    edges,groups=np.unique(np.sort(pair,axis=1),axis=0,return_inverse=True)
    for j,(a,b) in enumerate(edges):
        normals=face[np.flatnonzero(groups.ravel()==j)//3]
        if len(normals)==2 and np.dot(*normals)>.89:
            continue
        normal=normals.mean(0)
        path=p[[a,b]]+.005*normal
        yield cord(path,.036),.19
        yield cord(path+.026*normal,.018),.60
        yield cord(path+.044*normal,.004),.95


def fairing(girth,front,back,low,high):
    # Photo-observed rounded leading cheek, taper and break in highlight
    # over the aft lip. Both flanks use the donor's actual breadth and rise.
    shoulder=PchipInterpolator(
        [-.22,-.213,-.177,-.105,.02,.28,.56,.78,.92,.94,.947,.96,.973,.975],
        [[.66,.42,.016,.018],[.66,.42,.082,.108],[.665,.44,.177,.235],
         [.68,.48,.288,.36],[.70,.51,.368,.48],[.71,.51,.385,.553],
         [.705,.55,.353,.521],[.67,.57,.284,.413],[.64,.58,.262,.372],
         [.637,.58,.26,.365],[.636,.58,.255,.343],[.636,.58,.206,.289],
         [.636,.58,.097,.16],[.636,.58,.008,.012]])
    def shell(t,theta):
        centre,level,width,rise=np.moveaxis(shoulder(t),-1,0)
        x=girth*(centre+width*np.cos(theta))
        y=low+(high-low)*(level+rise*np.sin(theta))
        return np.stack(np.broadcast_arrays(x,y,front+t*(back-front)),axis=-1)
    phases=np.arange(24)*np.pi/12
    t=np.unique(np.r_[shoulder.x,np.linspace(-.21,.94,26)])
    rings=shell(t[:,None],phases[None,:])
    yield grid(rings),'skin',1.09
    # Ring joints with worn upper edges, and the dark seal at the shoulder.
    for h in (-.095,.137,.565,.889,.934):
        loop=shell(np.array(h),np.linspace(0,2*np.pi,33))
        yield cord(loop,.013),'trim',.205
        yield cord(loop+[0,0,.021],.009),'trim',.71
    for h in (-.63,.82):
        seam=shell(np.linspace(-.102,.88,27),np.array(h))
        yield cord(seam,.009),'trim',.20
    # Recessed oval panel carried across the curved paint, not a billboard.
    alpha=np.linspace(0,2*np.pi,35)
    panel=shell(.054+.075*np.cos(alpha),.11+.41*np.sin(alpha))
    yield cord(panel,.019),'trim',.18
    for j in range(-3,4):
        strip=shell(np.linspace(.01,.098,6),np.array(j*.071+.11))
        yield cord(strip,.012,6),'trim',.16
    for xyz in (rings[0],rings[-1]):
        yield np.stack((xyz,np.roll(xyz,-1,axis=0),np.tile(xyz.mean(0),(len(xyz),1))),axis=1),'trim',.25


def dress(parts):
    glass=next(a for a in parts if a.finish=='glass')
    gear=next(a for a in parts if a.finish=='metal' and not a.joint)
    deck=parts[-2]
    lo,hi=deck.xyz.min((0,1)),deck.xyz.max((0,1))
    # Narrow the broad donor box to a supporting saddle hidden between the
    # two rounded lobes. Keep its original junctions with the cabin spine.
    deck.xyz[...,0]*=.62
    trim=[]
    tones=[]
    def bead(xyz,tone):
        trim.append(xyz)
        tones.append(np.full(xyz.shape[:2],tone,'f'))
    for xyz,tone in curtain(glass.xyz):
        bead(xyz,tone)
    for xyz,finish,tone in fairing(hi[0],lo[2],hi[2],lo[1],hi[1]):
        pair=np.vstack([xyz,xyz[:,::-1]*[-1.,1.,1.]])
        if finish=='trim':
            bead(pair,tone)
        else:
            parts.append(Surface(pair,finish,np.full(pair.shape[:2],tone,'f')))
    # Ground-contact tyres and worn annular rims. Keep the source wheel
    # centres and change only the exterior tyre silhouette and finish.
    f=np.arange(gear.xyz.size//3).reshape(-1,3)
    for group in islands(gear.xyz.reshape(-1,3),f):
        p=gear.xyz[group]
        lo,hi=p.min((0,1)),p.max((0,1))
        if hi[1]>-1.08 or hi[2]-lo[2]<.41:
            continue
        centre=(hi+lo)*.5
        p=(p-centre)*[1.,.83,.83]+centre
        gear.xyz[group]=p
        gear.tint[group]=.52
        r=(hi[1]-lo[1])*.415
        for sign in (-1.,1.):
            a=np.linspace(0,2*np.pi,31)
            rim=centre+[sign*((hi[0]-lo[0])*.5+.003),0,0]
            ring=np.stack([a*0.,np.sin(a),np.cos(a)],axis=1)
            bead(cord(rim+ring*r*.45,r*.062),.91)
            bead(cord(rim+ring*r*.33,r*.07),.39)
            bead(cord(rim+ring*r*.16,r*.092),.73)
    parts.append(Surface(np.vstack(trim),'trim',np.vstack(tones)))
    return parts
