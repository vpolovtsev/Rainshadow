# [FICTIONAL] Presentation rig, movement and surface response use game values.
"""Offline exterior art. Blender 4.5 -b -t 4 --factory-startup -P airframes.py.

Run surface.py first. glTF right-handed Y up; fixed body, camera and moving silhouettes
are separate islands. All forms are decorative inventions for the field guide.
"""
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np
from studio import Mesh, WHITE, UP, RIGHT, export, fair_sections
from coachwork import hood, wrap, cuffs
from details import (DOWN, INK, RUBBER, CARBON, CAST, STEEL, CERAMIC, PAINT, TRIM, SIDES,
                     fastener, lens, camera, seam, rotor, prop, straps, light)


def carriage(b, f):
    # From the front: a long beak, a red dome, an exposed platform, a stepped roof.
    if f == 0:
        b.loft((0, 0, 0), [(-193, 29, 18, 16), (-146, 53, 41, 7), (-50, 69, 59),
               (86, 67, 54, -5), (147, 47, 42, -9)], CARBON, 9, .51, 28, cap=(WHITE, 14))
        hood(b, f, [(-209, 16, 7, 25), (-189, 44, 19, 31), (-125, 64, 37, 41),
                    (-17, 74, 47, 50), (51, 72, 42, 47), (115, 61, 31, 37), (147, 45, 16, 29)],
             .67, 36, (CAST, 8))
        for s in SIDES:
            b.tube([(s*29, 54, -148), (s*46, 81, -72), (s*48, 87, 0), (s*45, 78, 72),
                    (s*36, 47, 122)], 3.5, CAST, 11)
            b.pad((s*69, 42, -13), (84, 33, 13), RUBBER, 8, RIGHT, (WHITE, 14), power=.46)
            for z in (-43, 17):
                fastener(b, (s*75, 43, z), 4.5, (s, 0, 0))
            seam(b, (s*57, 21, -123), (s*70, 25, -44), 4.5, TRIM[f], 8)
            b.rod((s*17, 13, -188), (s*17, 13, -201), 8, RUBBER, 13, steps=12)
    elif f == 1:
        b.loft((0, 0, 0), [(-149, 38, 25, -4), (-115, 72, 47), (-32, 88, 61, 2),
               (63, 88, 56), (123, 69, 40), (144, 44, 24)], CERAMIC, 8, .74, 32)
        hood(b, f, [(-157, 29, 12, 18), (-114, 74, 31, 31), (-50, 91, 47, 42),
                    (18, 92, 52, 45), (68, 84, 44, 40), (112, 67, 32, 31), (140, 43, 15, 19)],
             .91, 36, (CAST, 8))
        b.pad((0, 6, -147), (72, 33, 17), RUBBER, 10, cap=(WHITE, 14), power=.66)
        b.pad((0, 90, 9), (60, 16, 85), CAST, 11, power=.7)
        b.pad((0, 96, 9), (52, 7, 73), RUBBER, 10, power=.69)
        for z in (-8, 3, 14):
            seam(b, (-11, 99, z), (11, 99, z), 2.4, PAINT[1], 8)
    elif f == 2:
        for y, width in ((-37, 153), (31, 178)):
            b.pad((0, y, 0), (width, 13, 292), CARBON, 9, power=.31)
        b.pad((0, -2, 5), (120, 71, 261), RUBBER, 8, cap=(WHITE, 14))
        b.pad((0, 16, -126), (119, 56, 61), PAINT[f], 8, cap=(WHITE, 14), power=.46)
        straps(b, (0, 70, 23), 116, 68, 218, '7d8871', (-51, 55), 22)
        wrap(b, f, (0, 70, 23), 116, 68, 218)
        hood(b, f, [(-172, 35, 7, 25), (-151, 57, 18, 32), (-126, 64, 22, 32),
                    (-97, 59, 14, 35), (-74, 48, 9, 31)], .49, 28)
        for s in SIDES:
            for z in (-106, 14, 116):
                b.rod((s*71, -35, z), (s*71, 37, z), 7, CAST, 13)
                fastener(b, (s*71, 39, z), 7)
            b.tube([(s*70, 36, -117), (s*70, 66, -110), (s*70, 74, -98),
                    (s*70, 74, 111), (s*70, 65, 121), (s*70, 34, 128)], 5., CAST, 11)
            b.tube([(s*46, 4, -82), (s*77, 0, -76), (s*88, -6, -64), (s*91, -11, -18),
                    (s*86, -12, -3), (s*47, -4, 15)], 4., '9d633a', 10)
    else:
        b.loft((0, 0, 0), [(-161, 47, 22, 1), (-118, 72, 53), (-49, 78, 58),
               (31, 71, 51), (157, 51, 43, 4), (197, 35, 29, 7)], RUBBER, 8, .42, 32,
               cap=(WHITE, 14))
        hood(b, f, [(-178, 38, 11, 29), (-153, 59, 23, 31), (-118, 79, 39, 39),
                    (-49, 81, 44, 43), (4, 71, 32, 35), (28, 64, 16, 27)], .43, 32)
        b.pad((0, 51, 102), (103, 43, 180), TRIM[f], 8, cap=(WHITE, 14))
        for z in (45, 115):
            b.pad((0, 49, z), (110, 56, 19), INK, 15)
        for s in SIDES:
            b.pad((s*78, 34, -75), (79, 26, 14), CARBON, 10, RIGHT, (WHITE, 14))
            b.pad((s*49, 53, 80), (38, 20, 13), RUBBER, 10, RIGHT, (WHITE, 14))
            fastener(b, (s*49, 54, 153), 6., (s, 0, 0))
    b.pad((0, -42, -39), (100, 29, 175), INK, 10, power=.58)
    for s in SIDES:
        seam(b, (s*29, -52, -116), (s*29, -52, 53), 6., CAST, 11)
    return camera(b, f, (0, (-137, -130, -121, -147)[f], (-76, -56, -106, -90)[f]),
                  (34, 38, 35, 40)[f], -45)


