"""Shared exterior dressing and animation islands. Render-space lengths, Y up, nose toward -Z."""
# [FICTIONAL] Moving exterior dressing follows authored game animation.
import math

import numpy as np

from studio import Mesh, WHITE, UP, RIGHT, REAR

DOWN, FRONT = (0, -1, 0), (0, 0, -1)
INK, RUBBER, CARBON, CAST, STEEL = '212427', '333335', '43484a', '626666', 'b0ada4'
CERAMIC = 'a8a69d'
PAINT = ('435868', '924931', '536559', '986b39')
TRIM = ('c7994e', 'beb3a5', '748881', '3d5348')
SIDES = (-1, 1)


def fastener(b, center, radius, axis=UP):
    # A dark undercut, burnished head, recessed hex impression.
    b.loft(center, [(-.24*radius, radius, radius), (0, radius, radius),
                    (.09*radius, .76*radius, .76*radius), (.13*radius, .67*radius, .67*radius)],
           STEEL, 11, steps=8, axis=axis, open_ends=True)
    b.loft(center, [(.13*radius, .69*radius, .69*radius), (.14*radius, .36*radius, .36*radius)],
           STEEL, 11, steps=6, axis=axis, cap=(INK, 10))


def seam(b, a, c, radius, color=INK, tile=10):
    b.rod(a, c, radius, color, tile, steps=8, lip=.05)


def light(body, center, scale, front):
    x, y, z = center
    d = -scale if front else scale
    body.pad(center, (1.45*scale, 1.12*scale, 1.28*scale), RUBBER, 10, steps=10)
    body.pad((x, y, z+.4*d), (1.16*scale, .8*scale, scale), 'ff9153' if front else '7fcfb3',
             11, power=.7, surface=1 if front else 2, steps=10)


def lens(b, center, r, axis=FRONT, rim=CAST):
    # A continuous deep bezel rolls inward over the edge of the convex front element.
    rings = [(-.24, .94), (.02, 1.), (.22, 1.), (.26, .97), (.32, .87), (.45, .87),
             (.48, .84), (.48, .735), (.46, .71), (.14, .67), (.13, .61)]
    b.loft(center, [(t*r, w*r, w*r) for t, w in rings], INK, 13, axis=axis, steps=32, open_ends=True)
    a = np.array(center)
    d = np.array(axis)*r
    b.loft(center, [(.075*r, r, r), (.105*r, 1.02*r, 1.02*r), (.19*r, 1.02*r, 1.02*r),
           (.21*r, r, r)], rim, 11, axis=axis, steps=32, open_ends=True)
    # Bright inner edge separated from the outer hoop by a blackened reveal.
    b.loft(center, [(.454*r, .866*r, .866*r), (.493*r, .826*r, .826*r),
           (.493*r, .79*r, .79*r), (.47*r, .768*r, .768*r)], '9c8c66', 11,
           axis=axis, steps=32, open_ends=True)
    b.loft(center, [(.29*r, .724*r, .724*r), (.31*r, .715*r, .715*r),
           (.31*r, .692*r, .692*r)], '465963', 11, axis=axis, steps=32, open_ends=True)
    b.glass(a+d*.165, r*.691, axis)


def camera(body, f, center, r, anchor, compact=False):
    x, y, z = center
    optic = Mesh('Optic', center)
    # One-piece isolated yoke; its orientation is animated by suspension.gd.
    body.rod((x, anchor, z), (x, y+1.13*r, z), .49*r, RUBBER, 13, end=.68*r, steps=16)
    body.rod((x, y+1.14*r, z), (x, y+1.37*r, z), .78*r, INK, 11, steps=20)
    body.rod((x, y+1.29*r, z), (x, y+1.33*r, z), .80*r, TRIM[f], 11, steps=20)
    tone = (STEEL, PAINT[1], CAST, TRIM[3])[f]
    optic.pad((x, y+1.06*r, z), (2.55*r, .26*r, .68*r), CAST, 11)
    for s in SIDES:
        xx = x+s*1.19*r
        optic.pad((xx, y+.51*r, z), (.29*r, 1.26*r, .76*r), tone, 11, power=.58)
        optic.rod((x+s*.85*r, y, z), (x+s*1.42*r, y, z), .45*r, INK, 13, end=.34*r)
        fastener(optic, (x+s*1.43*r, y, z), .27*r, (s, 0, 0))
    optic.loft(center, [(-.96*r, .76*r, .71*r), (-.79*r, .95*r, .89*r),
               (-.48*r, r, r), (.49*r, r, r), (.77*r, .9*r, .89*r), (.92*r, .62*r, .61*r)],
               CARBON if f != 1 else CERAMIC, 8, (.72, .86, .35, .48)[f], 24, cap=(WHITE, 14))
    if not compact:
        optic.rod((x, y, z-.89*r), (x, y, z-1.28*r), .86*r, INK, 13, steps=24)
        optic.rod((x, y, z-1.09*r), (x, y, z-1.14*r), .87*r, PAINT[f], 11, steps=24)
        for s in SIDES:
            optic.pad((x+s*.71*r, y+.616*r, z-.32*r), (.4*r, .4*r, .72*r), tone, 11, power=.69)
            seam(optic, (x+s*.78*r, y+.8*r, z-.51*r), (x+s*.78*r, y+.8*r, z-.18*r), .056*r, RUBBER)
    optic.rod((x, y, z+.79*r), (x, y, z+.954*r), .63*r, CAST, 11, end=.54*r, cap=(WHITE, 14))
    lens(optic, (x, y, z-(1. if compact else 1.39)*r), r*.91, rim=STEEL)
    return optic


