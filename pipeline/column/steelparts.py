"""[FICTIONAL] Model fittings. Orientation and placement are for the game art."""
from math import tau, sin, cos

import numpy as np

from foundry import (axis, spin, unit,
                     DULL, DARK, BOOT, CASTING, PRISM, COAT, FIXED, RUBBER, LENS)


def cable(art, path, radius, colour, rings=8):
    # Bend once per knot with a parallel-transport frame.
    path = np.asarray(path)
    tangents = unit(np.gradient(path, axis=0))
    start = axis(path[0], path[1])[:, 1]
    steps = np.arange(rings)*tau/rings
    a = start
    previous = None
    for p, along in zip(path, tangents):
        b = unit(np.cross(along, a))
        a = np.cross(b, along)
        rim = p+radius*(np.outer(np.cos(steps), a)+np.outer(np.sin(steps), b))
        if previous is not None:
            art.loft(previous, rim, colour)
        previous = rim


def grab(art, c, across, leg, colour, width=.009):
    a, b, c = np.asarray(across)*.5, np.asarray(leg), np.asarray(c)
    loop = [c-a, c-a+.77*b, c-a*.91+b, c+a*.91+b, c+a+.77*b, c+a]
    cable(art, loop, width, colour)


def eye(art, start, w, h, paint, angle=0., pane=LENS):
    # Thick seal, recessed front optic and an overhanging sun shield.
    r = spin('y', angle)
    origin = np.array(start)
    for dz, sx, sy, depth, tint, mode in (
            (.043, 1.3, 1.4, .103, paint, COAT),
            (-.012, 1.1, 1.1, .019, DARK, RUBBER),
            (-.022, 1., 1., .009, pane, PRISM)):
        art.box(origin+r@[0., 0., dz], (sx*w, sy*h, depth), tint, .006, r, mode)
    art.box(origin+r@[0., .69*h, .011], (w*1.37, .019, .174), paint*.95, .004, r)


def lid(art, c, size, paint, clips=2, yaw=0.):
    r = spin('y', yaw)
    w, d = size
    for y, e, col in ((.0, .012, BOOT), (.016, 0., paint)):
        art.box(c+r@[0., y, 0.], (w+e, .021, d+e), col, .011, r, COAT if y else RUBBER)
    for x in np.linspace(-w*.32, w*.32, clips):
        pt = c+r@[x, .024, .5*d]
        art.pin(pt-r@[.055, 0., 0.], pt+r@[.055, 0., 0.], .019, paint*.79)
    grab(art, c+r@[0., .016, -.27*d], r@[min(.22, w*.6), 0., 0.],
         (0., .062, 0.), paint*.83)


def grille(art, c, size, paint, bars=15, angle=0., rake=0.):
    r = spin('y', angle) @ spin('x', rake)
    w, d = size
    art.box(c, (w+.032, .018, d+.029), paint, .01, r)
    art.box(c+r@[0., .01, 0.], (w, .012, d), DARK, .005, r, RUBBER)
    tilt = r @ spin('x', -.47)
    for z in np.linspace(-.5*d+.5*d/bars, .5*d-.5*d/bars, bars):
        art.box(c+r@[0., .018, z], (w-.004, .015, .73*d/bars),
                paint*.61, .002, tilt, FIXED)
    k = 3 if w > .74 else 2
    for x in np.linspace(-.483*w, .483*w, k):
        art.box(c+r@[x, .032, 0.], (.022, .024, d), paint*.86, .004, r)


def skirt(art, sign, centre, height, z0, z1, n, paint, *, wide=.061, strip=False, rake=0.):
    step = (z1-z0)/n
    x, y = centre
    for j in range(n):
        z = z0+step*(j+.5)
        period = .83+.083*sin(j*2.11)+.045*cos(j+sign)
        h = height*(1.-.017*cos(j*1.7))
        r = spin('z', sign*(rake+.006*sin(j)))
        c = np.array([sign*x, y, z])
        art.box(c, (wide, h, step-.013), paint*period, .014, r)
        if strip:
            art.box(c+r@[0., -.51*h, 0.], (.71*wide, .126, step-.033), BOOT, .013, r, RUBBER)
        for k in (-1, 1):
            pt = c+r@[sign*.52*wide, h*.33, k*.276*step]
            art.box(pt, (.027, .086, .061), paint*.85, .006, r)
            art.pin(pt, pt+r@[sign*.027, 0., 0.], .015, DULL, 6)
            grab(art, pt+r@[-sign*.79*wide, .155*h, 0.], (0., 0., .118), (0., .069, 0.), DULL)
        for k in (-1, 1):
            pt = c+r@[sign*wide*.47, -.315*h, k*.317*step]
            art.pin(pt, pt+r@[sign*.012, 0., 0.], .016, DULL, 6)


def ring(art, centre, radius, colour, height=.12):
    art.pin(np.asarray(centre)-[0., .036, 0.], np.asarray(centre)+[0., height, 0.],
            radius, colour, 56, FIXED)
