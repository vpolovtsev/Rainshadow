"""[FICTIONAL] Rebuild the low-walk and street stills from native player captures."""
from argparse import ArgumentParser
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from atlas_frames import collect, publish

ROOT = Path(__file__).resolve().parents[2]
FOOT = ('up', 'low', 'step', 'hands', 'stock', 'watch', 'bent')
STREET = ('settled', 'report', 'rise', 'steady')


def export(viewer, roads, out):
    def list_frames(labels, pair):
        for key in range(4):
            for name in labels:
                frame = f'{key}-{name}'
                yield frame, frame
            for name, side in zip(pair, ('old', 'new')):
                yield f'{key}-{name}', f'{key}-{side}'
    views = [*list_frames(FOOT, ('up', 'low')), ('cases', 'cases'), ('controls', 'controls')]
    # Give the second comparison a distinct set of keys.
    clicks = [(shot, 'street-'+label)
              for shot, label in list_frames(STREET, ('settled', 'report'))]
    publish([*collect(viewer, views), *collect(roads, clicks)], out)


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('viewer', type=Path)
    parser.add_argument('roads', type=Path)
    parser.add_argument('--out', type=Path, default=ROOT/'design/atlas/posture')
    args = parser.parse_args()
    export(args.viewer, args.roads, args.out)
