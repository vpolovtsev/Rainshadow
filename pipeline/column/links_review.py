"""[FICTIONAL] Rebuild the track study stills from native player captures."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from uuid import uuid4

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
KEYS = (20, 21, 22, 23, 30, 31, 32, 33)
STAGES = ('whole', 'hub', 'chip', 'flight', 'land', 'rest')


def collect(folder, names):
    report = (folder/'run.txt').read_text(encoding='utf8')
    if 'END failures=0' not in report or 'Packaged player' not in report:
        raise ValueError(f'Expected a complete Windows player replay in {folder}')
    for shot, dest in names:
        if 'PASS frame '+shot+' (3840, 2160)' not in report:
            raise ValueError(f'Missing full frame {shot}')
        yield folder/(shot+'.png'), dest+'.webp', shot != dest


def export(viewer, roads, out):
    views = ((f'{key}-{name}', f'{key}-{dest}') for key in KEYS for name, dest in (
        ('closed', 'old'), ('split', 'new'), ('hooks', 'hooks'), ('loose', 'loose'),
        ('shed', 'shed'), ('pins', 'pins')))
    clicks = ((f'{end}-{s}', f'{end}-{s}') for end in ('rear', 'front') for s in STAGES)
    work = [*collect(viewer, views), *collect(roads, clicks)]
    out.mkdir(parents=True, exist_ok=True)
    # Stage next to the final files so Windows keeps the atlas permissions.
    # A private temporary folder can leave moved images unreadable to the player.
    prefix = '.'+uuid4().hex+'-'
    try:
        def write(task):
            src, label, reduce = task
            with Image.open(src) as original:
                if original.size != (3840, 2160):
                    raise ValueError(src)
                image = original.convert('RGB')
            if reduce:
                image = image.resize((1920, 1080), Image.Resampling.LANCZOS)
            path = out/(prefix+label)
            image.save(path, quality=90, method=4)
            return path
        with ThreadPoolExecutor(max_workers=3) as pool:
            paths = list(pool.map(write, work))
        print(len(paths), 'frames', sum(p.stat().st_size for p in paths), 'bytes')
        for name in paths:
            name.replace(out/name.name.removeprefix(prefix))
    finally:
        for _, label, _ in work:
            (out/(prefix+label)).unlink(missing_ok=True)


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('viewer', type=Path)
    parser.add_argument('roads', type=Path)
    parser.add_argument('--out', type=Path, default=ROOT/'design/atlas/links')
    args = parser.parse_args()
    export(args.viewer, args.roads, args.out)
