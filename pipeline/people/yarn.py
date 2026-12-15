"""Compile [FICTIONAL] fabric and glove surface channels for the player.

python -B pipeline/people/yarn.py
Only generated scalar fields go into the raw arrays. The reference photographs
are visual guides. No pixels or sampling tables come from the photographs.
"""
import argparse
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parents[2] / 'assets' / 'units' / 'people'


def smooth(lo, hi, x):
    v = np.clip((x - lo) / (hi - lo), 0., 1.)
    return v * v * (3. - 2. * v)


def field(rng, shape, sigma):
    f = gaussian_filter(rng.standard_normal(shape, dtype='f'), sigma, mode='wrap')
    return (f - f.mean()) / max(.00001, f.std())


def pack(height, value, finish, scale_x, scale_y):
    # The first two channels are signed height slopes in pattern space.
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * (.5 / scale_x)
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * (.5 / scale_y)
    data = np.stack([.5 - .5 * dx, .5 - .5 * dy, value, finish], axis=2)
    return np.rint(255. * np.clip(data, 0., 1.)).astype(np.uint8)


def cotton(rng):
    # 2/2 twill. Offset neighbouring floats by one pick and let the yarn
    # drift slowly. The whole 84 mm repeat, including the variation, wraps.
    shape = (512, 512)
    y, x = np.indices(shape, dtype='f')
    warp = 84. * x / 512. + .094 * field(rng, shape, 9.) + .017 * field(rng, shape, 1.4)
    weft = 76. * y / 512. + .064 * field(rng, shape, 6.) + .019 * field(rng, shape, 1.8)
    fine = field(rng, shape, .46)
    u = np.cos(2. * np.pi * warp)
    v = np.cos(2. * np.pi * weft)
    over = smooth(-.62, .62, np.sin(.5 * np.pi * (warp - weft + .5)))
    top = over * u + (1. - over) * v
    yarn = over * field(rng, shape, (7., .78)) + (1. - over) * field(rng, shape, (.78, 7.))
    # Wider paired reinforcement with raised edges and a compressed groove.
    def strand(p):
        d = abs(p - np.rint(p))
        return np.exp(-1.17 * d * d) * np.exp(-(.36 * (p - np.rint(p / 4.) * 4.)) ** 2)
    ribs = strand(warp) + strand(weft)
    speck = field(rng, shape, .84)
    broken = smooth(1.48, 2.63, yarn + .26 * speck)
    diagonal = np.cos(.5 * np.pi * (warp - weft - .47))
    grain = .19 * diagonal + .6 * top + .22 * yarn + .14 * fine + .22 * (ribs - 1.4)
    colour = .50 + .191 * grain + .087 * broken + .032 * field(rng, shape, 7.)
    height = .073 * grain + .039 * top + .047 * broken + .021 * speck
    roughness = .76 + .08 * yarn + .061 * fine - .039 * grain
    return pack(height, colour, roughness, 84. / 512., 84. / 512.)


