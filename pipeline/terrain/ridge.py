"""Shape the distant escarpments from the same catchment as the near woods.

Run python -B pipeline/terrain/ridge.py after valley.py. The only required
input is already in the repository. No field grid or playable height changes.
"""
# [FICTIONAL] Erosion, wind and drainage are art direction for the horizon.
from pathlib import Path
import struct
import zlib

import cv2
import numpy as np

BASE = Path(__file__).resolve().parents[2] / 'assets' / 'terrain'
N = 2048
PITCH = 12000. / N
cv2.setNumThreads(3)


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(field, sigma):
    return cv2.GaussianBlur(field, (0, 0), sigma)


def sample(field, s, t):
    return cv2.remap(field, s, t, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)


def tree_roots(height, x, z):
    # Same four logarithmic strips, 564 cells across and 300 radially.
    # Reconstruct both triangles of the actual draped mesh. Trunks planted
    # in the source survey instead would float above the coarser geometry.
    w = np.maximum(np.abs(x), np.abs(z))
    east = np.abs(x) > np.abs(z)
    side = np.where(east, z * np.sign(x), -x * np.sign(z))
    i = np.floor((1 + side / w) * 282).clip(0, 563)
    j = np.floor((np.sqrt(.37 ** 2 + 2.52 * (w - 887) / 4860) - .37) * (300 / 1.26))

    def ring(k):
        t = k / 300
        return 887 + 4860 * t * (.37 + .63 * t)

    def corner(k, radial):
        u = (k / 282 - 1) * radial
        p = np.where(east, np.sign(x) * radial, -np.sign(z) * u)
        q = np.where(east, np.sign(x) * u, np.sign(z) * radial)
        return sample(height, p / PITCH + 1023.5, q / PITCH + 1023.5).ravel()

    start, end = ring(j), ring(j + 1)
    a, b = corner(i, start), corner(i + 1, start)
    c, d = corner(i, end), corner(i + 1, end)
    q = (w - start) / (end - start)
    offset = (side - (i / 282 - 1) * w) * 282
    split = (1 - q) * start
    return ((1 - q) * a + q * c + (b - a) * np.minimum(split, offset) / start
            + (d - c) * np.maximum(0., offset - split) / end)


def stands(height, ledges, lee):
    rng = np.random.default_rng(39772)
    region = cv2.resize(rng.standard_normal((69, 69), dtype='f4'), (N, N), interpolation=cv2.INTER_CUBIC)
    pocket = cv2.resize(rng.standard_normal((358, 358), dtype='f4'), (N, N), interpolation=cv2.INTER_CUBIC)
    clearing = smooth(-.8, .91, region + .661 * pocket)
    cover = np.clip(.27 + .54 * clearing + .32 * lee - .61 * ledges, .0, 1.)
    cover *= 1 - smooth(313., 783., height - 87. * region)
    # Reuse one stream of transform rows in all five climates. Its axes
    # follow the source survey and the player turns each tile with north.
    deck = bytearray()
    trees = 0
    for j in range(-5, 5):
        for i in range(-5, 5):
            n = 20760
            x, z = rng.random((2, n), dtype='f4')
            x = (x + i) * 1010.
            z = (z + j) * 1010.
            w = np.maximum(np.abs(x), np.abs(z))
            density = sample(cover, x / PITCH + 1023.5, z / PITCH + 1023.5).ravel()
            strength = smooth(1390., 1580., w) * (1 - .84 * smooth(1940., 5050., w))
            take = rng.random(n) < density * strength
            x, z, density = x[take], z[take], density[take]
            count = len(x)
            deck.extend(struct.pack('<I', count))
            if not count:
                continue
            y = tree_roots(height, x, z)
            age = rng.random(count)
            scale = (8.6 + 11.48 * age + 5.71 * density) * rng.uniform(.76, 1.11, count)
            m = np.zeros((count, 16), dtype='<f4')
            m[:, 0] = m[:, 5] = m[:, 10] = 1.
            m[:, 3], m[:, 7], m[:, 11] = x, y, z
            m[:, 12] = scale * rng.uniform(.259, .473, count)
            m[:, 13] = scale
            m[:, 14] = density
            m[:, 15] = rng.random(count)
            deck.extend(m.tobytes())
            trees += count
    with (BASE / 'uplands.bin').open('wb') as f:
        f.write(struct.pack('<I', len(deck)))
        f.write(zlib.compress(deck, 7))
    print('Upland trees', trees, 'tiles', 100)


