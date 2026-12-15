# [FICTIONAL] Building dimensions, staging, foliage and lighting are artistic choices.
"""Metric, indexed geometry compiler for Rainshadow architecture.
Author's view: X across the front as seen from the road, Y up, Z into the house.
Output: Godot front -Z, +Y up, clockwise outside. UV2.x = map + breach section,
UV2.y = movable/finish group. Vertex alpha stores installation sequence.
"""
from contextlib import contextmanager
from math import cos, sin, pi, sqrt
from os import environ
from pathlib import Path
from random import Random
from struct import pack
import numpy as np

OUT = Path(environ.get('RAINSHADOW_HAMLET', Path(__file__).resolve().parents[2] / '.work/BuiltPlace/smoke')) / 'objects'
(BRICK, LIME, SLATE, IRON, STONE, RUST, OAK, SOIL, TAR, TILE, SHUTTER, PAVER,
 PANE, ROOM, LETTER, OLD) = range(16)
METRES = (1.44, 2, 2.31, 1.80, 1.80, 2, 1.80, 2, 3, 2.5, 2, 2, 1, 1, 1, 1)
NAT = (1., 1., 1.)
WHITE = (.95, .93, .86)
BLACK = (.17, .175, .17)
RAIL = (.43, .45, .44)
ZINC = (.71, .73, .74)
OIL = (.33, .37, .34)
GREEN = (.38, .48, .42)
STEEL = (.3, .39, .45)
RUSSET = (.62, .34, .24)
GOLD = (.97, .72, .29)
GLAZE, BULB, GATE, FLAG, ACTIVITY, LIT, TEMP, METAL, LEAF, LIGHT_PANEL = range(1, 11)
LEAVES, BANNER, ROOF, PAVING, HALL_GLASS, HALL_LIT = range(11, 17)
# 17--19 belong to the terrain-following street strips.
FACADE, SASH, FOOTING = range(20, 23)


def dark(c, v):
    return tuple(min(1., x*v) for x in c)


def unit(v):
    q = sum(x*x for x in v)**.5
    return tuple(x/q for x in v)


def cross(a,b):
    x,y,z = a
    u,v,w = b
    return y*w-z*v, z*u-x*w, x*v-y*u


def sub(a,b):
    return tuple(x-y for x,y in zip(a,b))


def point(c, d, t=1):
    return tuple(x+y*t for x,y in zip(c,d))


def rotate(x,y,z,a):
    return x*cos(a)-z*sin(a), y, x*sin(a)+z*cos(a)


