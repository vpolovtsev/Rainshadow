"""[FICTIONAL] Saw marks, growth bands and interrupted light fibres.
The shader bends this continuous field in 3D around the board and knots.
"""
from pathlib import Path
import numpy as np
from people.yarn import field, pack, smooth

OUT = Path(__file__).resolve().parents[1] / 'assets' / 'fieldwork' / 'sawn.bin'


def sawmill():
    rng = np.random.default_rng(370316)
    shape = (512, 1024)
    sy, sx = 147. / shape[0], 397. / shape[1]
    y, x = np.indices(shape, dtype='f')
    # Grain spacing changes through the cut. Work along the radius here.
    # The board space projection determines where the cut meets a ring.
    age = 36. * y / shape[0] + .237 * field(rng, shape, (18., 142.))
    age += .029 * field(rng, shape, (4., 39.))
    tone = field(rng, shape, (4., 104.))
    fine = field(rng, shape, (.26, 18.))
    pores = field(rng, shape, (.25, 3.7))
    phase = np.cos(np.pi * 2. * age + .117 * fine + .101 * pores)
    late = smooth(-.12, 1., phase + .115 * tone)
    # Debris missing from a fibre leaves a short split with a pale edge.
    split = smooth(1.01, 2.79, -.65 * fine - .819 * pores)
    lip = .5 * (np.roll(split, 1, 0) + np.roll(split, -1, 0))
    shake = field(rng, shape, (.24, .73))
    marks = field(rng, shape, (21., .51))
    cut = field(rng, shape, (4.9, .31))
    rough = .45 * marks + .38 * cut + .19 * shake
    value = (.542 + .057 * tone + .068 * fine - .128 * late + .046 * pores
             + .032 * shake - .248 * split + .152 * lip + .044 * rough)
    height = (.074 * late + .024 * fine + .018 * shake + .043 * pores
              - .158 * split + .045 * lip + .045 * rough)
    finish = .73 - .099 * late + .071 * shake + .062 * tone + .24 * split
    return pack(height, value, finish, sx, sy)


if __name__ == '__main__':
    data = sawmill()
    OUT.write_bytes(data.tobytes())
    print(data.shape, data.mean((0, 1)).round(2))
