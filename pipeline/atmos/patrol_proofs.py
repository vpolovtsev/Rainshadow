"""Encode native viewer pairs and five Sandbox stages of each patrol car.

[FICTIONAL] Only the baseline pass can come from the earlier source tree.
"""
import argparse
from pathlib import Path
from road_proofs import ROOT, VIEWS, export_frames

DETAILS = ('pane seat0 seat1 seat2 tyre lamps stop first guard face near turn '
           'wreck loose inside wet wiper evening').split()
STREET = 'hold report puncture strike street'.split()


def images(pass_name):
    for key in range(130,134):
        if pass_name=='street':
            for angle in STREET:
                yield f'{key}-{angle}',f'{key}-street-{angle}'
            continue
        for angle in VIEWS:
            yield f'{key}-{angle}',f'{key}-{angle}-'+('old' if pass_name=='prior' else 'new')
        if pass_name=='current':
            for angle in DETAILS:
                yield f'{key}-{angle}',f'{key}-{angle}'


def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('stage', choices=['prior','current','street'])
    cli.add_argument('capture', type=Path)
    cli.add_argument('--out', type=Path, default=ROOT/'design/atlas/patrols')
    args=cli.parse_args()
    sizes=export_frames(args.capture,args.out,images(args.stage),args.stage!='prior')
    print(args.stage,len(sizes),'native frames',sum(sizes),'bytes')


if __name__=='__main__':
    main()