def prop(pivot, index, radius, compact=False, rear=False):
    # Opaque blurs are shadows only. Match the number and orientation of the exposure lobes.
    mesh = Mesh('Rotor'+str(index), pivot)
    rows = [(radius*t, radius*w, radius*h, radius*rise, radius*lead) for t, w, h, rise, lead in [
        (.03, .036, .013, .0, 0), (.18, .074, .018, .001, -.029), (.42, .08, .012, .012, -.035),
        (.76, .06, .008, .021, .005), (.97, .035, .006, .026, .042), (1, .016, .004, .032, .058)]]
    blades = 3 if compact else 2
    for i in range(blades):
        angle = math.tau*i/blades
        mesh.loft(pivot, rows, RUBBER, 9, .78, 8, (math.cos(angle), 0, math.sin(angle)))
    if rear:
        turn = np.array(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
        mesh.surfaces[0] = [((p-pivot) @ turn+pivot, n @ turn, uv, col, ix)
                            for p, n, uv, col, ix in mesh.surfaces[0]]
    return mesh


def rotor(body, f, index, center, radius, compact=False):
    x, y, z = center
    a = 13 if compact else 25
    tower = [(-1.37, .51), (-1.12, .82), (-.74, 1.), (-.43, 1.), (-.31, .87), (-.24, .74)]
    body.loft(center, [(k*a, r*a, r*a) for k, r in tower], RUBBER, 8, .92, 16, UP)
    shell = (PAINT[0], CAST, TRIM[2], '996838')[f] if compact else (CAST, STEEL, CARBON, CAST)[f]
    for low, high, r, col, tile in [(-.32, -.08, .87, INK, 10), (-.11, .01, .86, 'ac673a', 11),
                                    (-.03, .72, .91, shell, 11), (.42, .62, .92, CAST, 13),
                                    (.68, .87, .68, RUBBER, 11), (.83, 1.13, .53, INK, 8)]:
        body.rod((x, y+a*low, z), (x, y+a*high, z), a*r, col, tile, steps=16)
    body.loft(center, [(.096*a, .926*a, .926*a), (.273*a, .926*a, .926*a)],
              TRIM[f], 8, axis=UP, steps=16, open_ends=True)
    fastener(body, (x, y+1.17*a, z), .37*a)
    light(body, (x, y-a*.75, z + (-.77 if z < 0 else .77)*a), a*.55, z < 0)
    return prop((x, y+.96*a, z), index, radius, compact=compact)


def straps(b, center, w, h, length, cloth, stations, band):
    # Slightly bulged canvas cover, soft binding and interrupted woven straps with buckles.
    x, y, z = center
    # Press the soft corners in at each binding instead of filling a rigid box.
    cover = [(-length*.5, .42*w, .41*h), (-length*.46, .48*w, .48*h)]
    for dz in stations:
        cover.extend([(dz-band*.73, .5*w, .5*h), (dz, .47*w, .45*h), (dz+band*.73, .5*w, .5*h)])
    cover.extend([(.46*length, .48*w, .48*h), (.5*length, .42*w, .41*h)])
    b.loft(center, cover, cloth, 15, power=.37, steps=24)
    for dz in stations:
        b.pad((x, y, z+dz), (w+1., h+1., band), INK, 15, power=.33, steps=24)
        b.pad((x+.16*w, y+h*.5+.5, z+dz), (.28*w, 3.5, band+3.5), CAST, 11, steps=8)
        b.pad((x+.16*w, y+h*.5+2.2, z+dz), (.17*w, 1.5, band), RUBBER, 15, steps=8)
        seam(b, (x+.085*w, y+h*.5+3., z+dz), (x+.235*w, y+h*.5+3., z+dz), .8, STEEL, 11)
    for s in SIDES:
        b.tube([(x+s*w*.49, y, z+length*t) for t in (-.48, -.30, .32, .48)], 1.35, CAST, 15, 6)
