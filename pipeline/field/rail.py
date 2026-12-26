"""[FICTIONAL] Build rails, split logs, wire, woven screens and snow slats.

Every broken member is part of the standing mesh, including the short
wooden stumps, staple heads and the ties on the reed fence.
"""
import numpy as np
from math import pi, sin, cos
from mesh import CHAIN, scan, size, tag, batch, transform, join, fit, reduce, save, units, compact

CHAMFER = np.array([[-.79,-1],[.79,-1],[1,-.79],[1,.79],[.79,1],[-.79,1],[-1,.79],[-1,-.79]])
QUAD = np.array([[-1,-1],[1,-1],[1,1],[-1,1]])
LOG = np.array([(cos(a*pi/4), sin(a*pi/4)) for a in range(8)])


def bendable(pair, density=.231):
    # Split long frame rods and the stretched chain-link sheet before a
    # dent, including UVs. A two-triangle quad would only move its corners.
    v, t = pair
    for _ in range(6):
        edges = np.stack((t,np.roll(t,-1,axis=1)),axis=2)
        length = np.linalg.norm(v[edges[:,:,0],:3]-v[edges[:,:,1],:3],axis=2)
        use = length.max(1)>density
        if not use.any():
            break
        rows = t[use]
        cut = length[use].argmax(1)
        a,b,c = [rows[np.arange(len(rows)),(cut+j)%3] for j in range(3)]
        seam, group = np.unique(np.sort(np.column_stack((a,b)),axis=1),axis=0,return_inverse=True)
        middle = len(v) + group.ravel()
        v = np.vstack((v, v[seam].mean(1)))
        t = np.vstack((t[~use],np.column_stack((a,middle,c)),np.column_stack((middle,b,c))))
    v[:,3:6] = units(v[:,3:6])
    return v,t


