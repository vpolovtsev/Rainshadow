"""[FICTIONAL] Compare the same neighbourhoods, with and without the service lots.
python -B pipeline/hamlet/yard_atlas.py prior73 release73
"""
from argparse import ArgumentParser
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

from field_capture import ROOT, source, movie, stills

PAIRS = 'vegetables farm west wards bays goods yard patio winter'.split()
EXTRAS = 'leaf parishes hay wrap rind reel stalls selection parking-flight parking-after bins stack shade vine trellis-flight trellis-after rack sheds'.split()
PARTS = {tag+suffix:n for tag in ('roll','scatter','trellis','parking') for suffix,n in (('',12),('-rest',81))}


def poses(path):
    records = (path / 'run.txt').read_text(encoding='utf-8').splitlines()
    return {line.split('  ',1)[1].split(' eye ')[0]:line.split(' eye ')[1]
            for line in records if ' eye (' in line}


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('baseline', help='Prior source capture with the same inspection cameras')
    parser.add_argument('build', help='Packaged player run')
    parser.add_argument('--out', type=Path, default=ROOT / 'design/atlas/yards')
    args = parser.parse_args()
    tool = shutil.which('ffmpeg') or next((ROOT / '.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    args.out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=ROOT / '.work') as tmp:
        folder = Path(tmp)
        film = source(args.build, 'yards', True)
        old = source(args.baseline, 'yards', packaged=False)
        current = source(args.build, 'yards')
        before,after = poses(old),poses(current)
        for key in PAIRS:
            if before[key] != after[key]:
                raise ValueError(f'Camera changed for {key}. Recheck both views.')
        movie(tool, film, folder / 'release.mp4', lead='rolls', parts=PARTS,
              keyframes=[0,30,123,216,309], crf=20)
        stills(tool, old, folder, PAIRS, '-old')
        stills(tool, current, folder, PAIRS, '-new')
        stills(tool, current, folder, EXTRAS)
        for file in folder.iterdir():
            file.replace(args.out / file.name)