def outrigger(b, s, d, x, y, z):
    # H-shaped open rails and a down-swept toe, echoing the cinema photograph.
    if d < 0:
        b.rod((s*56, 0, 0), (s*243, y-16, 0), 21, CARBON, 9, end=13)
        b.rod((s*46, -43, 0), (s*243, y-36, 0), 8, CAST, 11, end=5)
        b.rod((s*48, 7, -50), (s*243, y-19, -33), 9, CARBON, 9)
        b.pad((s*243, y-24, 0), (51, 54, 84), PAINT[0], 8)
        fastener(b, (s*269, y-21, 0), 13, (s, 0, 0))
        b.tube([(s*49, 7, -45), (s*85, 11, -62), (s*116, 17, -60),
                (s*211, y-27, -44), (s*242, y-19, -59)], 4., RUBBER)
    a = np.array((s*243, y-18, 0))
    c = np.array((x, y-18, z))
    b.rod(a, c, 16, CARBON, 9, end=12, steps=16)
    for start, end, r, color in ((.15, .22, 17, RUBBER), (.68, .75, 14, TRIM[0]),
                                 (.77, .79, 14, TRIM[0]), (.86, .98, 16, CAST)):
        b.rod(a+(c-a)*start, a+(c-a)*end, r, color)
    b.loft((x, y-25, z), [(0, 17, 15), (53, 13, 18, -d*4), (148, 8, 16, -d*29),
           (158, 7, 12, -d*32)], RUBBER, 9, .44, 12, DOWN)
    b.pad((x, y-183, z-d*32), (17, 12, 39), INK, 10)


