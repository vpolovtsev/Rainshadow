"""[FICTIONAL] Vary the crown, bark, growth habit and understory by region.

The 25 coarse proxies are orthographic photographs of the actual crowns
rendered by proxy.py. All active and downed variants share a UV layout.
"""
from math import pi
from functools import lru_cache
import numpy as np
from mesh import scan, flower, size, fit, transform, yaw, tag, join, shrink, reduce, save, compact

@lru_cache(None)
def source(name, i):
    pair = flower(i) if name == 'flowers' else scan(name, i)
    if name == 'flowers':
        return shrink(pair, 2513)
    if name == 'searsia_lucida' and i <= 4:
        # Thin the woody skeleton separately. Treating the small
        # disconnected leaf faces as bark prunes the crown to bare twigs.
        v, t = pair
        cut = v[t[:,0],9] > .5
        bark = shrink(compact(v,t[~cut]), 6021)
        leaves = shrink(compact(v,t[cut]), 19613)
        return join(bark, leaves)
    return pair


class Crown:
    def __init__(self, zone, variant):
        self.zone, self.variant = zone, variant
        self.rng = np.random.default_rng(zone*1131 + variant*893 + 78539)
        self.base = size(zone, 1)
        self.stems = []

    def rand(self, a, b):
        return self.rng.uniform(a, b)

    def shoot(self, name, i, dim, at, spin=None, tint=1.):
        angle = self.rand(-pi, pi) if spin is None else spin
        p = transform(source(name, int(i)), yaw(angle))
        plant = fit(p, self.base*dim, np.asarray(at)*self.base, bury=.058)
        k = 1 + len(self.stems)
        blob = tag(plant, k, tint*self.rand(.84,1.07), self.rand(.0,1.))
        v, t = blob
        # Compact, box-pruned ends on town hedges. Bow the shoulders of
        # uncut shrubs instead of forcing every plant into a cube.
        if self.zone == 2 and name != 'flowers':
            for axis, cap in [(0,.521),(2,.504)]:
                c = cap*self.base[axis]
                v[:,axis] = c * np.tanh(v[:,axis]*1.541/c)
            v[:,1] = np.minimum(v[:,1], self.base[1] + .044*np.sin(v[:,0]*27+v[:,2]*9.1))
        h = np.clip(v[:, 1]/self.base[1], 0., 1.)
        v[:, 12] = (.183+.707*h) * (.47+.52*v[:,9]) * h
        v[:, 11] *= .754+.246*np.sqrt(h)
        self.stems.append((v,t))

    def pasture(self):
        # Wild hedge with a dense inner crown, broken shoots and a few
        # lighter flowering stems on its shoulders.
        self.shoot('searsia_lucida', 1 + (self.variant%4), (1.362,1.063,1.107), (.0,.0,.0))
        self.shoot('searsia_lucida', 5, (.797,.782,.889), (.123,.0,.116))
        for i in [-1,1]:
            self.shoot('shrub_02', self.rng.integers(4), (.738,self.rand(.848,1.135),.761),
                       (i*.263,.0,self.rand(-.083,.082)),tint=1.124)
        self.shoot('shrub_03',self.variant%4,(.311,.348,.252),(.07,0.,-.397),tint=.83)
        if self.variant % 2 == 0:
            self.shoot('flowers',self.variant,(.246,.511,.206),(-.2,0.,.438))

    def forest(self):
        self.shoot('searsia_lucida', self.variant % 5, (1.22,1.131,1.09), (.0,.0,.0))
        self.shoot('searsia_lucida', 5+(self.variant%2), (.661,.77,.512),
                   (self.rand(-.226,.24),0.,self.rand(-.213,.211)),tint=.918)
        for s in [-1,1]:
            self.shoot('shrub_03',self.rng.integers(4),(.263,.268,.324),
                       (.31*s,.0,self.rand(-.231,.22)),tint=.873)

    def privet(self):
        self.shoot('searsia_lucida',self.variant,(1.479,1.328,1.423),(.0,.0,.0))
        for i in [-1,1]:
            self.shoot('searsia_lucida', 5, (.962,self.rand(1.1,1.24),1.146),
                       (i*.198,.0,.0),tint=1.037)
        for i in [-1,1]:
            self.shoot('flowers',self.rng.integers(9),(.239,self.rand(.379,.661),.215),
                       (.224*i,.0,.39 if self.variant%2==0 else -.392),tint=.946)
        self.shoot('shrub_03', self.variant%4,(.286,.368,.213),
                   (.0,.0,-.36 if self.variant%2==0 else .36),tint=.824)

    def thorn(self):
        self.shoot('wild_rooibos_bush',self.variant%2,(1.13,1.09,.967),(.0,.0,.0))
        for s in [-1,1]:
            self.shoot('wild_rooibos_bush',self.rng.integers(2,5),
                       (self.rand(.44,.72),self.rand(.479,.841),.554),(.294*s,.0,self.rand(-.216,.243)))
        self.shoot('shrub_02',3,(.481,.373,.428),(.05,0.,-.264),tint=.91)

    def willow(self):
        self.shoot('wild_rooibos_bush',1,(1.078,.98,1.131),(.0,.0,.0),tint=.881)
        self.shoot('searsia_lucida',5,(1.006,.745,.815),(.0,.0,.0),tint=.891)
        for i in range(9):
            a = .31 + i*2*pi/9
            self.shoot('shrub_03', self.rng.integers(4), (.256,self.rand(.493,.939),.294),
                       (.393*np.cos(a),.0,.411*np.sin(a)),tint=.879)

    def model(self):
        [self.pasture,self.forest,self.privet,self.thorn,self.willow][self.zone]()
        v, tris = join(*self.stems)
        mid = []
        # Reject disconnected micro triangles early without collapsing
        # across two neighbouring root systems in a run-over.
        for i in range(len(self.stems)):
            where = np.rint(v[tris[:,0],10]*32)==i+1
            idx = tris[where]
            # Reduce each stem in its own local index space.
            keep, back = np.unique(idx, return_inverse=True)
            part = reduce((v[keep],back.reshape(-1,3)),max(327,int(len(idx)*.268)))
            mid.append(keep[part])
        return (v,tris), np.vstack(mid)


if __name__ == '__main__':
    from proxy import Photographer
    photos = Photographer()
    for zone in range(5):
        for variant in range(5):
            pair, mid = Crown(zone,variant).model()
            proxy = photos.render(zone,variant,pair)
            far = proxy[1] + len(pair[0])
            v, _ = join(pair, proxy)
            save('z%dk1v%d' % (zone,variant), (v,pair[1]), [(.013,mid),(.067,far)])
    photos.save()
