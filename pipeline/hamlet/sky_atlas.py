"""[FICTIONAL] Compare the same valleys under the earlier and current skies.
python -B pipeline/hamlet/sky_atlas.py prior72 release72
"""
from argparse import ArgumentParser
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

from field_capture import ROOT, source, movie, stills

PAIRS = 'dawn mid late after clearing town dust peak rain'.split()
EXTRAS = 'blue first high west long last lunar dark forest bluehill street time canyon study-time ice snow squall sun'.split()
PARTS = {'sunrise': 108, 'evening': 126, 'window': 99}


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('baseline', help='Prior source capture with the same inspection cameras')
    parser.add_argument('build', help='Packaged player run')
    parser.add_argument('--out', type=Path, default=ROOT / 'design/atlas/skyline')
    args = parser.parse_args()
    tool = shutil.which('ffmpeg') or next((ROOT / '.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    args.out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=ROOT / '.work') as tmp:
        folder = Path(tmp)
        film = source(args.build, 'skyline', True)
        old = source(args.baseline, 'skyline', packaged=False)
        current = source(args.build, 'skyline')
        movie(tool, film, folder / 'day.mp4', lead='still', parts=PARTS, keyframes=[0, 30, 138, 264], crf=21)
        stills(tool, old, folder, PAIRS, '-old')
        stills(tool, current, folder, PAIRS, '-new')
        stills(tool, current, folder, EXTRAS)
        for file in folder.iterdir():
            file.replace(args.out / file.name)
