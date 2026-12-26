"""[FICTIONAL] Preserve native player exposures and their frame numbers."""
import argparse
import re

from field_reel import REELS
from road_proofs import export_frames, ROOT

DETAIL = 'rifle0 rifle1 rifle2 rifle3 roof tank battery'.split()
FIELD = 'section car main high rack'.split()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('prefix', help='capture name before the three preset suffixes')
    parser.add_argument('--field', help='alternate packaged field pass if retaken')
    args = parser.parse_args()
    folder = ROOT/'design/atlas/reports'

    def take(key):
        return ROOT/'captures'/(args.prefix+'-'+key)

    close = [name+'-'+stage for name in DETAIL for stage in ('flash', 'trail', 'smoke')]
    lanes = [name+'-'+stage for name in FIELD for stage in ('release', 'flight', 'plume')]
    sizes = export_frames(take('reports-2160'), folder,
                          [(n,n) for n in close]+[('controls','rifle0-keys')])
    field = ROOT/'captures'/args.field if args.field else take('firing-line-2160')
    sizes += export_frames(field, folder, [(n,n) for n in lanes])
    log = (take('reports-film')/'run.txt').read_text(encoding='utf8')
    assert 'Packaged player' in log and log.rstrip().endswith('END failures=0')
    count = 0
    for name, span in REELS['reports'][1]:
        match = re.search(rf'TAKE {name} engine frames [^\n]+\n[^\n]*First streak (\d+)', log)
        assert match, name
        hit = int(match[1])
        assert 0 < hit < span, (name, hit)
        print(name, count, 'release', count+hit)
        count += span
    print(len(sizes), 'frames', sum(sizes), 'bytes. Movie length', count)


if __name__ == '__main__':
    main()