def crossarm(b, f, s, d, x, y, z):
    a = np.array((s*(61 if f != 2 else 70), 0, d*(79 if f != 3 else 52)))
    c = np.array((x, y-18, z))
    delta = c-a
    length = np.linalg.norm(delta)
    if f == 1:
        # Arched, unbroken ivory shoulders and short red end collars.
        b.loft(a, [(0, 46, 31), (.14*length, 38, 26, 6), (.4*length, 27, 17, 14),
               (.77*length, 17, 14, 8), (.92*length, 20, 16, 3), (length, 21, 17)],
               CERAMIC, 8, .68, 20, delta)
        b.loft(a, [(.79*length, 19, 15, 8), (.86*length, 20, 16, 6)], PAINT[f], 8, .68, 20, delta)
        b.loft(a, [(.88*length, 21, 17, 5), (.90*length, 21, 17, 4)], INK, 8, .68, 20, delta)
        b.rod((x, y-19, z), (x, y-54, z), 17., RUBBER, 10, end=10.)
        b.tube([(s*55, -27, d*71), (s*87, -59, d*108), (s*118, -128, d*139),
                (s*113, -175, d*140), (s*103, -192, d*138)], 11., CERAMIC, 8, 12)
        if d < 0:
            b.tube([(s*104, -178, -177), (s*104, -193, -158), (s*104, -193, 158),
                    (s*104, -179, 175)], 10., CARBON, 9, 12)
    else:
        b.pad(a, (55, 56, 61), PAINT[f] if f == 2 else CAST, 8)
        fastener(b, a+(0, 29, 0), 9.)
        b.rod(a, c, 17, CARBON, 9, end=12, steps=16)
        b.rod(a+(0, -29, -d*36), c+(0, -5, 0), 8, CAST, 9, end=6)
        b.tube([a+(0, -24, 0), a+.22*delta+(0, -23, 0), a+.54*delta+(0, -15, 0),
                a+.74*delta+(0, -21, 0), c+(0, -6, 0)], 4.2, PAINT[f], 10)
        for t in (.16, .61, .86):
            b.rod(a+delta*t, a+delta*(t+.06), 19.-t*3., TRIM[f] if t == .61 else CAST,
                  11 if t != .61 else 8, steps=16)
        if f == 2:
            b.tube([c, c+(s*4, -43, 0), c+(s*16, -133, -d*26),
                    c+(s*18, -146, -d*22), c+(s*18, -145, d*2)], 8., CARBON, 9)
            b.pad(c+(s*18, -148, -d*8), (23, 12, 47), INK, 10)
        else:
            b.rod((s*56, -37, d*82), (s*172, -211, d*161), 11., CARBON, 9, end=9.)
            seam(b, (s*51, -29, d*21), (s*166, -205, d*159), 6., CAST, 11)
            b.pad((s*171, -212, d*162), (31, 32, 40), RUBBER, 10)
            if d < 0:
                b.tube([(s*172, -191, -224), (s*172, -211, -202), (s*172, -219, -177),
                        (s*172, -219, 184), (s*172, -211, 203)], 9., CARBON, 9, 12)


def kite(f):
    b = Mesh('Body', (0, 0, 0))
    meshes = [b, carriage(b, f)]
    for s in SIDES:
        for d in SIDES:
            x = s*((257, 216, 309, 289)[f] if d < 0 else (257, 229, 282, 197)[f])
            z = d*(247, 228, 197, 267)[f]
            y = (61, 39, 17, 82)[f]
            if f == 0:
                outrigger(b, s, d, x, y, z)
            else:
                crossarm(b, f, s, d, x, y, z)
            meshes.append(rotor(b, f, len(meshes)-2, (x, y, z), (194, 175, 179, 187)[f]))
    return meshes


# Span, half chord, depth, rise and sweep. Distinct tip silhouettes instead of scaled copies.
WINGS = (
    [(43, 146, 40, 0, 22), (119, 137, 32, 2, 12), (349, 112, 23, 6, -58),
     (680, 82, 14, 17, -134), (747, 74, 10, 23, -146), (773, 71, 8, 32, -153),
     (786, 65, 7, 53, -160), (803, 55, 6, 129, -182), (805, 52, 5, 134, -185)],
    [(37, 207, 46, 0, -8), (114, 201, 37, 0, -29), (195, 180, 31, 1, -71),
     (363, 158, 23, 7, -153), (515, 128, 18, 14, -215), (609, 95, 12, 20, -247),
     (660, 72, 9, 27, -258), (688, 40, 6, 37, -264), (697, 15, 4, 39, -268)],
    [(41, 139, 43, -4, 27), (130, 123, 33, 2, 15), (291, 108, 27, 14, -5),
     (561, 96, 19, 25, -23), (685, 90, 15, 34, -39), (737, 83, 12, 38, -49),
     (764, 63, 7, 49, -61), (769, 53, 6, 55, -68)],
    [(44, 170, 43, -4, 18), (112, 150, 33, -1, -1), (241, 123, 27, 32, -63),
     (368, 111, 25, 39, -110), (546, 94, 17, 23, -148), (689, 80, 13, 11, -183),
     (748, 68, 9, 16, -209), (798, 51, 7, 53, -235), (841, 29, 5, 122, -263),
     (844, 18, 4, 132, -267)],
)


