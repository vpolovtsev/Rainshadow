"""[FICTIONAL] Compare the three sizes of luggage on the same performers.
python -B pipeline/hamlet/pack_atlas.py prior69 release69
"""
from argparse import ArgumentParser
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

from field_capture import ROOT, source, movie, stills

PAIRS = 'day haul roll run long0 long1 long2 long3 group'.split()
EXTRAS = 'stitch pocket return rest slider lash straps piping face'.split()
PARTS = {'walk': 72, 'run': 72, 'rest': 60, 'turn': 90}


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('baseline', help='Prior source capture with the same inspection cameras')
    parser.add_argument('build', help='Packaged player run')
    parser.add_argument('--out', type=Path, default=ROOT / 'design/atlas/packs')
    args = parser.parse_args()
    tool = shutil.which('ffmpeg') or next((ROOT / '.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    args.out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=ROOT / '.work') as tmp:
        folder = Path(tmp)
        film = source(args.build, 'packs', True)
        old = source(args.baseline, 'packs', packaged=False)
        current = source(args.build, 'packs')
        movie(tool, film, folder / 'load.mp4', lead='still', parts=PARTS, keyframes=[0, 30, 102, 174, 234], crf=24.5)
        stills(tool, old, folder, PAIRS, '-old')
        stills(tool, current, folder, PAIRS, '-new')
        stills(tool, current, folder, EXTRAS)
        for file in folder.iterdir():
            file.replace(args.out / file.name)
