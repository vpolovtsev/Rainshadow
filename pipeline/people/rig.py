# [FICTIONAL] Presentation rig, movement and surface response use game values.
"""Bind landmarks in the artist's unscaled, Y-up, +Z-facing space, sole at Y=0."""
import os
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
ORIGINAL = ROOT / 'reference/people/original'
OUT = ROOT / 'assets/units/people'
WORK = Path(os.environ.get('RAINSHADOW_WORK', ROOT / '.work/Performers'))
SCALE = .915
ENGINE = np.diag([-1., 1., -1.])

# The two arm and leg chains keep their own pivots, including the toe roll.
PARENT = {}
BIND = {}


def joint(name, parent, *xyz):
    PARENT[name] = parent
    BIND[name] = np.array(xyz)


joint('Hips', None, 0, 1.008, -.050)
joint('Belt', 'Hips', 0, 1.110, -.050)
joint('Chest', 'Belt', 0, 1.312, -.040)
joint('Neck', 'Chest', 0, 1.610, -.038)
joint('Head', 'Neck', 0, 1.766, .001)
joint('Load', 'Chest', 0, 1.566, -.179)
for side, s in [('L', 1), ('R', -1)]:
    joint(side+'Arm', 'Chest', .216*s, 1.549, -.050)
    joint(side+'Elbow', side+'Arm', .433*s, 1.349, -.096)
    joint(side+'Hand', side+'Elbow', .616*s, 1.239, -.012)
    joint(side+'Hip', 'Hips', .115*s, 1.008, -.050)
    joint(side+'Knee', side+'Hip', .158*s, .552, -.038)
    joint(side+'Boot', side+'Knee', .180*s, .098, -.118)
    joint(side+'Toe', side+'Boot', .199*s, .041, .054)


def point(p):
    return (np.asarray(p) + [0, 0, .050]) * SCALE @ ENGINE


def smooth(x):
    x = np.clip(x, 0., 1.)
    return x*x*(3. - 2.*x)
