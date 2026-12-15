"""[FICTIONAL] Compare the same city streets before and after the volume pass.
python -B pipeline/atmos/plume_atlas.py matched75 release75
"""
from argparse import ArgumentParser
from pathlib import Path
import shutil
import sys
from tempfile import TemporaryDirectory

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'hamlet'))
from field_capture import ROOT, source, movie, stills

PAIRS = 'roof rise column turn above bank night halo cool'.split()
EXTRAS = 'near rim first below glare inspect wide field far toward crown inside morning lamp eight blue dawn window lane green dim ash drift cold'.split()
PARTS = {'day':117, 'lift':101, 'orbit':124, 'dusk':79, 'night':96}


def poses(path):
    records = (path / 'run.txt').read_text(encoding='utf-8').splitlines()
    age = {line.split('  ',1)[1].split(' smoke age ')[0]:line.split(' smoke age ')[1]
           for line in records if ' smoke age ' in line}
    views = {line.split('  ',1)[1].split(' eye ')[0]:line.split(' eye ')[1]
             for line in records if ' eye (' in line}
    return {name:(age[name],view) for name,view in views.items() if name in age}


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('baseline', help='Prior source capture with the same inspection cameras')
    parser.add_argument('build', help='Packaged player run')
    parser.add_argument('--out', type=Path, default=ROOT / 'design/atlas/plumes')
    args = parser.parse_args()
    tool = shutil.which('ffmpeg') or next((ROOT / '.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    args.out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=ROOT / '.work') as tmp:
        folder = Path(tmp)
        film = source(args.build, 'plumes', True)
        old = source(args.baseline, 'plumes', packaged=False)
        current = source(args.build, 'plumes')
        block = source(args.build, 'plumes-block')
        before,after = poses(old),poses(current)
        for key in PAIRS:
            if before[key] != after[key]:
                raise ValueError(f'Clock or camera changed for {key}. Recheck both views.')
        movie(tool, film, folder / 'lift.mp4', lead='wait', parts=PARTS,
              keyframes=[0,147,248,372,451], crf=21)
        stills(tool, old, folder, PAIRS, '-old')
        stills(tool, current, folder, PAIRS, '-new')
        stills(tool, current, folder, [name for name in EXTRAS if name != 'eight'])
        stills(tool, block, folder, ['eight'])
        for file in folder.iterdir():
            file.replace(args.out / file.name)
