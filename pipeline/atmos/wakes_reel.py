"""[FICTIONAL] Join the captured player frames with their own stereo recordings.

python -B pipeline/atmos/wakes_reel.py release103
"""
from argparse import ArgumentParser
from pathlib import Path

from screen_reel import ROOT, assemble


TAKES = {
    'wakes-film': [('shoulder', 97), ('tail', 88), ('impact', 53), ('reverse', 119), ('tyres', 118), ('heel', 93)],
    'wakes-cold-film': [('shoulder', 97), ('tail', 88), ('tyres', 118), ('heel', 93)],
    'wakes-wet-film': [('shoulder', 97), ('tail', 88)],
    'wakes-rotor-film': [('rotor', 131), ('landing', 138)],
    'wakes-convoy-film': [('column', 124)]
}

CUT = [
    ('wakes-film', 'shoulder'),
    ('wakes-film', 'tail'),
    ('wakes-film', 'impact'),
    ('wakes-film', 'reverse'),
    ('wakes-film', 'tyres'),
    ('wakes-film', 'heel'),
    ('wakes-wet-film', 'shoulder'),
    ('wakes-cold-film', 'tail'),
    ('wakes-cold-film', 'tyres'),
    ('wakes-cold-film', 'heel'),
    ('wakes-convoy-film', 'column'),
    ('wakes-rotor-film', 'rotor'),
    ('wakes-rotor-film', 'landing')
]


if __name__=='__main__':
    args=ArgumentParser(description=__doc__)
    args.add_argument('tag')
    args.add_argument('--preview', type=Path, help='local preview from source player runs')
    config=args.parse_args()
    assemble(config.tag, config.preview or ROOT/'design/atlas/wakes/ground.mp4',
             bool(config.preview), sessions=TAKES, cut=CUT, group='wakes')
