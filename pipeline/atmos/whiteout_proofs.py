"""[FICTIONAL] Native Windows frames. Run whiteout_proofs.py release104."""
from argparse import ArgumentParser
from road_proofs import ROOT, export_frames


VIEWS = {
    "whiteout-2160": [
        ('ignition', 'foot-ignition'),
        ('lift', 'foot-lift'),
        ('single-separate', 'foot-single-separate'),
        ('single-current', 'foot-single-current'),
        ('single-back', 'foot-single-back'),
        ('single-top', 'foot-single-top'),
        ('inside', 'foot-inside'),
        ('projector', 'launch-projector'),
        ('cross', 'launch-cross'),
        ('trio', 'launch-trio'),
        ('merging-separate', 'bank-merging-separate'),
        ('merging-current', 'bank-merging-current'),
        ('fold-separate', 'bank-fold-separate'),
        ('fold-current', 'bank-fold-current'),
        ('high-separate', 'bank-high-separate'),
        ('high-current', 'bank-high-current'),
        ('side', 'sun-side'),
        ('shade', 'sun-shade'),
        ('rim', 'sun-rim'),
        ('still', 'blast-still'),
        ('glow-current', 'blast-glow-current'),
        ('glow-separate', 'blast-glow-separate'),
        ('burn', 'blast-burn'),
        ('soot', 'blast-soot'),
        ('drift', 'wind-drift'),
        ('wisps', 'wind-wisps'),
        ('empty', 'wind-empty'),
    ],
    "whiteout-night-2160": [
        ('ignition', 'dark-ignition'),
        ('lift', 'dark-lift'),
        ('single-current', 'dark-single-current'),
        ('single-back', 'dark-single-back'),
        ('single-top', 'dark-single-top'),
        ('projector', 'lit-projector'),
        ('cross', 'lit-cross'),
        ('trio', 'lit-trio'),
        ('merging-current', 'lit-merging-current'),
        ('fold-current', 'lit-fold-current'),
        ('high-current', 'lit-high-current'),
        ('shade', 'lit-shade'),
        ('still', 'flash-still'),
        ('glow-current', 'flash-glow-current'),
        ('glow-separate', 'flash-glow-separate'),
        ('intensifier', 'flash-intensifier'),
        ('burn', 'flash-burn'),
        ('soot', 'flash-soot'),
        ('drift', 'last-drift'),
        ('wisps', 'last-wisps'),
        ('empty', 'last-empty'),
    ],
    "whiteout-line": [
        ('lines', 'column-lines'),
        ('land', 'column-land'),
        ('formation', 'column-formation'),
        ('rank', 'column-rank'),
        ('spread', 'column-spread'),
        ('fast', 'column-fast'),
        ('company-off', 'rank-company-off'),
        ('company-full', 'rank-company-full'),
        ('rank-off', 'rank-rank-off'),
        ('rank-full', 'rank-rank-full'),
        ('wave-off', 'reserve-wave-off'),
        ('wave-full', 'reserve-wave-full'),
    ],
    "whiteout-timing": [
        ('close-off', 'layers-close-off'),
        ('close-full', 'layers-close-full'),
        ('aerial-off', 'layers-aerial-off'),
        ('aerial-full', 'layers-aerial-full'),
    ],
    "whiteout-ultra": [
        ('close-off', 'fine-close-off'),
        ('close-full', 'fine-close-full'),
        ('aerial-off', 'fine-aerial-off'),
        ('aerial-full', 'fine-aerial-full'),
    ],
}


def main():
    cli=ArgumentParser(description=__doc__)
    cli.add_argument('tag')
    args=cli.parse_args()
    target=ROOT/'design/atlas/whiteout'
    sizes=[]
    for key,pairs in VIEWS.items():
        folder=ROOT/'captures'/(args.tag+'-'+key)
        sizes.extend(export_frames(folder,target,pairs))
        print(key,len(pairs),'native frames',flush=True)
    print(f'{len(sizes)} native stills, {sum(sizes)/2**20:.1f} MiB')


if __name__=='__main__':
    main()
