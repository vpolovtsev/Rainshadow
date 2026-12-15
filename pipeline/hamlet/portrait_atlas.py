"""[FICTIONAL] Compare the gaze and blink on the same performers.
python -B pipeline/hamlet/portrait_atlas.py prior70 release70
"""
from argparse import ArgumentParser
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

from field_capture import ROOT, source, movie, stills

PAIRS = 'lashes glance lower seal corner portrait cast12 cast22 cast33'.split()
EXTRAS = 'brow look away open edge rise profile jaw cast14 cast20 cast34'.split()
PARTS = {'blink': 78, 'passing': 72, 'run': 54, 'side': 66}


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('baseline', help='Prior source capture with the same inspection cameras')
    parser.add_argument('build', help='Packaged player run')
    parser.add_argument('--out', type=Path, default=ROOT / 'design/atlas/faces')
    args = parser.parse_args()
    tool = shutil.which('ffmpeg') or next((ROOT / '.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    args.out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=ROOT / '.work') as tmp:
        folder = Path(tmp)
        film = source(args.build, 'faces', True)
        old = source(args.baseline, 'faces', packaged=False)
        current = source(args.build, 'faces')
        movie(tool, film, folder / 'gaze.mp4', lead='still', parts=PARTS, keyframes=[0, 30, 108, 180, 234], crf=21.5)
        stills(tool, old, folder, PAIRS, '-old')
        stills(tool, current, folder, PAIRS, '-new')
        stills(tool, current, folder, EXTRAS)
        for file in folder.iterdir():
            file.replace(args.out / file.name)
