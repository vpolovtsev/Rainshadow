"""[FICTIONAL] Cosmetic tracked artwork. All coordinates are local to the game meshes.

Bake the hard edges, broad-panel gradients and pocket shadows here. The moving
sun, rain, dust, paint abrasion and scars remain in the game material. Keep
attachments and canvas on separate surfaces for the wreckage baker.
"""
import numpy as np
from embreex import rtcore_scene
from embreex.mesh_construction import TriangleMesh
from scipy.spatial.transform import Rotation

from source import Panel
from detail import Detail, rgb
from collar import aperture
from export import Exhibit

DULL = rgb('454439')
BOOT = rgb('2c2c28')
DARK = rgb('171917')
PIN = rgb('868276')
LENS = rgb('28393d')
WEB = rgb('56523e')
AMBER = rgb('8f5328')
RED = rgb('7c3026')
# Stored per face as a narrow band in U. V is the exposed-edge weight.
COAT, FIXED, CASTING, PRISM, RUBBER, BARK, WOOD = range(7)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1.e-12)


def spin(axis, angle):
    return Rotation.from_euler(axis, angle).as_matrix()


def axis(a, b):
    d = unit(np.asarray(b) - a)
    u = unit(np.cross(d, (0, 1, 0) if abs(d[1]) < .9 else (1, 0, 0)))
    return np.stack((d, u, np.cross(d, u)), axis=1)


def merged(parts):
    def field(name):
        return np.vstack([getattr(p, name) for p in parts]).astype('f')
    off = np.cumsum([0] + [len(p.position) for p in parts[:-1]])
    ix = np.vstack([p.faces.astype('i')+i for p, i in zip(parts, off)]).astype('i')
    return Panel(field('position'), field('normal'), field('uv'), ix, 0)


def refine(p, colour, step):
    # Longest-edge bisection only on the broad plates. Preserve all hard splits.
    values = np.hstack([p.position, p.normal, p.uv, colour]).astype('f')
    f = p.faces
    fixed = []
    for _ in range(24):
        tri = values[f, :3]
        delta = tri - tri[:, [1, 2, 0]]
        d2 = np.einsum('ijk,ijk->ij', delta, delta)
        move = d2.max(1) > step**2
        fixed.append(f[~move])
        if not move.any():
            break
        sel = f[move]
        k = d2[move].argmax(1)
        a, b, c = sel[np.arange(len(sel))[:, None], (k[:, None]+np.arange(3)) % 3].T
        edge, m = np.unique(np.sort(np.c_[a, b]), axis=0, return_inverse=True)
        m = m.ravel()+len(values)
        values = np.vstack([values, values[edge].mean(1)])
        f = np.vstack([np.c_[a, m, c], np.c_[m, b, c]]).astype('i')
    else:
        raise ArithmeticError('Large or malformed part')
    return Panel(values[:, :3], unit(values[:, 3:6]), values[:, 6:8], np.vstack(fixed), 0), values[:, 8:]


def borders(p):
    # Detect genuinely exposed bends. A UV seam, a painted line or a vertex
    # inserted by the visibility pass must not produce a line of bare metal.
    v, n, ix = p.position, p.normal, p.faces
    _, to = np.unique(np.rint(v*4000).astype('i'), axis=0, return_inverse=True)
    to = to.ravel()
    mean = np.zeros((to.max()+1, 3), 'f')
    np.add.at(mean, to, n)
    bend = 1 - (unit(mean)[to]*n).sum(1)
    t = v[ix]
    # Estimate the curvature at shared edges from the surrounding faces.
    centroid = t.mean(1, keepdims=True)
    turn = np.zeros(len(mean), 'f')
    offset = (t-centroid) * unit(mean)[to[ix]]
    convex = offset.sum(2)
    np.maximum.at(turn, to[ix].ravel(), convex.ravel())
    return np.clip(5.*bend, 0., 1.) * np.clip(turn[to]*270., 0., 1.)


def daylight(parts, samples=40):
    # Cosine-weighted near-field visibility. Ignore distant silhouettes so a
    # raised gun does not leave a black streak permanently printed on the deck.
    p = merged(parts)
    keep = rtcore_scene.EmbreeScene()
    geometry = TriangleMesh(keep, p.position, p.faces)
    n = p.normal
    c = p.position+n*.0017
    angle = np.arange(len(c), dtype='f')*2.3999632
    a = unit(np.cross(n, np.eye(3, dtype='f')[np.argmin(abs(n), axis=1)]))
    b = np.cross(n, a)
    blocked = np.zeros(len(c), 'f')
    for i in range(samples):
        r = ((i+.5)/samples)**.5
        al = angle+2.3999632*i
        d = ((1-r*r)**.5)*n+r*(np.cos(al)[:, None]*a+np.sin(al)[:, None]*b)
        dist = keep.run(c, d, output=1)['tfar']
        blocked += np.maximum(0., 1.-dist/.295)**1.4
    return np.clip((1.-.82*blocked/samples)**1.33*(.944+.056*n[:, 1]), .119, 1.)