class Gate:
    def __init__(self, region, variant):
        self.zone = region
        self.layer = [11,12,13,15,16][region]
        self.last = variant == 4
        self.bank = 1 if variant % 2 == 0 else -1
        self.rng = np.random.default_rng(48503 + region*151 + variant*2334)
        self.W, self.H, self.D = size(region,2)
        self.left = -self.W*.5
        self.parts = []
        self.index = 0

    def rand(self, a, b):
        return self.rng.uniform(a, b)

    def piece(self):
        self.index += 1
        return self.index

    def beam(self, k, a, b, w, d=None, tint=1., shape=CHAMFER, taper=1., wear=.0,
             roll=.0, layer=None, shade=.0, grain=1.):
        if layer is None:
            layer = self.layer
        d = d or w
        a, b = np.array(a), np.array(b)
        span = np.linalg.norm(b-a)
        axis = (b-a)/span
        r0 = (0,0,1) if abs(axis[2]) < .84 else (0,1,0)
        right = units(np.cross(r0, axis))
        right = right*cos(roll) + np.cross(axis,right)*sin(roll)
        back = np.cross(axis, right)
        n = len(shape)
        u = self.rand(.07,.93)
        v = self.rand(-.5,.5)
        ring = shape * np.array([w, d]) * .5
        profile = ring[:,0:1]*right + ring[:,1:2]*back
        first = a + profile + self.rng.uniform(-wear,wear,(n,1))*axis
        second = b + profile*taper + self.rng.uniform(-wear,wear,(n,1))*axis
        xyz = np.stack((first, np.roll(first,-1,axis=0), np.roll(second,-1,axis=0), second),axis=1)
        normal = units(np.cross(xyz[:,1]-xyz[:,0],xyz[:,3]-xyz[:,0]))
        end = np.cumsum(np.linalg.norm(np.roll(ring,-1,axis=0)-ring,axis=1))*.46
        start = np.r_[.0,end[:-1]]
        side = np.stack((start,end,end,start),axis=1)+u
        along = np.tile([v,v,v+span*.472*grain,v+span*.472*grain],(n,1))
        tex = np.dstack((side,along)).reshape(-1,2)
        xyz = np.vstack((xyz.reshape(-1,3),first,second))
        normal = np.vstack((np.repeat(normal,4,axis=0),np.tile(-axis,(n,1)),np.tile(axis,(n,1))))
        caps = ring*.48 + [u,v]
        tex = np.vstack((tex,caps,caps))
        if layer == 15:
            tex = tex[:, ::-1]  # woven timber is cut along horizontal grain
        elif layer == 13:
            tex = tex*.24 + .26
        indices = np.arange(n)[:,None]*4 + [0,1,2,0,2,3]
        end_tri = np.array([[0,i,i+1] for i in range(1,n-1)])
        indices = np.vstack((indices.reshape(-1,3),4*n+end_tri[:,::-1],5*n+end_tri))
        self.parts.append(tag((batch(xyz,normal,tex,layer),indices),k,tint,self.rand(.0,1.),shade))

    def stake(self, x, z, height, width, lean=.0, rough=False):
        shape = LOG if rough else CHAMFER
        color = self.rand(.73,1.11)
        self.beam(0, (x,-.14,z),(x,.113,z),width,tint=color*.72,shape=shape,wear=.028)
        k = self.piece()
        self.beam(k, (x,.083,z),(x+lean,height,z),width,tint=color,wear=.024 if rough else .013,
                  shape=shape,taper=self.rand(.81,.96) if rough else .964,roll=self.rand(-.1,.1))
        return k

    def pasture(self):
        x, h = self.left, self.H
        self.stake(x,0,h,.125)
        if self.last:
            self.stake(-x,0,h-.02,.125)
        for y in [.291,.651,1.021]:
            pivot = self.rand(-.427,.313)
            gap = self.rand(-.011,.011)
            radius = self.rand(.108,.147)
            color = self.rand(.812,1.083)
            for side in [1,-1]:
                k = self.piece()
                ex = x*side
                z = .078
                tie = ex - np.sign(ex)*.044
                self.beam(k,(ex+.003*side,y,z),(pivot-.009*side,y+gap,z),radius,.039,color,
                          wear=.009,roll=.005)
                for dy in [-.029,.029]:
                    self.beam(k,(tie,y+dy,z+.014),(tie,y+dy,z+.023),.014,tint=.28,
                              shape=LOG,layer=13)

    def forest(self):
        x = self.left
        for side in ([1,-1] if self.last else [1]):
            for direction in [-1,1]:
                post = self.piece()
                self.beam(post,(x*side-.014,-.084,-.196*direction),
                          (x*side+.037,1.172,.096*direction),.094,.113,self.rand(.69,.97),
                          shape=LOG,taper=.675,wear=.028)
        for i in range(4):
            y = .204+.222*i
            lean = .028*(1 if i%2 else -1)
            k = self.piece()
            self.beam(k,(x-.102,y-lean,-.095*self.bank),(-x+.102,y+lean,.095*self.bank),
                      self.rand(.108,.159),self.rand(.108,.136),self.rand(.68,1.025),
                      shape=LOG,taper=.791,wear=.058,roll=self.rand(-.39,.34))

    def wire(self):
        x = self.left
        # Use the actual double panel, with collars, tension stays and
        # a separate post between each panel. Reserve the end post at exit.
        pane = fit(scan(CHAIN,12),[self.W-.072,self.H*.949,.052],(0.,.048,0.))
        v, t = pane
        wire = v[t[:,0],8]==14
        for group in [wire, ~wire]:
            skin = bendable(compact(v,t[group]),.144 if group is wire else .295)
            self.parts.append(tag(skin,self.piece(),self.rand(.91,1.087),.43))
        for side in ([1,-1] if self.last else [1]):
            part = fit(scan(CHAIN,4 if side==1 else 5), (.149,self.H+.125,.148),
                       (side*x,-.105,0.))
            self.parts.append(tag(part,self.piece(),self.rand(.89,1.03),self.rand(0,1)))

    def brush(self):
        x = self.left
        self.stake(x,.049,self.H+.034,.089,.025,True)
        if self.last:
            self.stake(-x,.049,self.H+.02,.087,-.025,True)
        count = 54
        for i in range(count):
            if i%6 == 0:
                k = self.piece()
            center = x+(i+.5)*self.W/count
            width = self.rand(.024,.046)
            z = self.rand(-.061,.006)
            top = self.rand(.88,1.219)
            lean = self.rand(-.057,.057)
            tint = self.rand(.711,1.14)
            self.beam(k,(center,-.072,z),(center+lean,top,z+self.rand(-.051,.036)),width,width*.892,
                      tint,QUAD,.682,.019,roll=self.rand(-.39,.39),grain=1.63)
        for y in [.253,.841]:
            k = self.piece()
            self.beam(k,(x,y,.064),(-x,y-.016,.064),.047,tint=.632,shape=LOG,taper=.72)
            for z in [-.084,.022]:
                self.beam(k,(x,y+.014,z),(-x,y-.006,z),.011,tint=.784,shape=QUAD)

    def drift(self):
        x = self.left
        self.stake(x,.0,self.H,.104)
        if self.last:
            self.stake(-x,.0,self.H,.104)
        # A rear brace and a short anchor on the exposed side.
        for direction in [-1,1]:
            k = self.piece()
            self.beam(k,(x,-.079,.391*direction),(x,self.H*.823,.032*direction),.061,.082,.801)
        for i in range(1,16):
            center = x + self.W*i/16
            z = -.079
            height = self.rand(1.281,1.39)
            k = self.piece()
            self.beam(k,(center,.112,z),(center+self.rand(-.023,.023),height,z),.088,.019,
                      self.rand(.803,1.08),shape=QUAD,wear=.013)
        for y in [.233,.764,1.267]:
            k = self.piece()
            for z in [-.064,-.091]:
                self.beam(k,(x,y,z),(-x,y,z),.013,tint=.438,shape=QUAD,layer=13)

    def bake(self, variant):
        [self.pasture,self.forest,self.wire,self.brush,self.drift][self.zone]()
        pair = join(*self.parts)
        v, t = pair
        # Only authored opaque members may reduce. Preserve every hole
        # in the chain link, as well as rigid islands for impact playback.
        levels = []
        if self.zone == 2:
            for error, target in [(.011,1871),(.043,315)]:
                items = []
                for k in range(1,self.index+1):
                    section = t[np.rint(v[t[:,0],10]*32)==k]
                    if np.all(v[section[:,0],8]==14):
                        items.append(section)
                    else:
                        items.append(reduce((v,section),max(40,int(len(section)/len(t)*target))))
                levels.append((error,np.vstack(items)))
        save('z%dk2v%d' % (self.zone,variant),pair,levels)


if __name__ == '__main__':
    for zone in range(5):
        for variant in range(5):
            Gate(zone,variant).bake(variant)
