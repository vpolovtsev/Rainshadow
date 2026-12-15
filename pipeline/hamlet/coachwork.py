"""[FICTIONAL] Indexed panels, glass and trim for empty street cars.
Local +Y is up. Travel would be towards -Z. Keep a separate alpha surface
for real sightlines through the cabin. No runtime generation or downloads.
"""
from functools import lru_cache
from math import pi, tau, cos, sin
from pathlib import Path
import struct
import sys

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'column'))
from export import visibility

PAINT, SEAL, RUBBER, METAL, LENS, LAMP, GLASS, FABRIC, PLATE, MIRROR, RIM = range(11)
WHITE = 'edece4'
BLACK = '27282a'
DARK = '141519'
GREY = '5c5d60'
SILVER = 'bcb9b1'
RED = 'a42516'
AMBER = 'e48326'
BODY = 'f1f0ee'

def normalize(v):
    return v / np.maximum(1.e-12, np.linalg.norm(v, axis=-1, keepdims=True))


@lru_cache(None)
def grid_indices(h,w):
    start = np.arange(w*h).reshape(h,w)[:-1,:-1].reshape(-1,1)
    return (np.array([[0,1,1+w,0,1+w,w]]) + start).reshape(-1,3)


class Panels:
    def __init__(self):
        self.groups = [[] for _ in range(2)]
        self.tag = 0

    def grid(self, points, outward, color, kind, uv=None, normals=None, wrap=False):
        # Preserve continuous curvature within a panel and a hard seam with
        # the next panel. Wind once here, then flip for Godot on export.
        a=np.asarray(points,dtype=float)
        rows,columns,_ = a.shape
        if normals is None:
            dy,dx=np.gradient(a,axis=(0,1))
            if wrap:
                dx[:,0]=dx[:,-1]=a[:,1]-a[:,-2]
            normals=normalize(np.cross(dx,dy))
            compare=np.einsum('...i,...i->...',normals,np.asarray(outward))
            if compare.sum()<0: normals=-normals
        pos=a.reshape(-1,3)
        norms=np.asarray(normals).reshape(-1,3)
        index=grid_indices(rows,columns)
        tri=pos[index]
        oriented=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
        keep=np.linalg.norm(oriented,axis=1)>1.e-9
        index=index[keep].copy()
        assert len(index)>0, (color, kind, a[0,0])
        reverse=np.sum(norms[index].mean(axis=1)*oriented[keep],axis=1)<0.
        index[reverse]=index[reverse,::-1]
        if uv is None:
            # Stable planar mapping on the least foreshortened axes.
            axis=np.argmax(np.abs(norms.mean(axis=0)))
            uv=pos[:,[i for i in range(3) if i!=axis]]
        uv=np.asarray(uv).reshape(-1,2)
        base=np.frombuffer(bytes.fromhex(color),np.uint8).astype(float)/255.
        self.groups[int(kind==GLASS)].append((pos,norms,index,uv,base,kind,self.tag))

    def patch(self, fn, us, vs, axis, color=BODY, kind=PAINT):
        points=[[fn(u,v) for u in us] for v in vs]
        uv=[(u,v) for v in vs for u in us]
        self.grid(points,axis,color,kind,uv)

    def tube(self, path, radius, color=BLACK, kind=SEAL, n=6, cap=True):
        points=np.asarray(path,dtype=float)
        directions=normalize(np.gradient(points,axis=0))
        # Parallel transport the ring round each turn so long rails do not twist.
        axis=np.eye(3)[np.argmin(np.abs(directions[0]))]
        bases=[]
        for d in directions:
            axis=normalize(axis-d.dot(axis)*d)
            bases.append([axis,np.cross(d,axis)])
        theta=np.linspace(0.,tau,n+1)
        normals=np.c_[np.cos(theta),np.sin(theta)] @ np.array(bases)
        body=points[:,None,:]+radius*normals
        self.grid(body,normals,color,kind,normals=normals)
        if cap:
            for end,sign in [(0,-1),(-1,1)]:
                face=body[end]
                center=np.tile(points[end],(n+1,1))
                normal=np.tile(sign*directions[end],(2,n+1,1))
                self.grid([center,face],normal,color,kind,normals=normal)

    def box(self,pivot,size,color=BLACK,kind=SEAL,r=0.,basis=None):
        # Bevel once across each edge. Recessed surfaces do not need a bevel.
        bounds=np.asarray(size)*.5
        r=min(r,float(bounds.min())*.79)
        basis=np.eye(3) if basis is None else basis
        for axis in range(3):
            order=[(axis+1)%3,(axis+2)%3,axis]
            def steps(dim):
                w=bounds[dim]
                return (-w,-w+r,w-r,w) if r else (-w,w)
            x,y=np.meshgrid(steps(order[0]),steps(order[1]))
            for side in [-1,1]:
                z=np.full_like(x,side*bounds[axis],dtype=float)
                pos=np.stack([x,y,z],axis=-1)[...,np.argsort(order)]
                if r:
                    wall=np.clip(pos,-bounds+r,bounds-r)
                    normals=normalize(pos-wall)
                    pos=wall+r*normals
                else:
                    normals=np.broadcast_to(np.eye(3)[axis]*side,pos.shape)
                self.grid(pivot+pos@basis.T,None,color,kind,normals=normals@basis.T)

    def store(self, name, span, folder):
        # Mesh staging format consumed by pack.gd. The geometry has no moving
        # doors or building stages. UV2.x is the local group for deformation.
        folder.mkdir(parents=True,exist_ok=True)
        with (folder/(name+'.coach')).open('wb') as out:
            out.write(struct.pack('<ff',*span))
            for surface,parts in enumerate(self.groups):
                points,normals,tri,uv,colors,kinds,labels=zip(*parts)
                first=np.cumsum([0]+[len(p) for p in points[:-1]])
                pos=np.vstack(points).astype('f')
                normal=np.vstack(normals).astype('f')
                index=np.vstack([a+i for a,i in zip(tri,first)]).astype('i')
                rgb=np.vstack([np.tile(c,(len(p),1)) for c,p in zip(colors,points)])
                meta=np.vstack([np.tile((tag,120+k),(len(p),1)) for tag,k,p in zip(labels,kinds,points)])
                # Cone occlusion from the bare shell. Glazing never bakes a
                # black patch over seats, upholstery, mirrors or the dash.
                if surface==0:
                    shade=visibility(pos*2.14,normal,index)
                    rgb*=np.sqrt(.19+.81*shade[:,None])
                rgba=np.c_[rgb,np.ones(len(pos))]
                arrays=(pos,normal,np.vstack(uv),meta,rgba)
                assert min(np.linalg.norm(normal,axis=1))>.99
                assert np.isfinite(pos).all() and index.min()>=0 and index.max()<len(pos)
                assert abs(pos[:,0]).max()<span[0]*.5+.255
                assert abs(pos[:,2]).max()<span[1]*.5
                out.write(struct.pack('<II',len(pos),index.size))
                for data in arrays:
                    assert len(data)==len(pos) and np.isfinite(data).all()
                    out.write(data.astype('<f4').tobytes())
                out.write(index[:,::-1].astype('<u4').tobytes())
                print(name, 'body' if surface==0 else 'glass', len(index),'tris',len(pos),'vertices',flush=True)