class Fabric:
    def __init__(self, seed, breach=False):
        self.r = Random(seed)
        self.breach = breach
        self.stage = 0.
        self.faces = []
        self.origin = (0,0,0)
        self.angle = 0.
        self.fx = 0
        self.hinge = (0., 0.)

    def world(self, p):
        return point(self.origin, rotate(*p, self.angle))

    @contextmanager
    def at(self, x=0, y=0, z=0, turn=0, stage=None, fx=None):
        before = self.origin, self.angle, self.stage, self.fx
        self.origin = self.world((x,y,z))
        self.angle += turn
        if stage is not None:
            self.stage = min(.993, stage)
        if fx is not None:
            self.fx = fx
        yield
        self.origin, self.angle, self.stage, self.fx = before

    def face(self, xyz, m, c=NAT, uv=None, fx=None, shade=None, both=False):
        if uv is None:
            # Continuous local UVs across cut windows, corners and segmented courses.
            normal = cross(sub(xyz[1], xyz[0]), sub(xyz[-1], xyz[0]))
            major = max(range(3), key=lambda j: abs(normal[j]))
            s = METRES[m]
            uv = [(p[int(major==0)*2]/s, (p[2] if major==1 else -p[1])/s) for p in xyz]
        if shade is None:
            shade = (1.,)*len(xyz)
        pts = [(*self.world(p), *t, *dark(c,b)) for p,t,b in zip(xyz,uv,shade)]
        self.faces.append((pts,m,self.stage,self.fx if fx is None else fx))
        if both:
            self.faces.append((pts[::-1],m,self.stage,self.fx if fx is None else fx))

    def front(self, left, low, right, high, z, m, c=NAT, uv=None, fx=None, shade=None, both=False):
        if right-left < 1e-5 or high-low < 1e-5:
            return
        if uv is not None:
            u0,v0,u1,v1 = uv
            uv = [(u0,v1), (u1,v1), (u1,v0), (u0,v0)]
        self.face([(left,low,z),(right,low,z),(right,high,z),(left,high,z)],m,c,uv,fx,shade,both)

    def box(self, x, y, z, w, h, d, m=LIME, c=NAT, fx=None, bottom=True):
        # Centre dimensions. Grain / course alignment stays local to the room.
        a,b,l,r,f,k = x-w/2,x+w/2,y-h/2,y+h/2,z-d/2,z+d/2
        self.front(a,l,b,r,f,m,c,fx=fx)
        self.face([(b,l,k),(a,l,k),(a,r,k),(b,r,k)],m,c,fx=fx)
        self.face([(a,l,k),(a,l,f),(a,r,f),(a,r,k)],m,c,fx=fx)
        self.face([(b,l,f),(b,l,k),(b,r,k),(b,r,f)],m,c,fx=fx)
        self.face([(a,r,f),(b,r,f),(b,r,k),(a,r,k)],m,c,fx=fx)
        if bottom:
            self.face([(a,l,k),(b,l,k),(b,l,f),(a,l,f)],m,dark(c,.73),fx=fx)

    def rod(self, a, b, r, m=LIME, c=ZINC, n=7, end=None, caps=True, fx=None):
        axis = unit(sub(b,a))
        u = unit(cross(axis, (1,0,0) if abs(axis[0])<.8 else (0,1,0)))
        v = cross(axis,u)
        if end is None:
            end = r
        def ring(i, center, radius):
            t = i*(2*pi/n)
            return point(point(center,u,radius*cos(t)),v,radius*sin(t))
        base = [ring(i,a,r) for i in range(n)]
        top = [ring(i,b,end) for i in range(n)]
        for i in range(n):
            j = (i+1)%n
            self.face([base[i],top[i],top[j],base[j]],m,c,fx=fx)
        if caps:
            self.face(base,m,c,fx=fx)
            self.face(top[::-1],m,c,fx=fx)

    def beam(self, a,b,w,h,m=LIME,c=ZINC,fx=None):
        axis = unit(sub(b,a))
        u = unit(cross(axis,(0,1,0) if abs(axis[1])<.96 else (0,0,1)))
        v = cross(axis,u)
        def ring(p):
            return [point(point(p,u,s*w*.5),v,t*h*.5) for s,t in [(1,1),(-1,1),(-1,-1),(1,-1)]]
        base,top = ring(a),ring(b)
        for i in range(4):
            self.face([base[i-1],top[i-1],top[i],base[i]],m,c,fx=fx)
        self.face(base,m,c,fx=fx)
        self.face(top[::-1],m,c,fx=fx)

    def label(self, x, y, z, w, number):
        a,b = (number%2)*.5,(number//2)*.125
        h = .25*w
        self.box(x,y,z,w,h,.045,RUST,OIL)
        self.front(x-w/2,y-h/2,x+w/2,y+h/2,z-.024,LETTER,uv=(a+.004,b+.004,a+.496,b+.121))

    def save(self, name, plot=(0,0), normal_filter=None):
        verts, indices = [], []
        # Split every crossing polygon in the same plane. A damaged front can be
        # physically opened while the rear half stays aligned to its obstacle.
        def part(pts, layer):
            if len(pts)<3:
                return
            base = len(verts)
            for x,y,z,u,v,a,b,d in pts:
                verts.append((-x,y,z,*normal,u,v,layer,fx,a,b,d,stage))
            for j in range(1,len(pts)-1):
                indices.extend((base, base+j+1, base+j))
        for pts,m,stage,fx in self.faces:
            a,b,c = pts[0][:3],pts[1][:3],pts[-1][:3]
            n = cross(sub(b,a),sub(c,a))
            if sum(x*x for x in n) < 1e-15:
                continue
            x,y,z = unit(n)
            normal = (x,-y,-z)
            if not self.breach or min(p[2] for p in pts)>=0:
                part(pts,m)
            elif max(p[2] for p in pts)<=0:
                part(pts,m+16)
            else:
                front,rear = [],[]
                for i,p in enumerate(pts):
                    q = pts[i-1]
                    if p[2]*q[2]<0:
                        t = q[2]/(q[2]-p[2])
                        cut = tuple(a+(b-a)*t for a,b in zip(q,p))
                        front.append(cut)
                        rear.append(cut)
                    if p[2]<=0:
                        front.append(p)
                    if p[2]>=0:
                        rear.append(p)
                part(rear,m)
                part(front,m+16)
        data = np.asarray(verts, dtype='<f4')
        if normal_filter is not None:
            normal_filter(data)
        assert np.isfinite(data).all()
        if name.startswith('station'):
            bounds = np.max(np.abs(data[:, [0,2]]), axis=0)*2
            assert (bounds <= np.asarray(plot)+.01).all(), (name, bounds, plot)
        OUT.mkdir(parents=True, exist_ok=True)
        with (OUT/(name+'.meshdata')).open('wb') as f:
            f.write(pack('<II', len(data), len(indices)))
            for l, r in [(0,3), (3,6), (6,8), (8,10), (10,14)]:
                f.write(data[:, l:r].tobytes())
            f.write(np.asarray(indices, dtype='<i4').tobytes())
            f.write(pack('<ff', *plot))
            f.write(pack('<ff', *self.hinge))