class Skin(Detail):
    def __init__(self):
        super().__init__()
        self.mode = COAT
        self.styles = []

    def face(self, vertices, shade):
        n = len(self.parts)
        super().face(vertices, shade)
        if len(self.parts) > n:
            self.styles.append(self.mode)

    def donor(self, p, shade, style=COAT):
        if not len(p.faces):
            return
        self.parts.append(p)
        self.colours.append(np.broadcast_to(shade, (len(p.position), 3)))
        self.styles.append(style)

    def box(self, c, size, shade, bevel=.009, basis=None, style=COAT):
        self.mode = style
        if min(size) < .046:
            # Small hinges and grille blades have square ends. Each uses six
            # quads instead of a thin eight-corner bevel with a long fan cap.
            block = np.array([(1, -1, -1), (-1, -1, -1), (-1, -1, 1), (1, -1, 1),
                              (1, 1, -1), (-1, 1, -1), (-1, 1, 1), (1, 1, 1)])*size*.5
            block = (block if basis is None else block@basis.T)+c
            self.loft(block[:4], block[4:], shade)
            self.face(block[4:], shade*1.064)
            self.face(block[3::-1], shade*.8)
        else:
            self.case(c, size, shade, bevel, basis)
        self.mode = COAT

    def pin(self, a, b, r, shade, sides=10, style=CASTING):
        self.mode = style
        self.rod(a, b, r, shade, sides)
        self.mode = COAT

    def shell(self, rows, shade):
        # Clockwise viewed from below, -Z at the first station.
        rings = [np.array([(x, y, z) for x, z in outline]) for y, outline in rows]
        if np.cross(rings[0][1]-rings[0][0], rings[0][2]-rings[0][0])[1] < 0:
            rings = [r[::-1] for r in rings]
        self.face(rings[0][::-1], shade*.61)
        for i in range(1, len(rings)):
            self.loft(rings[i-1], rings[i], shade*(1.076 if i == len(rings)-1 else 1.))
        self.face(rings[-1], shade)

    def assembly(self, step):
        p = merged(self.parts)
        c = np.vstack(self.colours)
        p.uv[:, 0] = np.repeat(self.styles, [len(q.position) for q in self.parts])
        p.uv[:, 1] = 0.
        p, c = refine(p, c, step)
        p.uv[:, 1] = borders(p)
        # Give the importer a non-degenerate tangent even on a single flat item.
        p.uv += .003 * np.c_[p.position[:, 0]+.31*p.position[:, 2],
                            p.position[:, 2]-.51*p.position[:, 1]]
        return p, c


class Body:
    def __init__(self, key, paint):
        self.key, self.coat = key, rgb(paint)
        self.hull = Skin()
        self.upper = Skin()
        self.tube = Skin()
        self.panels = Skin()
        self.trim = Detail()
        self.cloth = Detail()
        self.carrier = Skin()
        self.rest = Skin()

    def segments(self):
        # Slot endings are consumed by Traverse, the contact baker and
        # the loss-of-parts pass. Conventional tank rigs use just three.
        groups = [('Lower', self.hull), ('Upper', self.upper), ('Tube', self.tube)]
        if self.carrier.parts or self.rest.parts:
            assert self.carrier.parts and self.rest.parts
            groups.extend([('Carrier', self.carrier), ('Rest', self.rest)])
        return groups

    def raw(self):
        skins = [s for _, s in self.segments()]
        return [p for group in skins+[self.panels, self.trim, self.cloth] for p in group.parts]

    def write(self, fast=False):
        out = Exhibit('body'+self.key)
        for label, section in self.segments():
            p, colours = section.assembly(.38 if fast else .27)
            out.surface([p], 'paint'+label, colours, ao=False)
        if self.panels.parts:
            p, colours = self.panels.assembly(.33)
            out.surface([p], 'trimLower', colours, ao=False)
        self.trim.surface(out, 'trimUpper', ao=False)
        self.cloth.surface(out, 'textileUpper', ao=False)
        chunks = [Panel(*s[:4], 0) for s in out.surfaces]
        for part in chunks:
            assert all(np.isfinite(v).all() for v in (part.position, part.normal, part.uv))
            assert part.faces.min() >= 0 and part.faces.max() < len(part.position)
        mask = daylight(chunks, 8 if fast else 52)
        start = 0
        for s, p in zip(out.surfaces, chunks):
            end = start+len(p.position)
            s[4][:] *= mask[start:end, None]
            start = end
        # Cut after the assembled bake to preserve contact darkening
        # under the turning assembly, even when the seat is exposed.
        out.surfaces[0] = aperture(self.key, out.surfaces[0])
        out.write()
        print(self.key, len(mask), 'vertices', sum(len(p.faces) for p in chunks),
              'faces', [len(p.faces) for p in chunks], flush=True)
