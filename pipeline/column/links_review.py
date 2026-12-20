"""[FICTIONAL] Rebuild the track study stills from native player captures."""
from argparse import ArgumentParser
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from atlas_frames import collect, publish

ROOT = Path(__file__).resolve().parents[2]
KEYS = (20, 21, 22, 23, 30, 31, 32, 33)
STAGES = ('whole', 'hub', 'chip', 'flight', 'land', 'rest')


def export(viewer, roads, out):
    views = ((f'{key}-{name}', f'{key}-{dest}') for key in KEYS for name, dest in (
        ('closed', 'old'), ('split', 'new'), ('hooks', 'hooks'), ('loose', 'loose'),
        ('shed', 'shed'), ('pins', 'pins')))
    clicks = ((f'{end}-{s}', f'{end}-{s}') for end in ('rear', 'front') for s in STAGES)
    work = [*collect(viewer, views), *collect(roads, clicks)]
    publish(work, out)


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('viewer', type=Path)
    parser.add_argument('roads', type=Path)
    parser.add_argument('--out', type=Path, default=ROOT/'design/atlas/links')
    args = parser.parse_args()
    export(args.viewer, args.roads, args.out)
