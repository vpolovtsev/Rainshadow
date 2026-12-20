"""Encode the matched Rainshadow road study for the offline comparison.

[FICTIONAL] Every image comes from the viewer or a Sandbox replay.
Keep the original pixel grid, camera frame and post processing intact.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SUBJECTS = range(140,144)
VIEWS = 'front line back top'.split()
CAB = 'seat1 seat2 tyre lamps jack open rear rise inside pinned wreck'.split()
WET = 'hold backwash flare cloud'.split()


def images(pass_name):
    for key in SUBJECTS:
        if pass_name=='street':
            for angle in WET:
                yield f'{key}-{angle}',f'{key}-street-{angle}'
            continue
        for angle in VIEWS:
            yield f'{key}-{angle}',f'{key}-{angle}-'+('old' if pass_name=='prior' else 'new')
        if pass_name=='prior':
            continue
        for angle in CAB:
            yield f'{key}-{angle}',f'{key}-{angle}'
        if key in [140,141]:
            for angle in ['streak','head','wind']:
                yield ('day-' if key==140 else 'night-')+angle,f'{key}-{angle}'
        if key==141:
            for angle in ['cold','spent']:
                yield f'{key}-{angle}',f'{key}-{angle}'


def export_frames(capture, target, pairs, packaged=True):
    trace=(capture/'run.txt').read_text(encoding='utf8')
    if not trace.rstrip().endswith('END failures=0') or 'Native (3840.0, 2160.0)' not in trace:
        raise ValueError('A completed native 2160p inspection is required.')
    if packaged and 'Packaged player' not in trace:
        raise ValueError('Use footage captured from the exported player.')
    target.mkdir(parents=True,exist_ok=True)

    def encode(task):
        src,dst=task
        assert f'PASS frame {src} ' in trace,src
        out=target/(dst+'.webp')
        with Image.open(capture/(src+'.png')) as image:
            assert image.size==(3840,2160)
            image.convert('RGB').save(out,'WEBP',quality=88,method=5)
        return out.stat().st_size

    with ThreadPoolExecutor(max_workers=5) as workers:
        sizes=list(workers.map(encode,pairs))
    return sizes


def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('stage', choices=['prior','current','street'])
    cli.add_argument('capture', type=Path)
    cli.add_argument('--out', type=Path, default=ROOT/'design/atlas/carriers')
    args=cli.parse_args()
    sizes=export_frames(args.capture,args.out,images(args.stage),args.stage!='prior')
    print(args.stage,len(sizes),'native frames',sum(sizes),'bytes')


if __name__=='__main__':
    main()
