"""[FICTIONAL] Native Windows frames. Run wakes_proofs.py release103."""
from argparse import ArgumentParser
from road_proofs import ROOT, export_frames


VIEWS = {
    "wakes-2160": [
        ('nose', 'sand-nose'),
        ('shoe', 'sand-shoe'),
        ('skirt', 'sand-skirt'),
        ('overview', 'sand-overview'),
        ('pass', 'sand-pass'),
        ('chain', 'sand-chain'),
        ('drift', 'sand-drift'),
        ('flank', 'retreat-flank'),
        ('hit', 'retreat-hit'),
        ('rush', 'retreat-rush'),
        ('reverse', 'retreat-reverse'),
        ('screen', 'retreat-screen'),
        ('tyres', 'car-tyres'),
        ('wheel-line', 'car-wheel-line'),
        ('wheel-trail', 'car-wheel-trail'),
        ('stride', 'section-stride'),
        ('heels', 'section-heels'),
        ('patrol', 'section-patrol'),
        ('hover', 'hover-hover'),
        ('fan', 'hover-fan'),
    ],
    "wakes-cold-2160": [
        ('nose', 'cold-nose'),
        ('shoe', 'cold-shoe'),
        ('skirt', 'cold-skirt'),
        ('overview', 'cold-overview'),
        ('pass', 'cold-pass'),
        ('chain', 'cold-chain'),
        ('drift', 'cold-drift'),
        ('tyres', 'cold-tyres'),
        ('wheel-line', 'cold-wheel-line'),
        ('wheel-trail', 'cold-wheel-trail'),
        ('stride', 'cold-stride'),
        ('heels', 'cold-heels'),
        ('patrol', 'cold-patrol'),
    ],
    "wakes-wet-2160": [
        ('nose', 'wet-nose'),
        ('shoe', 'wet-shoe'),
        ('skirt', 'wet-skirt'),
        ('overview', 'wet-overview'),
        ('pass', 'wet-pass'),
        ('chain', 'wet-chain'),
        ('drift', 'wet-drift'),
    ],
    "wakes-city-2160": [
        ('nose', 'city-nose'),
        ('shoe', 'city-shoe'),
        ('skirt', 'city-skirt'),
        ('overview', 'city-overview'),
        ('pass', 'city-pass'),
        ('chain', 'city-chain'),
        ('drift', 'city-drift'),
    ],
    "wakes-rotor-2160": [
        ('pad', 'lift-pad'),
        ('clutch', 'lift-clutch'),
        ('lift', 'lift-lift'),
        ('basin', 'lift-basin'),
        ('backlight', 'lift-backlight'),
        ('clear', 'lift-clear'),
        ('landing', 'lift-landing'),
        ('touchdown', 'lift-touchdown'),
        ('still', 'lift-still'),
    ],
    "wakes-convoy-2160": [
        ('point', 'group-point'),
        ('ridge', 'group-ridge'),
        ('convoy', 'group-convoy'),
        ('escort', 'group-escort'),
        ('district', 'group-district'),
        ('sunward', 'group-sunward'),
        ('dusk', 'group-dusk'),
    ],
    "wakes-timing": [
        ('cost-off', 'layers-cost-off'),
        ('cost-full', 'layers-cost-full'),
        ('command-off', 'layers-command-off'),
        ('command-full', 'layers-command-full'),
    ],
    "wakes-traffic": [
        ('field-off', 'formation-field-off'),
        ('field-full', 'formation-field-full'),
        ('wide-off', 'formation-wide-off'),
        ('wide-full', 'formation-wide-full'),
    ],
    "wakes-repeat-2160": [
        ('open', 'ruts-open'),
        ('used', 'ruts-used'),
        ('open-high', 'ruts-open-high'),
        ('used-high', 'ruts-used-high'),
    ],
    "wakes-repeat-cold-2160": [
        ('open', 'packed-open'),
        ('used', 'packed-used'),
        ('open-high', 'packed-open-high'),
        ('used-high', 'packed-used-high'),
    ],
}


def main():
    cli=ArgumentParser(description=__doc__)
    cli.add_argument('tag')
    args=cli.parse_args()
    target=ROOT/'design/atlas/wakes'
    sizes=[]
    for key,pairs in VIEWS.items():
        folder=ROOT/'captures'/(args.tag+'-'+key)
        sizes.extend(export_frames(folder,target,pairs))
        print(key,len(pairs),'native frames',flush=True)
    print(f'{len(sizes)} native stills, {sum(sizes)/2**20:.1f} MiB')


if __name__=='__main__':
    main()
