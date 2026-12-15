"""[FICTIONAL] Compare two complete five-map vegetation replays offline.

Check the replay headers, times, grade-selected sites and native sizes before
encoding the unfiltered frames. The cameras in the two builds must match.
"""
import argparse
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT / 'design/atlas/verges'
PLACES = ['Village', 'Forest', 'City', 'Desert', 'Tundra']
LENSES = ['close', 'road', 'wide']


def check(path):
    run = (path / 'run.txt').read_text(encoding='utf8')
    header = 'Native (1920.0, 1080.0) scale 1.00, TAA false, seed 17091, MSAA 1'
    if header not in run or 'HEADLESS' in run or not run.rstrip().endswith('END failures=0'):
        raise ValueError(f'Expected a completed 1080p High run in {path}')
    for file in ['console.out', 'engine.log']:
        result = (path / file).read_text(encoding='utf8', errors='replace')
        if re.search('ERROR:|WARNING:|Invalid call|Parser Error', result):
            raise ValueError(f'Check {path / file}')
    sites = []
    for place in PLACES:
        location = re.search(r'^[\d.]+  Verge ' + place + r' .*$', run, re.M)
        if location is None or 'PASS Map time held through ' + place not in run:
            raise ValueError(f'No held site for {place}')
        sites.append(location[0])
        for view in LENSES:
            label = view + '-' + place
            if 'PASS frame ' + label + ' (1920, 1080)' not in run:
                raise ValueError(f'No frame {label}')
            with (path / (label + '.png')).open('rb') as handle:
                meta = handle.read(24)
            if meta[:8] != b'\x89PNG\r\n\x1a\n' or struct.unpack('>2I', meta[16:]) != (1920, 1080):
                raise ValueError(f'Native frame required for {label}')
    return sites


def main():
    cmd = argparse.ArgumentParser(description=__doc__)
    cmd.add_argument('--before', type=Path, default=ROOT / 'captures/release62b-meadow')
    cmd.add_argument('--after', type=Path, default=ROOT / 'captures/release63-meadow')
    cmd.add_argument('--ffmpeg', default=shutil.which('ffmpeg'))
    args = cmd.parse_args()
    if check(args.before) != check(args.after):
        raise ValueError('Sites or times differ')
    encoder = args.ffmpeg or next((ROOT / '.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    DEST.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=ROOT / '.work') as tmp:
        for view in LENSES:
            for place in PLACES:
                label = view + '-' + place
                for suffix, source in [('old', args.before), ('new', args.after)]:
                    frame = source / (label + '.png')
                    target = Path(tmp) / f'{label}-{suffix}.webp'
                    subprocess.run([str(encoder), '-nostdin', '-loglevel', 'error', '-i', str(frame),
                                    '-frames:v', '1', '-c:v', 'libwebp', '-quality', '95',
                                    '-compression_level', '5', '-threads', '2', str(target)], check=True)
                    if target.stat().st_size < 4096:
                        raise ValueError('Incomplete image ' + target.name)
                print('Encoded pair', label, flush=True)
        for item in Path(tmp).glob('*.webp'):
            item.replace(DEST / item.name)


if __name__ == '__main__':
    main()
