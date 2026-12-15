"""[FICTIONAL] City study, regional photographs and independent street reel.
python -B pipeline/hamlet/street_atlas.py release67
"""
from argparse import ArgumentParser
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

from field_capture import ROOT, source, movie, stills

PARTS = {'lamps': 87, 'release': 23, 'slack': 116, 'last': 123}
REGIONS = ['Village', 'Forest', 'City', 'Desert', 'Tundra']
STILLS = ('standing falling down arm rest both lit dark bow pair shattered daylight '
          'glass light span palette').split()
STILLS += [f'{view}-{region}' for view in ['marker', 'street'] for region in REGIONS]


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('build')
    parser.add_argument('--out', type=Path, default=ROOT / 'design/atlas/streets')
    args = parser.parse_args()
    tool = shutil.which('ffmpeg') or next((ROOT / '.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    args.out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=ROOT / '.work') as tmp:
        folder = Path(tmp)
        movie(tool, source(args.build, 'streets', True), folder / 'release.mp4',
              lead='lit', parts=PARTS, keyframes=[0, 30, 117, 256])
        stills(tool, source(args.build, 'streets'), folder, STILLS)
        for file in folder.iterdir():
            file.replace(args.out / file.name)
