"""[FICTIONAL] Periodic curl and ridged density for the moving smoke field.
Run once with Python, NumPy and SciPy. The player loads the resulting data.
"""
from argparse import ArgumentParser
from pathlib import Path
import zlib

import numpy as np
from scipy.ndimage import map_coordinates

N = 112
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets/sky/turbulence.bin'


def centered(a):
    return (a - a.mean()) / max(1.e-7, a.std())


def field():
    rng = np.random.default_rng(751621)
    # Texture order is X fastest, then Y, then Z.
    p = np.indices((N, N, N), np.float32) / N
    def sample(cells, coords=p):
        lattice = rng.standard_normal((cells,)*3, dtype=np.float32)
        return centered(map_coordinates(lattice, coords*cells, order=3, mode='grid-wrap'))

    def slope(a, i):
        return np.roll(a, -1, i) - np.roll(a, 1, i)

    curl = np.zeros_like(p)
    for freq, weight in [(4, 1.), (8, .53), (16, .31), (32, .145)]:
        x, y, z = (sample(freq) for _ in range(3))
        band = np.array([slope(z,1)-slope(y,0), slope(x,0)-slope(z,2), slope(y,2)-slope(x,1)])
        curl += weight * centered(band)
    curl = centered(curl)
    # A second scalar field folds into the curl. Keep high frequencies
    # in the scalar only, so fast advection cannot shake the large lobes.
    wrapped = p + curl[::-1]*.019
    base = sample(5, wrapped) + .63*sample(10, wrapped)
    ridges = .54*abs(sample(13, wrapped)) + .31*abs(sample(29)) + .16*abs(sample(57))
    body = centered(base - 1.01*ridges + .26*sample(25) + .157*sample(51))
    packed = np.empty((N,N,N,4), dtype=np.uint8)
    packed[...,:3] = np.clip(np.round(127.5+curl.transpose(1,2,3,0)*48.),0,255)
    packed[...,3] = np.clip(np.round(127.5+body*48.),0,255)
    for axis in range(3):
        # A tile boundary must be indistinguishable from adjacent interior planes.
        d = abs(packed.astype(np.float32)-np.roll(packed, 1, axis))
        ratio = d.take(0,axis=axis).mean()/d.mean()
        assert .71 < ratio < 1.34, (axis,ratio)
        print('Seam',axis,round(float(ratio),4))
    return packed


if __name__ == '__main__':
    parser=ArgumentParser(description=__doc__)
    parser.add_argument('--out',type=Path,default=OUT)
    dest=parser.parse_args().out
    raw=field().tobytes()
    dest.parent.mkdir(exist_ok=True,parents=True)
    stream=zlib.compress(raw,7)
    dest.write_bytes(stream)
    print(N,'cubed,',len(stream),'bytes')
