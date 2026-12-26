"""[FICTIONAL] Package the viewer and Sandbox plates for the offline motion study."""
from pathlib import Path
from argparse import ArgumentParser
from road_proofs import ROOT, export_frames


def viewer():
    yield 'control','fall0-panel'
    yield 'brace-panel','brace0-panel'
    for i in range(3):
        for frame in ['09','18','31','57']:
            name=f'brace{i}-{frame}'
            yield name,name
    for i in range(8):
        for step in ('walk','break','drop','catch','rest','above','load','pack'):
            yield f'take{i}-{step}',f'fall{i}-{step}'


def field():
    for name in 'outfit field9 field12 field15 field75 uncut moving regraded together resting line'.split():
        yield name, 'field-'+name


if __name__=='__main__':
    cli=ArgumentParser(description=__doc__)
    cli.add_argument('viewer',type=Path)
    cli.add_argument('sandbox',type=Path)
    cli.add_argument('--out',type=Path,default=ROOT/'design/atlas/falls')
    args=cli.parse_args()
    sizes=export_frames(args.viewer,args.out,viewer()) + export_frames(args.sandbox,args.out,field())
    print(len(sizes),'native frames',sum(sizes),'bytes')
