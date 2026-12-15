"""[FICTIONAL] Compare the same city streets before and after the wheel pass.
python -B pipeline/column/tyre_atlas.py prior74 release74
"""
from argparse import ArgumentParser
from pathlib import Path
import shutil
import sys
from tempfile import TemporaryDirectory

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'hamlet'))
from field_capture import ROOT, source, movie, stills

PAIRS = 'axle-first axle-low axle-bounce axle-strip wheel-first wheel-bounce wheel-strip van-bounce van-late'.split()
EXTRAS = 'study-deck study-roll study-nick study-flat axle-wide axle-cut axle-lift axle-rim axle-late wheel-low wheel-lift dish wheel-rim wheel-late study-fall study-rest van-first van-cut van-lift van-rim van-strip'.split()
PARTS = {name+'-'+part:n for name in ('axle','wheel','van') for part,n in
         (('approach',10),('low',24),('wide',12),('lift',12),('bounce',17),('land',54))}
PARTS.update({'study-'+part:n for part,n in (('roll',24),('nick',14),('flat',17),
              ('shoulder',14),('fall',16),('lean',21),('stop',44))})


def poses(path):
    records = (path / 'run.txt').read_text(encoding='utf-8').splitlines()
    return {line.split('  ',1)[1].split(' eye ')[0]:line.split(' eye ')[1]
            for line in records if ' eye (' in line}


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('baseline', help='Prior source capture with the same inspection cameras')
    parser.add_argument('build', help='Packaged player run')
    parser.add_argument('--out', type=Path, default=ROOT / 'design/atlas/tyres')
    args = parser.parse_args()
    tool = shutil.which('ffmpeg') or next((ROOT / '.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    args.out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=ROOT / '.work') as tmp:
        folder = Path(tmp)
        film = source(args.build, 'tyres', True)
        old = source(args.baseline, 'tyres', packaged=False)
        current = source(args.build, 'tyres')
        before,after = poses(old),poses(current)
        for key in PAIRS:
            if before[key] != after[key]:
                raise ValueError(f'Camera changed for {key}. Recheck both views.')
        movie(tool, film, folder / 'roll.mp4', lead='axle-first', parts=PARTS,
              keyframes=[0,159,288,417], crf=21)
        stills(tool, old, folder, PAIRS, '-old')
        stills(tool, current, folder, PAIRS, '-new')
        stills(tool, current, folder, EXTRAS)
        for file in folder.iterdir():
            file.replace(args.out / file.name)
