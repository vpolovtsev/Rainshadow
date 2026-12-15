"""Offline: python -B valley.py path/to/original/NAIP (as for survey.py).

No network or generation in the player. All image operations use RGB except
where OpenCV reads BGR. A metre in the DEM study is deliberately not a metre
in the field: recompose a new basin around the playable maps, not a real site.
"""
# [FICTIONAL] Landscape dimensions and surface variations are authored for play.
from pathlib import Path
import argparse
import struct

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets' / 'terrain'
STUDY = ROOT / 'reference' / 'terrain' / 'landscape'
cv2.setNumThreads(4)


def smooth(a, b, v):
    t = np.clip((v-a)/(b-a), 0., 1.)
    return (3-2*t)*t*t


def blur(a, radius):
    return cv2.GaussianBlur(a, (0, 0), radius)


def byte(a):
    return np.clip(np.round(a * 255), 0, 255).astype(np.uint8)


def tile(x, y):
    path = STUDY / f'14_{x}_{y}.png'
    b, g, r = cv2.split(cv2.imread(str(path), cv2.IMREAD_COLOR).astype(np.float32))
    return r*256 + g + b/256 - 32768


def basin():
    dem = np.block([[tile(x, y) for x in range(4374, 4380)] for y in range(6453, 6459)])
    # Centre on a broad pasture. A 12 km square is stored at 5.86 m per
    # sample. Keep the two quantised height bytes linear under interpolation.
    size = 2048
    line = (np.arange(size, dtype=np.float32) - (size-1)/2) * (1284/size)
    x, z = np.meshgrid(line+870, line+886)
    y = cv2.remap(dem, x, z, cv2.INTER_CUBIC, borderMode=cv2.BORDER_REFLECT)
    y = blur(y, .61)
    coarse = blur(y, 3.1)
    y += (y - coarse) * .52
    dz, dx = np.gradient(blur(y, .94), 12000/size)
    # Derivatives in the source coordinate system, not screen-space normals.
    # Allows smooth changes of season, scale, valley rotation and lighting.
    encoded = np.clip(np.round((y-325) * 48.), 0, 65535).astype(np.uint16)
    np.dstack(((encoded >> 8).astype('uint8'), encoded.astype('uint8'),
               byte(.5 - .30*dx), byte(.5 - .30*dz))).tofile(OUT / 'catchment.bin')


