"""[FICTIONAL] Acquire only the pinned Poly Haven CC0 field art used by bake.py."""
import hashlib
import json
from pathlib import Path, PurePosixPath
from urllib.request import Request, urlopen
from urllib.parse import urlsplit
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
WORK = ROOT / '.work/cover98'
LIB = WORK / 'sources'
MANIFEST = json.loads((HERE / 'inputs.json').read_text(encoding='utf-8'))
SOURCES = [item['id'] for item in MANIFEST['items']]


def valid(data, size, digest):
    return len(data) == size and hashlib.sha256(data).hexdigest() == digest


def fetch():
    count = 0
    for item in MANIFEST['items']:
        name = item['id']
        print(name, flush=True)
        for key, url, size, digest in item['files']:
            path = (LIB / name / PurePosixPath(key)).resolve()
            parts = urlsplit(url)
            if not (path.is_relative_to(LIB.resolve()) and parts.scheme == 'https'
                    and parts.netloc == 'dl.polyhaven.org' and parts.path.startswith('/file/ph-assets/')):
                raise ValueError(key)
            count += 1
            if path.is_file() and valid(path.read_bytes(), size, digest):
                continue
            for attempt in range(3):
                try:
                    request = Request(url, headers={'User-Agent': 'Rainshadow field asset builder'})
                    with urlopen(request, timeout=90) as response:
                        data = response.read(size + 1)
                    if not valid(data, size, digest):
                        raise ValueError('Unexpected size or digest for ' + key)
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_bytes(data)
                    break
                except (OSError, ValueError):
                    if attempt == 2:
                        raise
                    time.sleep(3 * (attempt + 1))
    print('Verified', count, 'source files')


if __name__ == '__main__':
    fetch()
