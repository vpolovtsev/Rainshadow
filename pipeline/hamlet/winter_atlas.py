"""[FICTIONAL] Validate and publish winter stills from the Windows player.
From the repository root, run python -B pipeline/hamlet/winter_atlas.py release77b.
"""
from argparse import ArgumentParser
from pathlib import Path
import shutil
import tempfile

import numpy as np
from PIL import Image

from field_capture import ROOT, source, stills

ISOLATED = 'ice lodge church court eaves thaw bank'.split()
EXTRAS = ('tips glow rim ridge pass steps chimney cabin peel fall powder fracture '
          'partial fold clear built works-front timber works-back restored').split()


def read(folder, key):
    with Image.open(folder/(key+'.png')) as image:
        if image.size != (3840, 2160):
            raise ValueError(f'Unexpected capture resolution for {key}')
        return np.asarray(image.convert('RGB').resize((960, 540), Image.Resampling.BOX), dtype='f4')


def verify(folder):
    for key in ISOLATED:
        # The same lens is held through three exposures. The return to the
        # first pose should be far closer than removing the entire layer.
        normal = read(folder, key)
        bare = read(folder, key+'-plain')
        reset = read(folder, key+'-restored')
        exposed = np.abs(normal-bare).mean()
        drift = np.abs(normal-reset).mean()
        changed = (np.max(np.abs(normal-bare), axis=2)>14).sum()
        print(f'{key} / mean change {exposed:.3f}, restored {drift:.3f}, {changed} samples')
        if changed < 180 or exposed < .05 or drift > max(.08, exposed*.36):
            raise ValueError(f'Check camera, layer and time freeze for {key}')
    return [s+suffix for s in ISOLATED for suffix in ('-plain','')]+EXTRAS


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('build')
    parser.add_argument('--encoder', type=Path)
    parser.add_argument('--verify-only', action='store_true')
    args = parser.parse_args()
    folder = source(args.build, 'winter')
    names = verify(folder)
    if args.verify_only:
        return
    tool = args.encoder or shutil.which('ffmpeg')
    if not tool:
        raise FileNotFoundError('Pass --encoder with the path to FFmpeg')
    dest = ROOT/'design/atlas/winter'
    dest.mkdir(exist_ok=True)
    # Replace old outputs only after every requested image is present.
    with tempfile.TemporaryDirectory(dir=dest) as temp:
        incoming = Path(temp)
        stills(tool, folder, incoming, names)
        for item in incoming.glob('*.webp'):
            item.replace(dest/item.name)


if __name__ == '__main__':
    main()
