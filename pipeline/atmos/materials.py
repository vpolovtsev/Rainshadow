"""Generate the linear (not albedo) particle and surface deposition atlases."""
# [FICTIONAL] Particle opacity, drift patterns and surface traces are visual game effects.
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = Path(__file__).resolve().parents[2] / 'code/atmos'
N = 256
RNG = np.random.default_rng(74123)
y, x = (np.mgrid[0:N, 0:N] + .5) / N * 2 - 1


def sat(a):
    return np.clip(a, 0, 1)


def ramp(a):
    z = sat(a)
    return z * z * (3 - 2 * z)


def noise(f, u=x, v=y):
    field = RNG.normal(size=(f, f))
    return map_coordinates(field, [v * f / 2, u * f / 2], order=3, mode='grid-wrap')


def fbm(freq, levels, power, u=x, v=y):
    return sum(noise(freq << i, u, v) * power ** i for i in range(levels))


def cloud():
    # Displace a coarse network of lobes with successively smaller vortices.
    u = x + .065 * fbm(3, 5, .55)
    v = y + .065 * fbm(3, 5, .55)
    d = np.hypot(u, v)
    grain = fbm(6, 6, .68, u, v)
    body = .91 - d + .125 * grain
    shape = sat(body * 1.35) * ramp((.96 - np.hypot(x, y)) * 4)
    density = gaussian_filter(shape, .7)
    slope_y, slope_x = np.gradient(gaussian_filter(density, 3.0))
    return density, .5 - 6 * slope_x, .5 - 6 * slope_y


def powder(kind):
    # Stamped film: broad compression, broken edge and occasional intact grains.
    n = fbm(5, 6, .74)
    u = x + n * .024
    v = y + .02 * fbm(8, 4, .55)
    fleck = noise(212)
    edge = ramp((.965 - np.maximum(abs(x), abs(y))) * 32)
    embers = np.zeros_like(u)
    if kind == 0:
        # Cross bars; four impressions span one deposited contact interval.
        band = np.abs(((v + .068 * abs(u)) * 2 + .5) % 1 - .5)
        lugs = ramp((.34 - band) * 20) * (.55 + .45 * ramp((abs(u) - .08) * 18))
        body = ramp((.91 - abs(u)) * 14) * (.44 + .53 * lugs)
        body += .18 * ramp((.12 - abs(abs(u) - .79)) * 14)
    elif kind == 1:
        strip = ramp((.92 - abs(u)) * 12)
        cuts = np.abs((v * 5 + .65 * abs(u)) % 1 - .5)
        side = ramp((abs(u) - .52) * 10)
        body = strip * (.5 + .5 * ramp((cuts - .18) * 8))
        body *= 1 - .32 * ramp((.13 - abs(abs(u) - .34)) * 20) + .15 * side
    elif kind == 2:
        toe = np.hypot((u + .09 * v) * 1.23, (v + .32) * 1.67)
        heel = (abs(u * 1.52) ** 3 + abs((v - .57) * 3.23) ** 3) ** (1 / 3)
        sole = ramp((1.01 - np.minimum(toe, heel)) * 13)
        ribs = np.abs((v * 6 - .43 * abs(u)) % 1 - .5)
        body = sole * (.42 + .58 * ramp((ribs - .12) * 15))
    else:
        dist = np.hypot(u, v)
        spokes = .6 + .35 * np.sin(31 * np.arctan2(v, u) + n * .8)
        radius = dist + .092 * n
        body = ramp((.94 - radius) * 1.85) * (.78 + spokes * .22)
        embers = ramp((.085 - abs(radius - .37)) * 13) * ramp((fleck - .64) * 2)
        embers += .22 * ramp((.57 - radius) * 2.1) * sat(n + .2)
        edge *= ramp((1 - dist) * 4)
    return edge * body * sat(.84 + .125 * n + .13 * fleck), sat(.53 + fleck * .35), edge * embers


def save(name, tiles):
    parts = [sat(np.dstack(t)) for t in tiles]
    sheet = np.vstack([np.hstack(parts[0:2]), np.hstack(parts[2:])])
    Image.fromarray(np.rint(sheet * 255).astype('uint8')).save(OUT / name)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    save('density.png', [cloud() for _ in range(4)])
    save('marks.png', [powder(i) for i in range(4)])
