"""[FICTIONAL] Fixed-wing art. Body X is across the wings, nose points -Z.

No values from these surfaces or cockpit fittings feed the command or combat
model. The artist credits, transformations and reference images are listed in
reference/jets/SOURCES.txt. Source indices refer to the upstream GLBs.
"""
from pathlib import Path
import sys
import numpy as np
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import connected_components

ROOT=Path(__file__).resolve().parents[2]
sys.path.extend(str(p) for p in (ROOT/'pipeline/rotary',ROOT/'pipeline/column',ROOT))
from airframes import (Original, Panel, Skin, merged, daylight, OUTPUT, spin,
                       unit, axis, rgb, PIN, BOOT, BLUE, RIM, FRAME, PIT, LENS, BRIGHT)
from pipeline.flight.source import Source, islands

NAMES=('falcon','chengdu','flanker','phantom')
GLBS={'falcon':'4b53e9a27','flanker':'1e4d5f155','phantom':'f1a700d3b'}
ARCHIVE=ROOT/'reference/jets/original'
PAINT={'falcon':'7b858c','chengdu':'858f96','flanker':'7797ac','phantom':'ac8d69'}

class Aircraft:
    def __init__(self,name):
        self.name=name
        self.base=np.ones(3)
        self.skin=Skin()
        self.trim=Skin()
        self.alloy=Skin()
        self.glass=Skin()
        self.cabin=Skin()
        self.fore=Skin()
        self.combiner=Skin()
        self.joints={}
        self.panes=[]
        self.bays=[]
        self.wheels=[]

    def stock(self):
        return [('skin',self.skin),('trim',self.trim),('cabin',self.cabin),
                ('instruments',self.fore),('glass',self.glass),('alloy',self.alloy),('combiner',self.combiner)]

    def geometry(self):
        return [p for label,s in self.stock() for p in s.parts]


def components(p):
    # This grouping uses positions, so a material split or a hard normal
    # split need not lead to thousands of unrelated slices.
    v=np.unique(p.position.round(4),axis=0,return_inverse=True)[1].ravel()
    a,b,c=v[p.faces].T
    edge=csr_matrix((np.ones(len(a)*2),(np.r_[a,b],np.r_[b,c])),shape=[int(max(v))+1]*2)
    labels=connected_components(edge,directed=False)[1][a]
    sizes=np.bincount(labels)
    order=labels.argsort()
    ends=sizes.cumsum()
    for k in np.nonzero(sizes)[0]:
        yield int(k),p.crop(order[ends[k]-sizes[k]:ends[k]])


def extent(p):
    a=p.position.min(0)
    b=p.position.max(0)
    return (a+b)*.5,b-a


def tidy(p):
    a,b,c=p.position[p.faces.T]
    mask=np.linalg.norm(np.cross(b-a,c-a),axis=1)>1.e-9
    if not mask.any():return None
    p=p.crop(mask)
    p.position=np.ascontiguousarray(p.position,'f')
    p.normal=np.ascontiguousarray(p.normal,'f')
    p.uv=np.ascontiguousarray(p.uv,'f')
    return p


def smooth(positions,faces,mat=0,angle=.641):
    # A local fan keyed to geometric vertices smooths across the donor UV
    # seams and preserves the thin trailing edge on the opposite side.
    tri=positions[faces]
    a,b,c=tri.transpose(1,0,2)
    area=np.cross(b-a,c-a)
    d=unit(area)
    pts,ids=np.unique(tri.reshape(-1,3).round(5),axis=0,return_inverse=True)
    ids=ids.ravel()
    sections=np.bincount(ids)
    order=ids.argsort()
    refs=order//3
    ends=sections.cumsum()
    out=np.zeros_like(tri).reshape(-1,3)
    for n in np.unique(sections):
        if n==0:continue
        at=ends[sections==n,None]+np.arange(-n,0)
        g=d[refs[at]]
        # Avoid large allocations on degenerate coincident points.
        if n>110:
            out[order[at]]=g
            continue
        avg=((g@g.transpose(0,2,1))>angle).astype('f')@g
        out[order[at]]=unit(avg)
    raw=np.c_[tri.reshape(-1,3),out]
    vals,remap=np.unique(raw.round(6),axis=0,return_inverse=True)
    return Panel(vals[:,:3],vals[:,3:],np.zeros((len(vals),2),'f'),remap.reshape(-1,3),mat)


def delta():
    # CC0 source archived with the original flight pass. Decode the actual
    # meshopt bind geometry. Drop the underside glass and deployed tyres.
    src=Source('chengdu')
    for i,k,xyz,faces,uv in src.primitives():
        raw=xyz
        xyz=(raw-(0,2.1,0))*(-1.,1.,-1.)
        if i==3:continue
        if i==0:
            for j,keep in enumerate(islands(raw,faces)):
                if j in (29,32,35,36,88,89):
                    yield 0,j,smooth(xyz,faces[keep],k)
            continue
        if i in (1,2):
            tri=xyz[faces]
            remove=(tri[:,:,1].min(1)<-.945)&(tri[:,:,2].min(1)<4.9)
            faces=faces[~remove]
        if len(faces):yield i,-1,smooth(xyz,faces,k)


def source(name,library):
    if name=='chengdu':
        yield from delta()
        return
    s=Original(GLBS[name],library)
    if name=='falcon':
        s.transform(spin('y',np.pi),[0.,-2.729,-3.687],.793)
    elif name=='phantom':
        s.transform(spin('y',np.pi),[0.,-3.976,.121])
    else:
        a=extent(s.panels[0])[0]
        b=extent(s.panels[576])[0]
        d=b-a
        r=spin('y',np.arctan2(d[2],d[0])+np.pi)
        s.transform(r,[-(r@((a+b)*.5))[0]-.0146,-.649,0.])
    for i,p in enumerate(s.panels):
        if name=='flanker':
            yield i,-1,p
        else:
            for j,part in components(p):
                yield i,j,part
