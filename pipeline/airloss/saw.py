"""[FICTIONAL] Separate the aft and lateral pieces of the eight flight models.

Intersect triangles on both sides with the same edge interpolation so the
UVs and lighting match until a piece breaks away. Faces that would give
away the cut live on an independent surface until the joint opens.
"""
from pathlib import Path
import numpy as np
from hulls import Hull, NAMES
from scipy.spatial import ConvexHull

# Station along the body, lateral shoulder and width of the exposed edge
LINES={
    'apache':(4.316,1.773,.055), 'storm':(3.827,1.813,.064),
    'hind':(3.571,1.837,.079), 'cobra':(3.317,1.219,.055),
    'falcon':(4.781,2.286,.071), 'chengdu':(5.311,2.414,.074),
    'flanker':(6.533,3.181,.092), 'phantom':(4.646,2.352,.088),
}
ROLES=('Keel','Port','Starboard','Aft')


def triangles(attrs):
    bank=np.concatenate([attrs[key] for key in ('POSITION','NORMAL','TEXCOORD_0','COLOR_0')],1)
    return bank[attrs['face']].astype('f')


def unit(v):
    return v/np.maximum(1e-12,np.linalg.norm(v,axis=-1,keepdims=True))


def joint(name,key):
    a,b,w=LINES[name]
    if key==3:
        slope=(.013,-.061) if name in NAMES[4:] else (.108,-.173)
        return np.array([*slope,1.],'f'),a,w
    return np.array([(-1 if key==1 else 1),.026,-.011],'f'),b,w*.73


def crossing(a,b,m,q,width):
    fa=a[:3]@m-q
    fb=b[:3]@m-q
    f=float(fa)/(float(fa)-float(fb))
    u=a+(b-a)*f
    p=u[:3]
    # A torn flange with a smooth bend and much smaller scallops. Base the
    # displacement on the point so the two copies keep the same edge.
    bend=np.sin(p@[11.,19.,17.]+2.1)+.42*np.sin(p@[81.,-65.,91.])
    p+=m*(width*bend)
    u[3:6]=unit(u[3:6])
    return u


def clip(raw,plane):
    m,q,width=plane
    d=raw[:,:,:3]@m-q
    flags=d>0
    whole=flags.all(1)
    retained=~flags.any(1)
    faces=[[raw[retained]],[raw[whole]]]
    cut=[]
    extra=[[],[]]
    for tri,side in zip(raw[~(retained|whole)],flags[~(retained|whole)]):
        polygon=[[],[]]
        seam=[]
        for j in range(3):
            if side[j]!=side[j-1]:
                # Use the same orientation on the return path.
                p=tri[j-1]
                r=tri[j]
                point=crossing(p,r,*plane) if side[j] else crossing(r,p,*plane)
                seam.append(point)
                for group in polygon:
                    group.append(point)
            polygon[int(side[j])].append(tri[j])
        if len(seam)==2 and np.linalg.norm(seam[1][:3]-seam[0][:3])>.0001:
            cut.append(seam)
        for k,poly in enumerate(polygon):
            for j in range(1,len(poly)-1):
                extra[k].append([poly[0],poly[j],poly[j+1]])
    for k in range(2):
        if extra[k]:
            faces[k].append(np.asarray(extra[k],'f'))
    return np.concatenate(faces[0]),np.concatenate(faces[1]),cut


def prepare(name):
    h=Hull(name)
    groups=[{k:triangles(v) for k,v in h.parts.items()},{},{},{}]
    seams={}
    for i in (3,1,2):
        plane=joint(name,i)
        rims={}
        for key,tris in list(groups[0].items()):
            stay,leave,edge=clip(tris,plane)
            groups[0][key]=stay
            if len(leave):
                groups[i][key]=leave
            if len(edge):
                rims[key]=np.asarray(edge,'f')
        seams[i]=rims
    return h,groups,seams


if __name__=='__main__':
    for name in NAMES:
        h,groups,seams=prepare(name)
        print(name)
        for i in range(1,4):
            c=np.vstack([a[:,:,:3] for a in seams[i].values()]).reshape(-1,3)
            print(ROLES[i],[(k,len(v)) for k,v in groups[i].items()],
                  'seam',[(k,len(v)) for k,v in seams[i].items()],
                  c.min(0).round(2),c.max(0).round(2))
