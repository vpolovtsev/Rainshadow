"""[FICTIONAL] Compare two runs of the same City intersection.
python -B pipeline/hamlet/corner_atlas.py prior68 release68
"""
from argparse import ArgumentParser
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

from field_capture import ROOT, source, movie, stills

PAIRS = 'square along ramp zebra kerb before after chips joint twice cut'.split()
EXTRAS = 'inlet cover lift lip binder slab wet channel drain iron'.split()
PARTS = {'split': 12, 'rest': 77, 'second': 135}


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('baseline', help='Prior source capture with the same inspection cameras')
    parser.add_argument('build', help='Packaged player run')
    parser.add_argument('--out', type=Path, default=ROOT / 'design/atlas/corners')
    args = parser.parse_args()
    tool = shutil.which('ffmpeg') or next((ROOT / '.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    args.out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=ROOT / '.work') as tmp:
        folder = Path(tmp)
        film = source(args.build, 'corners', True)
        old = source(args.baseline, 'corners', packaged=False)
        current = source(args.build, 'corners')
        movie(tool, film, folder / 'crossing.mp4', lead='before', parts=PARTS, keyframes=[0, 30, 42, 119])
        stills(tool, old, folder, PAIRS, '-old')
        stills(tool, current, folder, PAIRS, '-new')
        stills(tool, current, folder, EXTRAS)
        for file in folder.iterdir():
            file.replace(args.out / file.name)