def wing_skin(b, f, s):
    rows = WINGS[f]
    tip = (CERAMIC, PAINT[1], TRIM[2], PAINT[3])[f]
    b.loft((0, 0, 0), rows, WHITE, f+4, .98, 48, RIGHT, (tip, 8), wing=True, mirror=s < 0)
    cuffs(b, f, s, rows)
    # Raised joint film follows the cross section and catches the grazing light.
    a = np.array(rows[1], float)
    delta = np.array(rows[2])-a
    for t, width, color in ((0., 6., INK), (.09, 14., tip)):
        start = a+delta*t
        end = start+delta*(width/delta[0])
        lip = [(span, w+2., h+1.7, rise, sweep) for span, w, h, rise, sweep in (start, end)]
        b.loft((0, 0, 0), lip, color, 8, .98, 48, RIGHT, wing=True, mirror=s < 0)
    station = rows[-3]
    light(b, (s*station[0], station[3]+.08*station[2], -station[4]-station[1]+5), 9, True)
    if f == 1:
        b.loft((s*312, 17, 229), [(0, 9, 55), (22, 7, 43, 10), (64, 4, 20, 42),
               (69, 3, 16, 51)], CARBON, 9, .74, 20, UP, cap=(CERAMIC, 8))
    if f == 2:
        b.loft((s*596, 23, 41), [(0, 14, 99), (23, 10, 85, 9), (41, 8, 63, 12),
               (113, 6, 42, 48), (129, 5, 33, 56)], PAINT[2], 8, .75, 24, UP)
        b.loft((s*596, 23, 41), [(111, 7, 44, 47), (126, 6, 37, 55), (130, 5, 34, 56)],
               TRIM[2], 8, .75, 24, UP)
    if f == 3:
        seam(b, (s*110, 28, -45), (s*245, 54, 9), 4.5, PAINT[f], 8)


def tern(f):
    b = Mesh('Body', (0, 0, 0))
    w = (96, 116, 87, 102)[f]
    nose = (-222, -214, -271, -228)[f]
    y = (-7, 1, -14, -29)[f]
    power = (.85, .66, .39, .73)[f]
    aft = (166, 232, 154, 201)[f]
    pod = fair_sections([(nose+16, 53, 48, y), (nose+42, w*.79, 55, y*.55), (-103, w, 66, 2),
                         (-36, w, 66, 7), (36, w*.95, 61, 8), (aft-31, w*.48, 31, 2), (aft, 33, 23, 0)])
    b.loft((0, -7, 0), pod, (CERAMIC, RUBBER, PAINT[f], CAST)[f], 8, power, 36)
    rise = (42, 58, 30, 41)[f]
    hood(b, f, [(nose+9, 39, 14, y+22), (nose+53, w*.8, 29, 27),
                (-98, w*.98, rise, 39), (-34, w*.99, rise, 46), (39, w*.91, 29, 36),
                (aft-62, w*.53, 14, 28), (aft-28, 34, 11, 18)], power, 36, (INK, 8))
    b.loft((0, y-7, nose), [(-29, 39, 38), (-18, 48, 45), (6, 56, 49), (19, 57, 50)],
           RUBBER, 8, .96, 36)
    lens(b, (0, y-7, nose-30), (31, 37, 34, 31)[f], rim=STEEL)
    b.pad((0, -63, -84), (96, 22, 114), INK, 10, power=.58)
    lens(b, (0, -74, -82), 32., DOWN)
    for s in SIDES:
        wing_skin(b, f, s)
        b.pad((s*(w-2), -11, -102), (68, 29, 14), CAST, 8, RIGHT, (WHITE, 14))
        b.tube([(s*42, -43, nose+37), (s*47, -58, -110), (s*46, -59, -42),
                (s*31, -27, aft-54)], 6., RUBBER)
        if f == 2:
            b.tube([(s*52, 38, -155), (s*55, 80, -103), (s*55, 80, -17),
                    (s*52, 48, 44)], 5., CARBON, 9)
    if f == 3:
        b.pad((0, 78, -52), (98, 39, 139), INK, 13, power=.52, cap=(WHITE, 14))
        for dz in (-81, -22):
            b.pad((0, 75, dz), (103, 53, 15), TRIM[f], 15)
    b.rod((0, -7, aft-22), (0, -7, aft+39), 27, CARBON, 13, end=18, steps=24)
    b.rod((0, -7, aft+10), (0, -7, aft+18), 24, STEEL, 11, steps=24)
    b.rod((0, -7, aft+35), (0, -7, aft+60), 15, INK, 11, end=8, steps=20)
    return [b, prop((0, -7, aft+44), 0, 129, rear=True)]


