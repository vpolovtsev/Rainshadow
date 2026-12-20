"""[FICTIONAL] Export full player frames or matched pairs for a review."""
from concurrent.futures import ThreadPoolExecutor
from uuid import uuid4

from PIL import Image


def collect(folder, names):
    report = (folder/'run.txt').read_text(encoding='utf8')
    if 'END failures=0' not in report or 'Packaged player' not in report:
        raise ValueError(f'Expected a complete Windows player replay in {folder}')
    for shot, dest in names:
        if 'PASS frame '+shot+' (3840, 2160)' not in report:
            raise ValueError(f'Missing full frame {shot}')
        yield folder/(shot+'.png'), dest+'.webp', dest.endswith(('-old', '-new'))


def publish(work, out):
    work = list(work)
    if not work or len({label for _, label, _ in work}) != len(work):
        raise ValueError('Expected distinct frame names')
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
