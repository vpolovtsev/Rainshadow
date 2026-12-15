"""Inspect the [FICTIONAL] lens comparison at matched native frames.

python -B pipeline/lens_study.py --prefix release65
Input PNG captures are local to the artist machine. Uses Pillow and NumPy.
"""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image

CAPTURES = Path(__file__).resolve().parents[1] / 'captures'
# Rectangles at 1920 x 1080, scaled for the 4K pair.
SAMPLES = {
    'stroke': [('head', (805, 373, 967, 459)), ('fingers', (760, 551, 868, 654))],
    'seat': [('head', (962, 589, 1053, 779)), ('fingers', (771, 610, 893, 749))],
    'road': [('building', (352, 6, 814, 260))],
}

def inspect(root, prefix):
    for scale, spec in [(1, ''), (2, '-2160')]:
        for scene, parts in SAMPLES.items():
            current = root / (prefix + '-lenses' + spec)
            baseline = root / ('release64-joiners' + spec) / (scene + '.png')
            if scene == 'road':
                baseline = root / ('release63-meadow' + spec) / 'road-City.png'
            files = [baseline] + [current / (scene + '-' + mode + '.png') for mode in ('field', 'cinema', 'clear')]
            images = [Image.open(p) for p in files]
            if any(im.size != (1920 * scale, 1080 * scale) for im in images):
                raise ValueError('Expected native size for ' + scene)
            for part, box in parts:
                roi = tuple(n * scale for n in box)
                crops = np.stack([np.asarray(im.crop(roi).convert('RGB'), dtype='f') for im in images])
                # The same edge mask applies to all four images. Select pixels
                # where the sharp reference changes by at least 12 code values
                # in one channel across either pair of neighbouring pixels.
                sharp = crops[-1]
                edges = np.maximum(abs(sharp[2:, 1:-1] - sharp[:-2, 1:-1]),
                                   abs(sharp[1:-1, 2:] - sharp[1:-1, :-2])).max(2) >= 12
                diff = abs(crops[:-1] - sharp)[:, 1:-1, 1:-1]
                values = diff[:, edges, :].mean((1, 2))
                print(f'{scale * 1080} {scene:<7} {part:<10} {edges.sum():6d}   ' +
                      '   '.join(f'{v:.3f}' for v in values))
            for im in images:
                im.close()

if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--prefix', default='release65')
    options = cli.parse_args()
    print('Height / scene / part / edge pixels / Earlier, Field and Cinema mean RGB difference from Clear')
    inspect(CAPTURES, options.prefix)
