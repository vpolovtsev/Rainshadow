"""[FICTIONAL] Game study. Preserve native stills from a complete Windows player run."""
from argparse import ArgumentParser

from road_proofs import export_frames, ROOT


PAIRS = [
    ('works', 'yard-works'),
    ('opening', 'yard-opening'),
    ('dispatch', 'yard-dispatch'),
    ('bay-display', 'yard-bay-display'),
    ('apron', 'way-apron'),
    ('convoy', 'way-convoy'),
    ('route', 'way-route'),
    ('return', 'way-return'),
    ('dock', 'dock-dock'),
    ('slide', 'dock-slide'),
    ('mark', 'rocket-mark'),
    ('crown', 'rocket-crown'),
    ('legs', 'rocket-legs'),
    ('below', 'rocket-below'),
    ('pad', 'pad-pad'),
    ('release', 'pad-release'),
    ('ignition', 'pad-ignition'),
    ('steam', 'pad-steam'),
    ('rise', 'pad-rise'),
    ('ascent', 'pad-ascent'),
    ('flight', 'pad-flight'),
    ('tower', 'trail-tower'),
    ('blast', 'trail-blast'),
    ('residual', 'trail-residual'),
    ('night', 'night-night'),
    ('clear', 'night-clear'),
    ('lights', 'night-lights'),
    ('midnight', 'night-midnight'),
]


if __name__ == '__main__':
    parser=ArgumentParser(description=__doc__)
    parser.add_argument('capture', help='name of the completed 4K run in captures')
    folder=ROOT/'design/atlas/spaceport'
    sizes=export_frames(ROOT/'captures'/parser.parse_args().capture,folder,PAIRS)
    print(f'{len(sizes)} native stills, {sum(sizes)/2**20:.1f} MiB')
