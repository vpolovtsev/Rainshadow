"""Recondition the original, static undercarriages for Rainshadow.
Bake from the four credited tank models. Each GLB is a set of four local
surfaces. The game shares those index buffers between the moving axles.
"""
# [FICTIONAL] The normalized coordinates fit the visible game rigs.
from math import tau, sin, cos

import numpy as np
from scipy.spatial.transform import Rotation

from column import BIND, Original, Exhibit, groups
from detail import Detail, rgb
from foundry import daylight, merged, unit


def stock(name):
    model = Original(name)
    if name == 'parsons':
        for p in model.panels:
            p.position = (p.position - [.005, .008, .060]) * [6.15, 6.04, 6.08]
    else:
        angle, scale, offset, _ = BIND[name]
        model.transform(Rotation.from_euler('y', angle, degrees=True).as_matrix(), offset, scale)
    return model.panels


def islands(p, keep):
    group, low, high = groups(p)
    return p.crop(np.isin(group, keep))


def wheel(out, kind, pieces, bead=None, reverse=False, teeth=0):
    p = merged(pieces)
    if reverse:
        p.position *= [-1., 1., -1.]
        p.normal *= [-1., 1., -1.]
    # Preserve the silhouette and axially centred dish. Use a common radius
    # frame for the two sides, with the ornament facing out on positive X.
    lo, hi = p.position.min(0), p.position.max(0)
    half = .5 * (hi - lo)
    middle = .5 * (hi + lo)
    p.position -= middle
    scale = np.array([.483/half[0], 1./half[1], 1./half[2]])
    p.position *= scale
    p.normal = unit(p.normal/scale)
    r = np.linalg.norm(p.position[:, 1:], axis=1)
    base = rgb('8f8a7b')
    depth = np.clip(p.position[:, 0]+.38, 0, 1)
    color = np.outer(.681+.36*depth, base)
    if bead:
        rubber = np.clip((r-bead)/.041, 0, 1)[:, None]
        color = color*(1.-rubber) + rgb('393735')*rubber
    else:
        tooth = np.clip((r-.826)*8.3, 0., 1.)[:, None]
        color = color*(1.-tooth) + rgb('766f60')*tooth
    # The inner bearing runs into the suspension station. This dark stub
    # also closes the gap in donors exported without the underside.
    a = Detail()
    a.turned((0, 0, 0), [(-.863, .0, rgb('342f2c')), (-.857, .132, rgb('473d34')),
                          (-.64, .14, rgb('494138')), (-.515, .19, rgb('39342e')),
                          (-.27, .177, rgb('564e43')), (-.212, .0, rgb('463c34'))], 14)
    if teeth:
        # On this older model both ends were the same open guide.
        # Give only the rear ring a separate line of raised teeth.
        p.position[:, 1:] *= .89
        for j in range(teeth):
            theta = (j+.32)*tau/teeth
            y,z = .931*cos(theta),.931*sin(theta)
            m = Rotation.from_euler('x', theta).as_matrix()
            for side in (-1., 1.):
                a.case((side*.194-.04,y,z),(.086,.157,.147),
                       rgb('645f56'),.025,m)
    else:
        # Keep the outer hub nuts in the donor's normalised face.
        if bead and bead>.85:
            x = min(.483, np.max(p.position[r<.294, 0]))
            for i in range(8):
                theta = (i+.5)*tau/8
                y,z = .207*cos(theta),.207*sin(theta)
                a.rod((x-.139,y,z),(x+.013,y,z), .026, rgb('59554c'), 6)
    p = merged([p]+a.parts)
    color = np.vstack([color]+a.colours)
    color *= (.61+.39*daylight([p], 32))[:, None]
    assert np.ptp(p.position[:, 1], axis=0) > 1.95
    p.uv[:] = p.position[:, 1:]+np.array([.23, .36])*p.position[:, :1]
    out.surface([p], kind, color, ao=False)


