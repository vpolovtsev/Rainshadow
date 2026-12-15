"""[FICTIONAL] Compare the headsets and chin straps on the same performers.
python -B pipeline/hamlet/headwear_atlas.py prior71 release71
"""
from argparse import ArgumentParser
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

from field_capture import ROOT, source, movie, stills

PAIRS = 'fitted left tip jaw band top nape wardrobe1 side2'.split()
EXTRAS = 'right wire plug foam clip hem crown3 rim crown1 glasses wardrobe3'.split()
PARTS = {'stride': 75, 'pace': 72, 'ease': 81, 'talk': 57}


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('baseline', help='Prior source capture with the same inspection cameras')
    parser.add_argument('build', help='Packaged player run')
    parser.add_argument('--out', type=Path, default=ROOT / 'design/atlas/fittings')
    args = parser.parse_args()
    tool = shutil.which('ffmpeg') or next((ROOT / '.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    args.out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=ROOT / '.work') as tmp:
        folder = Path(tmp)
        film = source(args.build, 'fittings', True)
        old = source(args.baseline, 'fittings', packaged=False)
        current = source(args.build, 'fittings')
        movie(tool, film, folder / 'fit.mp4', lead='still', parts=PARTS, keyframes=[0, 30, 105, 177, 258], crf=23.5)
        stills(tool, old, folder, PAIRS, '-old')
        stills(tool, current, folder, PAIRS, '-new')
        stills(tool, current, folder, EXTRAS)
        for file in folder.iterdir():
            file.replace(args.out / file.name)
