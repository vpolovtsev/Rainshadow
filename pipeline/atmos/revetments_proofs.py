"""[FICTIONAL] Game study. Preserve native stills from a complete Windows player run."""
from argparse import ArgumentParser

from road_proofs import export_frames, ROOT


PAIRS = [
    ('stake', 'work-stake'),
    ('dig', 'work-dig'),
    ('lining', 'work-lining'),
    ('open', 'work-open'),
    ('plan', 'timber-plan'),
    ('ramp', 'timber-ramp'),
    ('boards', 'timber-boards'),
    ('approach', 'section-approach'),
    ('step', 'section-step'),
    ('file', 'section-file'),
    ('muster', 'section-muster'),
    ('inside', 'watch-inside'),
    ('watch', 'watch-watch'),
    ('selected', 'watch-selected'),
    ('ordering', 'watch-ordering'),
    ('bags', 'crest-bags'),
    ('raised', 'crest-raised'),
    ('fortified', 'crest-fortified'),
    ('elbow', 'crest-elbow'),
    ('sight', 'report-sight'),
    ('gutter', 'report-gutter'),
    ('rifle', 'report-rifle'),
    ('smoke', 'report-smoke'),
    ('leaving', 'returning-leaving'),
    ('empty', 'returning-empty'),
    ('relief', 'returning-relief'),
    ('fallen', 'ground-fallen'),
    ('worn', 'ground-worn'),
    ('collapse', 'ground-collapse'),
    ('ruin', 'ground-ruin'),
    ('scar', 'ground-scar'),
]


if __name__ == '__main__':
    parser=ArgumentParser(description=__doc__)
    parser.add_argument('capture', help='name of the completed 4K run in captures')
    folder=ROOT/'design/atlas/revetments'
    sizes=export_frames(ROOT/'captures'/parser.parse_args().capture,folder,PAIRS)
    print(f'{len(sizes)} native stills, {sum(sizes)/2**20:.1f} MiB')
