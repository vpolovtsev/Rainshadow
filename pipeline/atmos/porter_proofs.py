"""[FICTIONAL] Preserve the native field of view in the crew comparison."""
import argparse
from pathlib import Path

from road_proofs import ROOT, export_frames

ANGLES = 'walk weight reach rest hands back cloth controls home door'.split()


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('capture', type=Path)
    cli.add_argument('--out', type=Path, default=ROOT/'design/atlas/porters')
    args = cli.parse_args()
    frames = [f'{f}-{view}' for f in range(4) for view in ANGLES]
    sizes = export_frames(args.capture, args.out, zip(frames, frames))
    print(len(sizes), 'native frames', sum(sizes), 'bytes')


if __name__ == '__main__':
    main()