def link(out, pieces, center, pitch, breadth, rubber=False):
    # Registration plane is the steel shoe joint. Return unit longitudinal
    # spacing and width. Preserve the height of the inward guide horn.
    p = merged(pieces)
    p.position -= center
    scale = np.array([1./breadth, 1., 1./pitch])
    p.position *= scale
    p.normal = unit(p.normal/scale)
    low = p.position[:, 1].min()
    p.position[:, 1] += -.044-low
    x,y,z = p.position.T
    steel = rgb('645d53')
    edge = np.clip((abs(x)-.329)*5.7, 0, 1)
    color = np.outer(.81+.61*edge, steel)
    if rubber:
        foot = np.clip((-.006-y)*47., 0, 1)[:, None]
        color = color*(1.-foot)+foot*rgb('34302b')
    else:
        color *= 1.+.42*np.clip((-y-.024)*54., .0, 1.)[:, None]
    p.uv[:] = np.stack((x+.418*y,z-.314*y), axis=1)
    # Rods and exposed ends cross the width of the paired pads. Preserve
    # space between adjacent shoes at the tight end of the return.
    detail = Detail()
    if rubber:
        detail.rod((-.498,-.003,.235),(.498,-.003,.235),.014,rgb('625d53'),7)
        if pitch<.21:
            detail.rod((-.498,-.003,-.25),(.498,-.003,-.25),.014,rgb('706959'),7)
    else:
        detail.rod((-.513,.0,.328),(.513,.0,.328),.017,rgb('726a59'),7)
        detail.rod((-.508,.0,-.306),(.508,.0,-.306),.016,rgb('696150'),7)
        for sign in (-1.,1.):
            detail.case((sign*.457,-.007,-.305),(.087,.047,.562),rgb('594f42'),.009)
    p = merged([p]+detail.parts)
    color = np.vstack([color]+detail.colours)
    assert np.ptp(x)<1.15 and np.ptp(z)<1.77 and max(y)<.244
    color *= (.79+.21*daylight([p], 36))[:, None]
    out.surface([p], 'shoe', color, ao=False)


def abrams(out):
    # Calvin Parsons' road wheel, separate idler and scalloped final drive.
    # Each rubber pad is offset a half link from its pin and pair of guides.
    v = stock('parsons')
    wheel(out, 'road', [v[30]], .793)
    wheel(out, 'idler', [v[228]], .818)
    wheel(out, 'drive', [v[90]])
    link(out, [v[59],v[50]], [1.407, 0., .073], .195, .611, True)


def type99(out):
    v = stock('type98')
    wheel(out, 'road', [v[10]], .79)
    wheel(out, 'idler', [v[16]])
    wheel(out, 'drive', [v[17]], teeth=11)
    g, lo, hi = groups(v[33])
    x,y,z = ((lo+hi)*.5).T
    mask = (y<.151)&(z>-.118)&(z<.112)
    link(out, [v[33].crop(mask[g])], [1.53, 0., -.081], .243, .713, True)


def t90(out):
    v = stock('oak')
    sections = []
    # The hub, rim, tyre and inset fasteners cross several materials.
    for index in (0,5,7,26):
        p = v[index]
        g, lo, hi = groups(p)
        sections.append((p,g,(lo+hi)*.5,hi-lo))

    for label, y0, z0, max_r in (('road',.415,-2.061,.253),
                                 ('idler',.643,-2.803,.21),
                                 ('drive',.646,2.783,.301)):
        batch = []
        for p,g,piv,span in sections:
            x,y,z = piv.T
            mask = (x>1.103)&(x<1.687)&(np.hypot(y-y0,z-z0)<max_r)&(span[:, 2]<.81)
            if mask.any():
                batch.append(p.crop(mask[g]))
        wheel(out, label, batch, .864 if label=='road' else None)
    link(out, [islands(v[18], [1098,1196,1280,1363,1448])], [1.377,0.,-.012], .159, .603)


def karrar(out):
    v = stock('t72')
    wheel(out, 'road', [islands(v[1],[79])], .876)
    wheel(out, 'idler', [islands(v[1],[7])], reverse=True)
    wheel(out, 'drive', [islands(v[2],[102])])
    link(out, [islands(v[1],[52])], [1.434, 0., -.057], .222, .63)


def build(key):
    out = Exhibit('running'+key)
    {'20': abrams, '21': type99, '22': t90, '23': karrar}[key](out)
    assert len(out.surfaces) == 4
    print(key, *(f'{s[5]} {len(s[3])}' for s in out.surfaces), flush=True)
    out.write()


if __name__ == '__main__':
    import sys
    for name in sys.argv[1:] or ['20','21','22','23']:
        build(name)
