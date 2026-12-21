"""[FICTIONAL] Full-size arrival plates from the shipped renderer."""
import argparse
from pathlib import Path
from road_proofs import ROOT, export_frames

STOPS = 'hit controls above contact dust slide rest wreck plan piece other'.split()
FIELD = 'mark before touch rest'.split()


def images(stage):
    if stage == 'field':
        for key in (80, 72):
            for step in FIELD:
                yield f'{key}-{step}', f'{key}-lab-{step}'
        return
    for key in (80,81,82,83,70,71,72,73):
        for step in STOPS:
            yield (f'{key}-{step}',) * 2


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('stage', choices=['flight','field'])
    parser.add_argument('capture', type=Path)
    parser.add_argument('--out', type=Path, default=ROOT/'design/atlas/arrivals')
    args = parser.parse_args()
    sizes = export_frames(args.capture,args.out,images(args.stage))
    print(args.stage,len(sizes),'native frames',sum(sizes),'bytes')