def hide(rng, palm):
    # Pattern coordinates before the curl, in mm. The palm wears smooth
    # through the middle. The outside gathers just above the wrist strap.
    size = (1024, 512)
    j, i = np.indices(size, dtype='f')
    x = (i + .5) * (240. / 512.) - 120.
    y = (j + .5) * (272. / 1024.) - 44.
    drift = field(rng, size, 17.)
    peel = field(rng, size, 3.1)
    brush = field(rng, size, (.91, 2.7))
    fine = field(rng, size, .46)
    # Clustered leather pores and curved cracks between the raised islands.
    seeds = rng.random((28400, 2)) * [276., 300.] - [138., 58.]
    p = np.stack((x + .36 * peel, y + .23 * drift), axis=-1)
    dist, _ = cKDTree(seeds).query(p, k=2)
    line = np.exp(-((dist[:, :, 0] - dist[:, :, 1]) / .36) ** 2)
    worn = .1 * drift + .042 * peel + .014 * fine
    high = smooth(128., 191., y + 22. * worn)
    high += .45 * np.exp(-((y - 91. + .18 * x) / 22.) ** 2)
    if palm:
        high += .83 * np.exp(-(x / 56.) ** 2 - ((y - 79.) / 74.) ** 2)
    grain = (.052 * brush + .046 * fine - .13 * (line - .28)) * (1. - .31 * high)
    height = grain.copy()
    tone = .46 + grain * .58 + worn * .55 + high * .088
    finish = .774 + .07 * fine - .113 * high + .041 * drift
    # Narrow scalloped cuff with elastic gathering. Pressed pleats stay
    # inside two rows of binding. The return is darker under the wrist.
    cuff = y - 24. + .062 * x + 2.2 * np.sin(.049 * x)
    pleat = np.sin(.77 * x + .053 * y + .36 * drift) + .43 * np.sin(1.91 * x - .027 * y)
    bunch = np.exp(-(cuff / 22.) ** 2)
    height += .76 * bunch * pleat
    tone += .072 * bunch * pleat - .131 * np.exp(-((cuff + 17.) / 19.) ** 2)
    # Rounded pinch folds on the back of the hand or across the heel.
    for start, slope, strength in ((53., -.38, .71), (67., -.26, .41), (88., .11, .362), (112., .16, .59)):
        d = (y - start + slope * x + 3.2 * np.sin(x * .076 + start) + .64 * drift) * .49
        fold = (np.exp(-((d - 1.14) / 1.8) ** 2) - np.exp(-(d / .83) ** 2))
        fold *= strength * np.exp(-((x + np.sin(start) * 46.) / 39.) ** 2)
        height += 1.18 * fold
        tone += fold * .129

    def seam(distance, along, limit=1.):
        nonlocal tone, height, finish
        edge = np.exp(-(distance / .78) ** 2)
        roll = np.exp(-((distance - 1.41) / 1.14) ** 2)
        thread = np.exp(-((distance - 2.78) / .558) ** 2)
        stitch = smooth(-.91, -.03, np.sin(along * 1.46 + .24 * drift))
        tooth = thread * stitch
        height += limit * (.36 * roll - .44 * edge + .33 * tooth)
        tone += limit * (.064 * roll - .15 * edge + .197 * tooth - .038 * thread)
        finish += limit * (.09 * tooth - .08 * roll)

    seam(cuff - 11., x)
    seam(-11. - cuff, x)
    seam(cuff + 24., x)
    seam(47. - abs(x + 1.) + .022 * cuff, y, 1. - smooth(47., 87., y))
    # Turned thumb reinforcement and a narrower heel patch.
    thumb = 37. - x + .28 * (y - 96.) + .008 * (y - 83.) ** 2 + .47 * peel
    stop = smooth(23., 43., y) * (1. - smooth(99., 121., y))
    seam(thumb, y, stop)
    tone -= (1. - smooth(-1., 1., thumb)) * stop * .057
    if palm:
        patch = y - 73. + .21 * x + 6. * np.cos(.061 * x)
        seam(patch, x, 1. - smooth(27., 54., np.abs(x)))
        tone += .063 * (1. - smooth(0., 3., patch)) * smooth(33., 44., y)
    # Creases above each joint and a returned seam on the outer stall.
    for index, centre in enumerate((-62., -30., 2., 35.)):
        delta = x - centre - (index - 2) * (y - 118.) * .067
        zone = np.exp(-(delta / 14.8) ** 4) * smooth(88., 124., y)
        for offset in (-6., 0., 20.):
            across = y - [134., 152., 163., 157.][index] - offset - .032 * delta ** 2 + .24 * peel
            bend = np.exp(-(across / 1.04) ** 2) * zone
            height -= bend * .31
            tone -= bend * .083
        seam(delta + 11.64, y, smooth(110., 125., y))
    return pack(height, tone, finish, 240. / 512., 272. / 1024.)


