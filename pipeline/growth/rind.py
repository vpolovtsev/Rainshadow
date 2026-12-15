"""[FICTIONAL] Build the fine tree relief map from Bark Brown 02, Rob Tuytel.
CC0, https://polyhaven.com/a/bark_brown_02 . Run from the project root
before pack_wood.gd. Only the packed material is used at runtime.
"""
from hashlib import sha256
from pathlib import Path
from urllib.request import Request, urlopen

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

WORK = Path('.work/wood47')
SOURCES = {
    'diff': '920fa0bed0c9d78c1d530e99795113afd532d7db746de440f4a85d7c83ed0f1a',
    'nor_gl': '0d5e691e8ad8bcd093a3587887fda2a6b4a948b5708a4f256f7919584c6eb857',
    'arm': '6bd86d37b3b9b40cc30a4b661e382ec41fa7463a8b1144ff44708b19fa675af1',
}


def read(layer):
    path = WORK / 'materials' / ('bark_brown_02_' + layer + '_1k.jpg')
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        url = 'https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/bark_brown_02/' + path.name
        response = urlopen(Request(url, headers={'User-Agent': 'Rainshadow/1.0 (game materials download)'}), timeout=60)
        data = response.read()
        if sha256(data).hexdigest() != SOURCES[layer]:
            raise ValueError('Source changed: ' + layer)
        path.write_bytes(data)
    if sha256(path.read_bytes()).hexdigest() != SOURCES[layer]:
        raise ValueError('Check local material: ' + layer)
    return np.asarray(Image.open(path).convert('RGB')).astype('f4') / 255.


def material():
    normal = read('nor_gl')
    color = read('diff')
    occlusion = read('arm')[:, :, 0]
    light = color @ [.215, .72, .065]
    # Retain broad lighting, colour and growth pattern from each tree's
    # own scan. Transfer only the high-frequency relief and crevices.
    fine = light - gaussian_filter(light, 27., mode='wrap')
    creases = np.clip(.48 + fine * 2.21, .0, 1.)
    packed = np.dstack([normal[:, :, :2], creases, occlusion])
    Image.fromarray(np.rint(packed * 255.).astype('uint8')).save(WORK / 'bark_source.png')


if __name__ == '__main__':
    material()