def make():
    raw = np.fromfile(BASE / 'catchment.bin', 'u1').reshape(N, N, 4)
    floor = np.maximum(-8., (raw[:, :, 0].astype('f4') * 256 + raw[:, :, 1]) / 48. - 197.)
    z, x = np.indices(floor.shape, dtype='f4')
    rng = np.random.default_rng(90147)

    def layer(freq):
        values = rng.standard_normal((freq, freq), dtype='f4')
        return cv2.resize(values, (N, N), interpolation=cv2.INTER_CUBIC)

    # A few metres of displacement bend the bedding round the old spurs.
    # The fine pieces taper along the local fall line. Combine samples
    # upstream and downstream to keep the rock faces directional.
    dx = 1.72 * layer(128) + .73 * layer(412) + .287 * layer(1014)
    dz = 1.44 * layer(117) + .92 * layer(392) + .327 * layer(1003)
    base = sample(floor, x + dx, z + dz)
    band = blur(base, 3.67)
    gz, gx = np.gradient(band, PITCH)
    steep = np.hypot(gx, gz)
    ux = gx / np.maximum(.054, steep)
    uz = gz / np.maximum(.054, steep)

    grit = layer(1443)
    ledge = layer(649)
    drops = layer(372)
    comb = (grit + .86 * ledge + .48 * drops)
    for distance, weight in [(1.1, .76), (2.6, .49), (4.3, .27), (7.1, .2)]:
        for s in [-distance, distance]:
            comb += weight * sample(grit + .92 * ledge, x + s * ux, z + s * uz)
    comb /= 3.96
    joint = np.sin(band * .31 + x * .228 - z * .18 + layer(105) + .75 * drops)
    strata = np.maximum(joint, -.33) * 1.67 + .66 * comb
    ridge = band - blur(band, 14.)
    crown = smooth(-14., 53., ridge)
    rock = smooth(.094, .74, steep + .096 * drops + .106 * crown)
    height = base + .24 * (base - band) + .108 * ridge
    height += rock * (.77 * strata + 2.61 * comb + 1.24 * ledge + .84 * grit)
    height += (1. - rock) * (.95 * comb + .596 * grit)

    # Gather runoff step by step along the steepest descent.
    # Broader channels gather more snow. Their steeper flanks shed it.
    land = blur(height, 1.18)
    lowest = land.copy()
    direction = np.zeros_like(land, dtype='i4')
    for dy, du in ((1, 0), (0, 1), (-1, 0), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
        neighbor = sample(land, x + du, z + dy)
        if dy * du:
            neighbor = land + .707 * (neighbor - land)
        take = neighbor < lowest
        direction[take] = dy * N + du
        lowest[take] = neighbor[take]
    route = direction.ravel() + np.arange(N * N, dtype='i4')
    good = np.where((route >= 0) & (route < N * N) & (direction.ravel() != 0))[0]
    source = np.ones(N * N, dtype='f4')
    flux = source.copy()
    for _ in range(25):
        downhill = np.zeros_like(flux)
        np.add.at(downhill, route[good], flux[good])
        flux = source + .918 * downhill
    deposits = blur(np.log1p(flux.reshape(N, N)) * .249, .61)
    height -= 3.47 * rock * deposits
    # Preserve every near foot, including the buried roots in the overlap.
    extent = np.maximum(abs(x - (N - 1) / 2), abs(z - (N - 1) / 2)) * PITCH
    height = floor + (height - floor) * smooth(1540., 1825., extent)
    pocket = height - blur(height, 2.1)
    lee = np.clip(.48 - pocket * .076 - .027 * ridge + .35 * (deposits - .35), .0, 1.)
    ledges = np.clip(.21 + .51 * rock + .127 * strata + .112 * grit - .31 * deposits + .19 * crown, .0, 1.)
    packed = np.clip(np.rint((height + 197.) * 48.), 0, 65535).astype('u2')
    data = np.dstack((packed >> 8, packed & 255, np.rint(ledges * 255), np.rint(lee * 255))).astype('u1')
    assert np.max(np.abs(floor[extent < 1530] - height[extent < 1530])) < .001
    assert np.isfinite(height).all()
    data.tofile(BASE / 'spurs.bin')
    stands(np.maximum(height, -8.), ledges, lee)
    print('Valley', data.shape, 'rise', float(height.min()), float(height.max()), 'mean lee', float(lee.mean()))


if __name__ == '__main__':
    make()