def canvas(rng):
    # [FICTIONAL] A 448 by 272 mm bag panel. The sides and ends each
    # have their own chart. Keep both edges quiet for the return seam.
    size = (1024, 1024)
    j, i = np.indices(size, dtype='f')
    x = (i+.5) * (448./1024.)
    y = (j+.5) * (272./1024.)
    warp = 276.*x/448. + .073*field(rng, size, 7.)
    weft = 203.*y/272. + .057*field(rng, size, 8.)
    crossing = smooth(-.48, .48, np.cos(np.pi*warp)*np.cos(np.pi*weft))
    cloth = crossing*np.cos(2.*np.pi*warp) + (1.-crossing)*np.cos(2.*np.pi*weft)
    slub = crossing*field(rng, size, (4., .47)) + (1.-crossing)*field(rng, size, (.58, 4.))
    rubbed = field(rng, size, 3.8)
    fine = field(rng, size, .45)
    waviness = field(rng, size, 18.)
    wide = field(rng, size, 47.)
    faint = field(rng, size, (3., 39.))
    down = field(rng, size, (37., 4.))
    water = smooth(.43, 1.99, .56*wide+.51*waviness+.24*rubbed+.16*slub)
    light = smooth(1.28, 2.51, .92*fine+.38*slub+.41*waviness)
    fold = .77*waviness+.63*wide+.38*(faint+down)
    edge = smooth(1.7, 11., np.minimum(np.minimum(x, 448.-x), np.minimum(y, 272.-y)))
    # Fine diagonal puckers radiate from the compressed bottom corners.
    for _ in range(31):
        a = rng.uniform(2., 444.)
        b = rng.choice([rng.uniform(13., 59.), rng.uniform(161., 258.)])
        sign = 1. if b<108. else -1.
        tilt = rng.uniform(-1., 1.)*.648+sign*np.sign(226.-a)*.48
        span = rng.uniform(21., 53.)
        width = rng.uniform(1.1, 3.7)
        scale = rng.uniform(.62, 1.73)
        dx = x - a
        dy = y - b
        u = dx*np.cos(tilt)+dy*np.sin(tilt)
        v = (dy*np.cos(tilt)-dx*np.sin(tilt)+.00088*dx*dx+.365*waviness)/width
        pinch = .84*np.exp(-((v-.82)/1.24)**2)-np.exp(-((v+.58)/.89)**2)
        fold += scale*pinch*np.exp(-(u/span)**2)*edge

    height = .079*cloth+.042*slub+.031*fine+.052*rubbed+.465*fold
    tone = .52+.046*cloth+.037*slub+.023*fine+.013*rubbed+.058*light+.036*fold-.083*water
    finish = .785+.061*slub+.045*fine+.034*waviness-.101*water

    def seam(d, along, scale=1.):
        nonlocal height, tone, finish
        d = d + .167*rubbed+.078*waviness
        bead = np.exp(-((d-1.87)/1.68)**2)
        valley = np.exp(-(d/.72)**2)
        nap = np.exp(-((d+1.66)/1.32)**2)
        thread = np.exp(-((d-3.89)/.57)**2) + .77*np.exp(-((d-7.2)/.56)**2)
        stitch = smooth(-.91, -.38, np.cos(along*1.422+.23*waviness))
        rim = (.62*bead+.35*nap-.52*valley)*scale
        height += edge*(rim+thread*(.267*stitch-.104)*scale)
        tone += edge*(.131*rim-.12*valley*scale+thread*(.189*stitch-.086)*scale)
        finish += edge*(.051*thread-.093*bead)*scale

    seam(y-10., x)
    seam(260.-y, x)
    seam(x-88., y, .71)
    seam(351.-x, y, .78)
    # Slightly darker soil along the fold with the raised edge rubbed pale.
    hem = (1.-smooth(9., 46., y+4.*waviness+1.86*rubbed))*edge
    tone -= .069*hem
    finish -= .056*hem
    return pack(height, tone, finish, 448./1024., 272./1024.)


def build(target):
    rng = np.random.default_rng(1709166)
    weave = cotton(rng)
    leather = np.concatenate([hide(rng, palm) for palm in (False, True)], axis=1)
    for name, data in [('twill', weave), ('gloves', leather), ('canvas', canvas(rng))]:
        print(name, data.shape, data.mean((0, 1)).round(2))
        (target / (name + '.bin')).write_bytes(data.tobytes())


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=OUT)
    build(parser.parse_args().out)
