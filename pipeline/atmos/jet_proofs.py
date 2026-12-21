"""Encode the four jet studies at their native viewport resolution.

[FICTIONAL] The baseline is an older art checkout at the same camera stops.
"""
import argparse
from pathlib import Path
from road_proofs import ROOT, export_frames

VIEWS = 'nose profile aft plan low'.split()
CROSSING = 'arrive overhead open hinge lean heat bow sight'.split()


def images(stage):
    for key in range(70,74):
        if stage=='seats':
            for seat in range(1,11):
                yield (f'{key}-seat{seat}',)*2
        elif stage=='crossing':
            if key==70:
                yield ('70-menu',)*2
            for angle in CROSSING:
                yield (f'{key}-{angle}',)*2
        else:
            for angle in VIEWS:
                name=f'{key}-{angle}'
                yield name,name+('-old' if stage=='prior' else '-new')


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('stage', choices=['prior','current','seats','crossing'])
    cli.add_argument('capture', type=Path)
    cli.add_argument('--out', type=Path, default=ROOT/'design/atlas/jets')
    args=cli.parse_args()
    sizes=export_frames(args.capture,args.out,images(args.stage),args.stage!='prior')
    print(args.stage,len(sizes),'native frames',sum(sizes),'bytes')
