# [FICTIONAL] Tonal response and normal amplitude for cloth in the field.
"""Pack the CC0 Poly Haven Hessian 380 photographic material in linear RGBA."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT/'reference/people/original'
OUT = ROOT/'assets/fieldwork'


def build(folder=SOURCE, out=OUT):
    def read(name):
        path = folder/('hessian_380_'+name+'_2k.jpg')
        return np.asarray(Image.open(path), dtype=np.float32)/255.

    normal = read('nor_gl')[:, :, :2]-.5
    color = read('diff')
    arm = read('arm')
    height = read('disp')
    # Filter the slopes before reducing to the game resolution. Keep a
    # little shadow inside the twine. A distant mip returns the base dye.
    tone = np.mean((color/color.mean(axis=(0, 1)))**2.2, axis=2)
    tone *= arm[:, :, 0]**1.65
    tone = tone/tone.mean()-.5
    relief = gaussian_filter(height, 2.3, mode='wrap')
    normal[:, :, 0] -= .72*(np.roll(relief, -1, 1)-np.roll(relief, 1, 1))
    normal[:, :, 1] += .72*(np.roll(relief, -1, 0)-np.roll(relief, 1, 0))
    packed = np.dstack((.5+normal*1.63, tone, arm[:, :, 1]))
    pixels = packed.reshape(1024, 2, 1024, 2, 4).mean(axis=(1, 3))
    surface = np.uint8(np.clip(pixels*255+.5, 0, 255))
    assert np.all(surface.std(axis=(0, 1)) > 9)
    (out/'hessian.bin').write_bytes(surface.tobytes())


if __name__ == '__main__':
    build()