def woodlot(source):
    # Segment use, not geometry. Even the distant trees will be meshes; no
    # people, individual buildings or streets are projected onto the surface.
    rng = np.random.default_rng(4877)
    z, x = np.indices((2048, 2048), dtype=np.float32)

    def field(n):
        return cv2.resize(rng.standard_normal((n, n), dtype=np.float32), (2048, 2048), interpolation=cv2.INTER_CUBIC)

    def remap(img, u, v):
        return cv2.remap(img, u, v, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)

    def luminance(name):
        return cv2.imread(str(source / name), cv2.IMREAD_GRAYSCALE).astype(np.float32)

    # Broad pasture and woodland edges with explicit crown openings and
    # several hectares joined up. Remove asphalt, roofs and specular cars.
    raw = cv2.imread(str(source / 'pa0.jpg')).astype(np.float32)
    b, g, r = cv2.split(raw)
    variance = np.sqrt(blur(np.square(g - blur(g, 5)), 4))
    foliage = smooth(3, 11, g-r) * (1 - smooth(12, 32, g-b))
    dark = 1 - smooth(91, 124, blur(g, 4))
    crowns = np.maximum(foliage * dark, smooth(5, 14, variance) * (1 - smooth(130, 173, blur(g, 5))))
    use = blur(smooth(-4, 19, r-g) * smooth(13, 26, g-b), 7)
    green = blur(smooth(9, 39, g-b), 4)
    a = np.dstack((blur(crowns, 9), use, green))
    # Regrade in a mirrored domain to keep contiguous, non-periodic field
    # boundaries. The tongue of the valley appears once around the play area.
    u = x*1.61 + 38*field(8) + 4*field(52) - 512
    v = z*1.43 + 27*field(10) + 3*field(41) - 417
    cover, tillage, vigor = cv2.split(remap(a, u, v))
    cover += field(16)*.21 + field(71)*.077 + field(299)*.057
    fallow = smooth(.11, .77, tillage + field(18)*.14)
    vigor = np.clip(vigor*.94 + field(22)*.16 + field(123)*.045, 0., 1.)
    shade = smooth(.14, .63, cover - .18*fallow)
    # Crop the Maine aerial to unbroken leaf texture. Filter out illumination
    # broader than a crown while keeping the relief tone within each branch.
    maine = luminance('me.jpg')[55:861, 71:893]
    fiber = (maine - blur(maine, 9)) * .0092
    crown = remap(fiber, x*1.51 + 9*field(29), z*1.72 + 17*field(19))
    crown += .058*field(1100)
    np.dstack((byte(shade), byte(vigor), byte(fallow), byte(.51+crown))).tofile(OUT / 'woodland.bin')

    # MultiMesh 3x4 rows and four custom scalars. Pack loose cells, not
    # individual Nodes or a megabatch which would be visible from every view.
    # The shader selects a subset for each climate and map extent.
    with (OUT / 'treeline.bin').open('wb') as f:
        for j in range(-3, 3):
            for i in range(-3, 3):
                n = 3900
                px, pz = rng.uniform(0, 520, (2, n)).astype(np.float32)
                px += 520*i
                pz += 520*j
                w = np.maximum(abs(px), abs(pz))
                density = shade[(pz*.64 + 1024).astype(int), (px*.64 + 1024).astype(int)]
                weight = (.018 + density**1.20) * (1 - smooth(1120, 1550, w))
                selected = (w >= 416) & (abs(px) > 8) & (abs(pz) > 8) & (rng.random(n) < weight)
                px, pz = px[selected], pz[selected]
                count = px.size
                angle = rng.uniform(0, np.pi*2, count)
                age = rng.uniform(.03, .97, count)
                height = 7.2 + 7.3*age + rng.uniform(-1.1, 2.1, count)
                spread = height * rng.uniform(.85, 1.34, count)
                m = np.zeros((count, 16), dtype='<f4')
                m[:, 0] = m[:, 10] = np.cos(angle)*spread
                m[:, 2] = np.sin(angle)*spread
                m[:, 8] = -m[:, 2]
                m[:, 5] = height
                m[:, 3], m[:, 11] = px, pz
                m[:, 12], m[:, 13] = age, density[selected]
                m[:, 14:] = rng.random((count, 2))
                f.write(struct.pack('<I', count))
                m.tofile(f)


def cloudbank():
    # Project the real HDR sky onto a plane. Only neutral excess above the blue
    # sky is extinction; reject the solar disc and feather the periodic joins.
    sky = cv2.imread(str(ROOT / 'assets/sky/sky.hdr'), cv2.IMREAD_UNCHANGED)
    n = 1024
    b, g, r = cv2.split(sky)
    z, x = np.indices((n, n), dtype=np.float32)/n - .5
    u = np.arctan2(z, x) * (sky.shape[1]/(2*np.pi)) + 1980
    v = np.arctan(np.hypot(z, x)*6.5) * (sky.shape[0]/np.pi)
    neutral = np.minimum(g, r)/np.maximum(.08, b)
    value = smooth(.54, .88, neutral) * smooth(.20, .64, r)
    image = cv2.remap(value, u, v, cv2.INTER_LINEAR, borderMode=cv2.BORDER_WRAP)
    mask = smooth(.36, .50, np.maximum(abs(x), abs(z)))
    image = image*(1-mask) + np.roll(image, (n//2, n//2), (0, 1))*mask
    image = .49*blur(image, 6) + .36*blur(image, 18) + .15*blur(image, 1.3)
    byte(np.clip(image, 0, 1)).tofile(OUT / 'transmission.bin')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('path', type=Path)
    args = parser.parse_args()
    basin()
    woodlot(args.path)
    cloudbank()
