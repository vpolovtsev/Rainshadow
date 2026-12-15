# [FICTIONAL] The lighting approximation uses an authored set of samples.
"""A stationary, tileable blue-noise sample field for the native ray pass."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter


def bake(size=128):
    rng = np.random.default_rng(6021)
    count = size * size
    # The disc is uniform in area; lifting to the hemisphere therefore
    # importance samples the diffuse cosine lobe without rejection.
    t = rng.permutation(count) + .5
    phi = (np.pi * (3. - np.sqrt(5.))) * t
    r = np.sqrt(t / count)
    x, y, z = r * np.cos(phi), r * np.sin(phi), np.sqrt(1. - r*r)
    # Conserve the original distribution exactly. Swap texels to minimize
    # low-frequency energy for tilted horizons as well as flat receivers.
    field = np.column_stack((x, y, z, x*y*1.7, x*x-y*y, x*z, y*z,
                             np.sign(x)*.41, np.sign(y)*.41, np.sign(z-.67)*.42)).astype('f')
    field -= field.mean(axis=0)
    order = np.arange(count)
    for i in range(192):
        sigma = (1.08, 1.6, 2.2)[i % 3]
        blur = gaussian_filter(field.reshape(size, size, -1), (sigma, sigma, 0),
                               mode='wrap', truncate=3).reshape(field.shape)
        # Compare the neighbours, not the sample that moves with its centre.
        kernel = np.arange(-round(3*sigma), round(3*sigma)+1)
        blur -= field * (np.exp(-.5*(kernel/sigma)**2).sum()**-2)
        a, b = rng.permutation(count)[:count//4].reshape(2, -1)
        gain = np.einsum('ij,ij->i', field[a]-field[b], blur[a]-blur[b])
        ok = gain > 0
        a, b = a[ok], b[ok]
        field[a], field[b] = field[b], field[a]
        order[a], order[b] = order[b], order[a]
    encoded = np.column_stack((.5+.5*x, .5+.5*y, z))[order]
    return (encoded.reshape(size, size, 3) * 255.).round().astype(np.uint8)


if __name__ == '__main__':
    target = Path(__file__).resolve().parents[1] / 'art' / 'directions.png'
    Image.fromarray(bake()).save(target)
