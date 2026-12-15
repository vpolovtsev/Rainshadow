"""[FICTIONAL] Publish the two 4K hand views per scene and the live crew reel.
python -B pipeline/hamlet/workwear_atlas.py release66
"""
from argparse import ArgumentParser
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory

from joinery_atlas import ROOT, FILM, check


def movie(tool, film, dest):
    check(film, film=True)
    out = dest / 'crew.mp4'
    cmd = [tool, '-nostdin', '-loglevel', 'error']
    for scene in FILM:
        cmd += ['-threads', '2', '-framerate', '30', '-i', str(film / scene / '%04d.jpg')]
    cmd += ['-filter_complex', '[0:v][1:v][2:v]concat=n=3:v=1:a=0[reel]',
            '-map', '[reel]', '-an', '-pix_fmt', 'yuv420p', '-threads', '6',
            '-c:v', 'libx264', '-preset', 'slow', '-crf', '24', '-maxrate', '9M', '-bufsize', '14M', '-g', '30',
            '-force_key_frames', '0,4.2,12.4', '-movflags', '+faststart', str(out)]
    subprocess.run(cmd, check=True)
    verify = subprocess.run([tool, '-nostdin', '-loglevel', 'error', '-xerror', '-threads', '3',
                             '-i', str(out), '-progress', 'pipe:1', '-nostats', '-f', 'null', '-'],
                            capture_output=True, text=True, check=True)
    n = int(re.findall(r'^frame=(\d+)$', verify.stdout, re.M)[-1])
    if n != sum(v[0] for v in FILM.values()):
        raise ValueError(f'Unexpected movie length {n}')
    print('crew.mp4', n, 'frames', out.stat().st_size, 'bytes')


def stills(tool, captures, dest):
    groups = {
        'lenses-2160': {k+'-clear': k+'-new' for k in ('seat', 'stroke', 'walk', 'place')},
        'tailoring-2160': {k:k for k in ('settled','crown','under','top','lifted','shelf','seat-board','empty')},
    }
    for name, items in groups.items():
        folder = captures(name)
        log = (folder / 'run.txt').read_text(encoding='utf8')
        if ('Native (3840.0, 2160.0)' not in log or 'END failures=0' not in log or 'seed 17091' not in log
                or 'HEADLESS' in log or 'Source project' in log or 'FAIL ' in log):
            raise ValueError(folder)
        for shot, filename in items.items():
            subprocess.run([tool, '-nostdin', '-loglevel', 'error', '-i', str(folder / (shot+'.png')),
                            '-frames:v', '1', '-c:v', 'libwebp', '-quality', '95', '-compression_level', '5',
                            '-threads', '2', str(dest / (filename+'.webp'))], check=True)


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('build')
    parser.add_argument('--movie-only', action='store_true')
    parser.add_argument('--out', type=Path, default=ROOT / 'design/atlas/workwear')
    args = parser.parse_args()
    encoder = shutil.which('ffmpeg') or next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    def source(name):
        return ROOT / 'captures' / (args.build + '-' + name)
    args.out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=ROOT/'.work') as tmp:
        dest = Path(tmp)
        movie(encoder, source('joiners-film'), dest)
        if not args.movie_only:
            stills(encoder, source, dest)
        for path in dest.iterdir():
            path.replace(args.out / path.name)
