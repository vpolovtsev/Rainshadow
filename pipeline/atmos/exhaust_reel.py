"""[FICTIONAL] Join the captured player frames with their own stereo recordings.

python -B pipeline/atmos/exhaust_reel.py release105
"""
from argparse import ArgumentParser
from pathlib import Path

from screen_reel import ROOT, assemble


TAKES = {
    'exhaust-film': [('mirage', 85), ('wash', 102), ('first', 67), ('second', 88), ('carry', 127), ('ruin', 93), ('convoy', 113), ('retreat', 116)],
    'exhaust-frost-film': [('mirage', 85), ('wash', 102), ('first', 67), ('second', 88), ('carry', 127), ('ruin', 93), ('convoy', 113), ('retreat', 116)]
}

CUT = [
    ('exhaust-film', 'mirage'),
    ('exhaust-film', 'wash'),
    ('exhaust-film', 'first'),
    ('exhaust-film', 'second'),
    ('exhaust-film', 'carry'),
    ('exhaust-film', 'convoy'),
    ('exhaust-film', 'retreat'),
    ('exhaust-frost-film', 'mirage'),
    ('exhaust-frost-film', 'carry'),
    ('exhaust-frost-film', 'ruin'),
    ('exhaust-frost-film', 'convoy')
]


if __name__=='__main__':
    args=ArgumentParser(description=__doc__)
    args.add_argument('tag')
    args.add_argument('--preview', type=Path, help='local preview from source player runs')
    config=args.parse_args()
    assemble(config.tag, config.preview or ROOT/'design/atlas/exhaust/heat.mp4',
             bool(config.preview), sessions=TAKES, cut=CUT, group='exhaust', bitrate=10000)