def race_deck(b, f):
    if f == 0:
        # Open sandwich with a slate-blue canvas cover and an ochre wrap.
        b.pad((0, 0, -3), (58, 25, 121), RUBBER, 8, cap=(WHITE, 14))
        for y in (-17, 18):
            b.pad((0, y, -4), (76, 6, 158), CARBON, 9, power=.3)
        straps(b, (0, 37, 6), 53, 34, 115, '526976', (-27, 26), 14)
        wrap(b, f, (0, 37, 6), 53, 34, 115)
        b.pad((0, 39, -42), (55, 30, 9), TRIM[f], 15, power=.32)
        for s in SIDES:
            for z in (-65, -8, 56):
                b.rod((s*32, -17, z), (s*32, 19, z), 4.6, TRIM[f], 11, steps=10)
                fastener(b, (s*32, 21.5, z), 4.7)
            b.tube([(s*23, 4, 33), (s*37, 0, 47), (s*40, 4, 76),
                    (s*29, 15, 90), (s*19, 27, 80), (s*15, 31, 60)], 2.6, 'bf5e32', 10)
    elif f == 1:
        # Low dome inside a continuous four-ring bumper.
        b.loft((0, 0, 0), [(-89, 32, 9, 5), (-65, 46, 18), (-17, 52, 24, -4),
               (43, 47, 23, -3), (78, 32, 14), (91, 15, 8)], CARBON, 9, .61, 24)
        hood(b, f, [(-93, 29, 6, 10), (-59, 47, 15, 17), (-9, 53, 24, 20),
                    (35, 47, 21, 17), (65, 35, 17, 14), (88, 14, 6, 6)], .78, 32)
    elif f == 2:
        # Narrow, raised back with pale side blades and a pair of upswept fins.
        b.loft((0, 0, 0), [(-113, 26, 7, 10), (-77, 38, 17, 5), (-36, 36, 26),
               (77, 30, 22), (113, 20, 12, 9)], CARBON, 9, .37, 24, cap=(WHITE, 14))
        hood(b, f, [(-121, 17, 4, 16), (-94, 36, 7, 19), (-54, 40, 16, 23),
                    (27, 34, 21, 28), (80, 23, 11, 27), (98, 15, 5, 17)], .48, 32)
        for s in SIDES:
            b.loft((s*24, 5, 76), [(0, 6, 35), (28, 4, 23, 14), (57, 3, 9, 41)], TRIM[f], 8, .56, 16, UP)
            b.tube([(s*27, -4, -69), (s*44, 2, -40), (s*43, 9, -4), (s*30, 13, 59)],
                   4., TRIM[f], 8)
    else:
        # An amber padded box hanging between long dark rails.
        b.pad((0, 1, 0), (78, 39, 124), INK, 8, cap=(WHITE, 14))
        straps(b, (0, 32, 9), 78, 32, 142, 'a98954', (-39, 27), 16)
        wrap(b, f, (0, 32, 9), 78, 32, 142)
        for s in SIDES:
            b.pad((s*41, 2, 1), (13, 31, 182), TRIM[f], 8)
            for z in (-67, 68):
                fastener(b, (s*41, 18.4, z), 5.)
            b.tube([(s*28, -5, 46), (s*42, -16, 69), (s*41, -13, 93),
                    (s*33, 1, 102), (s*24, 20, 91), (s*18, 26, 73)], 3.8, PAINT[f], 10)
    z = (-76, -80, -92, -72)[f]
    b.pad((0, 10, z), (56, 13, 35), CARBON, 9)
    for s in SIDES:
        b.pad((s*25, -5, z), (6, 36, 31), PAINT[f], 8, power=.61)
        fastener(b, (s*28.5, -8, z), 4., (s, 0, 0))
    return camera(b, f, (0, -12, z-7), 14.7, 12, compact=True)


