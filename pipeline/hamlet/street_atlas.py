"""[FICTIONAL] City study, regional photographs and independent street reel.
python -B pipeline/hamlet/street_atlas.py release67
"""
from argparse import ArgumentParser
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[2]
PARTS = {'lamps': 87, 'release': 23, 'slack': 116, 'last': 123}
REGIONS = ['Village', 'Forest', 'City', 'Desert', 'Tundra']
STILLS = ('standing falling down arm rest both lit dark bow pair shattered daylight '
          'glass light span palette').split()
STILLS += [f'{view}-{region}' for view in ['marker', 'street'] for region in REGIONS]


def source(build, film=False):
    tag = 'film' if film else '2160'
    resolution = '(1920.0, 1080.0)' if film else '(3840.0, 2160.0)'
    path = ROOT / 'captures' / f'{build}-streets-{tag}'
    record = (path / 'run.txt').read_text(encoding='utf-8')
    for token in ('Native '+resolution, 'END failures=0', 'Packaged player', 'seed 17091'):
        if token not in record or 'FAIL ' in record or 'HEADLESS' in record:
            raise ValueError(f'{path} needs a successful player capture')
    for filename in ('console.out', 'engine.log'):
        log = (path / filename).read_text(encoding='utf-8', errors='replace')
        if re.search('ERROR:|WARNING:|Parse Error|crashed', log):
            raise ValueError(f'Check {path}/{filename}')
    return path


def movie(tool, input_dir, dest):
    out = dest / 'release.mp4'
    # Hold the unedited pre-contact game frame for one second before the flash.
    cmd = [tool, '-nostdin', '-loglevel', 'error', '-framerate', '30', '-i', str(input_dir / 'lit.png')]
    for part, n in PARTS.items():
        frames = sorted(p.name for p in (input_dir / part).glob('*.jpg'))
        if frames != [f'{i:04}.jpg' for i in range(n)]:
            raise ValueError(f'Incomplete timeline for {part}')
        cmd += ['-threads', '2', '-framerate', '30', '-i', str(input_dir / part / '%04d.jpg')]
    cmd += ['-filter_complex', '[0:v]format=yuv420p,tpad=stop_mode=clone:stop=29[still];'
            '[still][1:v][2:v][3:v][4:v]concat=n=5:v=1:a=0[film]',
            '-map', '[film]', '-an', '-pix_fmt', 'yuv420p', '-threads', '5',
            '-c:v', 'libx264', '-preset', 'slow', '-crf', '21', '-g', '30',
            '-force_key_frames', '0,1,3.9,8.533333', '-movflags', '+faststart', str(out)]
    subprocess.run(cmd, check=True)
    audit = subprocess.run([tool, '-nostdin', '-loglevel', 'error', '-xerror', '-threads', '3',
                            '-i', str(out), '-progress', 'pipe:1', '-nostats', '-f', 'null', '-'],
                           capture_output=True, text=True, check=True)
    n = int(re.findall(r'^frame=(\d+)$', audit.stdout, re.M)[-1])
    if n != 30+sum(PARTS.values()):
        raise ValueError(f'Unexpected street reel length {n}')
    print(out.name, n, 'frames', out.stat().st_size, 'bytes')


def stills(tool, input_dir, dest):
    for key in STILLS:
        subprocess.run([tool, '-nostdin', '-loglevel', 'error', '-i', str(input_dir / (key+'.png')),
                        '-frames:v', '1', '-c:v', 'libwebp', '-quality', '93', '-compression_level', '5',
                        '-threads', '2', str(dest / (key+'.webp'))], check=True)
    print(len(STILLS), 'full frame views')


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('build')
    parser.add_argument('--out', type=Path, default=ROOT / 'design/atlas/streets')
    args = parser.parse_args()
    tool = shutil.which('ffmpeg') or next((ROOT / '.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    args.out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=ROOT / '.work') as tmp:
        folder = Path(tmp)
        movie(tool, source(args.build, True), folder)
        stills(tool, source(args.build), folder)
        for file in folder.iterdir():
            file.replace(args.out / file.name)
