"""[FICTIONAL] Join the captured player frames with their own stereo recordings.

python -B pipeline/atmos/whiteout_reel.py release104
"""
from argparse import ArgumentParser
from pathlib import Path

from screen_reel import ROOT, assemble


TAKES = {
    'whiteout-film': [('arm', 58), ('vent', 93), ('foot', 119), ('disperse', 87), ('merge', 109), ('high', 87), ('flash', 72), ('thin', 109)],
    'whiteout-night-film': [('arm', 58), ('vent', 93), ('foot', 119), ('disperse', 87), ('merge', 109), ('high', 87), ('flash', 72), ('thin', 109)],
    'whiteout-line-film': [('salvo', 91), ('cover', 112)]
}

CUT = [
    ('whiteout-film', 'arm'),
    ('whiteout-film', 'vent'),
    ('whiteout-film', 'foot'),
    ('whiteout-film', 'disperse'),
    ('whiteout-film', 'merge'),
    ('whiteout-film', 'high'),
    ('whiteout-film', 'flash'),
    ('whiteout-film', 'thin'),
    ('whiteout-line-film', 'salvo'),
    ('whiteout-line-film', 'cover'),
    ('whiteout-night-film', 'vent'),
    ('whiteout-night-film', 'disperse'),
    ('whiteout-night-film', 'merge'),
    ('whiteout-night-film', 'flash'),
    ('whiteout-night-film', 'thin')
]


if __name__=='__main__':
    args=ArgumentParser(description=__doc__)
    args.add_argument('tag')
    args.add_argument('--preview', type=Path, help='local preview from source player runs')
    config=args.parse_args()
    assemble(config.tag, config.preview or ROOT/'design/atlas/whiteout/light.mp4',
             bool(config.preview), sessions=TAKES, cut=CUT, group='whiteout',
             limits={('whiteout-film', 'thin'): 72, ('whiteout-night-film', 'thin'): 72})
