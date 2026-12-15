"""[FICTIONAL] Check a native capture and encode its stills and reel."""
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]

def source(build, study, film=False, *, packaged=True):
    tag = 'film' if film else '2160'
    resolution = '(1920.0, 1080.0)' if film else '(3840.0, 2160.0)'
    path = ROOT / 'captures' / f'{build}-{study}-{tag}'
    record = (path / 'run.txt').read_text(encoding='utf-8')
    player = "Packaged player" if packaged else "Source project"
    for token in ('Native '+resolution, 'END failures=0', player, 'seed 17091'):
        if token not in record or 'FAIL ' in record or 'HEADLESS' in record:
            raise ValueError(f'{path} needs a successful player capture')
    for filename in ('console.out', 'engine.log'):
        log = (path / filename).read_text(encoding='utf-8', errors='replace')
        if re.search('ERROR:|WARNING:|Parse Error|crashed', log):
            raise ValueError(f'Check {path}/{filename}')
    return path


def movie(tool, input_dir, out, *, lead, parts, keyframes):
    if any(k < 0 or k >= 30+sum(parts.values()) for k in keyframes):
        raise ValueError('Chapter outside the replay')
    times = ','.join(f'{k / 30:.6f}' for k in keyframes)
    # Hold the unedited pre-contact game frame for one second before the flash.
    cmd = [tool, '-nostdin', '-loglevel', 'error', '-framerate', '30', '-i', str(input_dir / (lead+'.png'))]
    for part, n in parts.items():
        frames = sorted(p.name for p in (input_dir / part).glob('*.jpg'))
        if frames != [f'{i:04}.jpg' for i in range(n)]:
            raise ValueError(f'Incomplete timeline for {part}')
        cmd += ['-threads', '2', '-framerate', '30', '-i', str(input_dir / part / '%04d.jpg')]
    streams = ''.join(f'[{i+1}:v]' for i in range(len(parts)))
    cmd += ['-filter_complex', '[0:v]format=yuv420p,tpad=stop_mode=clone:stop=29[still];'
            f'[still]{streams}concat=n={len(parts)+1}:v=1:a=0[film]',
            '-map', '[film]', '-an', '-pix_fmt', 'yuv420p', '-threads', '5',
            '-c:v', 'libx264', '-preset', 'slow', '-crf', '21', '-g', '30',
            '-force_key_frames', times, '-movflags', '+faststart', str(out)]
    subprocess.run(cmd, check=True)
    audit = subprocess.run([tool, '-nostdin', '-loglevel', 'error', '-xerror', '-threads', '3',
                            '-i', str(out), '-progress', 'pipe:1', '-nostats', '-f', 'null', '-'],
                           capture_output=True, text=True, check=True)
    n = int(re.findall(r'^frame=(\d+)$', audit.stdout, re.M)[-1])
    if n != 30+sum(parts.values()):
        raise ValueError(f'Unexpected replay length {n}')
    print(out.name, n, 'frames', out.stat().st_size, 'bytes')


def stills(tool, input_dir, dest, keys, suffix=''):
    for key in keys:
        img = input_dir / (key+'.png')
        with img.open('rb') as f:
            header = f.read(24)
        if [int.from_bytes(header[k:k+4], 'big') for k in [16, 20]] != [3840, 2160]:
            raise ValueError(f'Expected native 4K at {img}')
        subprocess.run([tool, '-nostdin', '-loglevel', 'error', '-i', str(img),
                        '-frames:v', '1', '-c:v', 'libwebp', '-quality', '93', '-compression_level', '5',
                        '-threads', '2', str(dest / (key+suffix+'.webp'))], check=True)
    print(len(keys), 'full frame views')