def bumper(b, f, center, s, d, r):
    x, y, z = center
    if f == 1:
        # Continuous shallow duct with a contrasting moulded lip.
        profile = [(-15, r-2), (-13, r), (9, r), (12, r-1), (12, r-4), (10, r-6),
                   (-12, r-6), (-15, r-4), (-15, r-2)]
        b.loft(center, [(h, rad, rad) for h, rad in profile], RUBBER, 8, axis=UP, steps=48, open_ends=True)
        b.loft(center, [(8, r+.3, r+.3), (11, r+.3, r+.3), (13, r-1, r-1), (13, r-5, r-5)],
               PAINT[f] if d < 0 else CAST, 8, axis=UP, steps=48, open_ends=True)
        for dx, dz in ((.92, -.39), (.24, .97)):
            seam(b, (x, y-8, z), (x+s*dx*(r-2), y-8, z+d*dz*(r-2)), 3.5, CARBON, 9)
        # Dark scuff pads and metal trim interrupt the uniform flash around each ring.
        for angle in (-.7, .82):
            arc = np.linspace(angle-.12, angle+.12, 5)
            b.tube([(x+s*(r-2)*np.cos(t), y+10., z+d*(r-2)*np.sin(t)) for t in arc],
                   4., INK, 10)
            fastener(b, (x+s*(r-2)*np.cos(angle), y+14., z+d*(r-2)*np.sin(angle)), 3.)
    if f == 3:
        angles = np.linspace(-1.18, 1.18, 25)
        points = [(x+s*r*np.cos(t), y-1., z+r*np.sin(t)) for t in angles]
        b.tube(points, 3.3, TRIM[f], 8)
        for end in (points[0], points[-1]):
            seam(b, (x, y-6, z), end, 2.5, CARBON, 9)
        b.tube(points[10:15], 4.3, PAINT[f], 8)


def swift(f):
    b = Mesh('Body', (0, 0, 0))
    meshes = [b, race_deck(b, f)]
    for s in SIDES:
        for d in SIDES:
            span = (135, 125, 171, 152)[f] if d < 0 else (132, 125, 105, 152)[f]
            x = s*span
            z = d*(122, 118, 143, 106)[f]
            y = (0, -2, 11 if d < 0 else -2, 5)[f]
            a = np.array((s*(26, 30, 23, 39)[f], (-13, -4, 1, -1)[f], d*(39, 38, 61, 69)[f]))
            c = np.array((x, y-9, z))
            delta = c-a
            length = np.linalg.norm(delta)
            h = (4.7, 7., 8.5, 6.)[f]
            b.loft(a, [(0, 16, h+1), (length*.15, 14, h), (length*.75, 9, h),
                   (length*.92, 11, h), (length, 12, h)],
                   TRIM[f] if f == 2 and d < 0 else CARBON, 8 if f == 2 else 9, .34, 16, delta)
            # Offset, relaxed loops above the flat spars. Paired ties hide both ends of the sleeve.
            for k, color in ((-1, RUBBER), (1, PAINT[f])):
                offset = np.array((0, h+1., 3*k))
                b.tube([a+(0, 3, 0), a+delta*.14+offset+(0, 6, 0), a+delta*.33+offset,
                        a+delta*.65+offset, a+delta*.81+offset+(0, 1, 0), c], 2.1, color, 10, 6)
            for t in (.3, .65):
                b.loft(a+delta*t, [(0, 14.8-4*t, h+4.), (7., 14.6-4*t, h+4.)],
                       TRIM[f] if t == .3 else INK, 15, .39, 12, delta)
            if f == 2 and d < 0:
                b.loft((x, y-11, z), [(0, 9, 10), (14, 6, 8), (52, 4, 6, 14, s*11)],
                       PAINT[f], 8, .44, 12, DOWN)
                b.pad((x+s*11, y-64, z+14), (11, 5, 16), INK, 10)
            else:
                b.rod((x, y-13, z), (x, y-24, z), 9., INK, 10, end=7.)
            radius = (102, 93, 94, 91)[f]
            meshes.append(rotor(b, f, len(meshes)-2, (x, y, z), radius, compact=True))
            if f in (1, 3):
                bumper(b, f, (x, y-4, z), s, d, radius+12)
    return meshes


if __name__ == '__main__':
    for family in (kite, tern, swift):
        for faction in range(4):
            export(f'{family.__name__}_{faction}', family(faction))
