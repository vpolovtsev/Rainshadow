"""Encode direct in-game frame sequences from a successful inspection.
[FICTIONAL] The subjects and motion belong to the game. No audio, generated
in-between frames, editing speed changes or external artwork are added by this tool.
"""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1] / 'captures'
REELS = {
    'joiners': (30, [('trestle', 246), ('bench', 126), ('scaffold', 366)]),
    'bays': (30, [(phase + '-' + model, count) for model in ('estate', 'shop', 'lodge')
                  for phase, count in (('standing', 21), ('exposed', 145), ('gone', 132))]),
    'scrap': (30, [(phase + '-' + model, count) for model in ('tracked', 'carrier', 'service')
                   for phase, count in (('arrival', 16), ('crease', 18), ('fold', 18), ('fall', 112))]),
    'bankfall': (30, [('lift', 35), ('peel', 46), ('retire', 68), ('roots', 57), ('overlap', 112)]),
    'parked': (30, [(phase + '-' + model, count) for model in ('saloon', 'wagon', 'van')
                    for phase, count in (('before', 22), ('after', 89))]),
    'startle': (30, [(name+suffix, n) for name in ('crowd', 'paper', 'strap', 'side')
                      for suffix, n in (('-in', 16), ('', 83))]),
    'drill': (30, [('section', 152), ('side', 125), ('step', 106), ('turn', 101)]),
    'stride': (30, [('walk', 105), ('jog', 96), ('stop', 70)]),
}


def encode(name, reel, ffmpeg):
    if not re.fullmatch(r'[a-zA-Z0-9][a-zA-Z0-9_-]*', name):
        raise ValueError('Expected the name of a captures subdirectory')
    base = (ROOT / name).resolve(strict=True)
    if base.parent != ROOT.resolve():
        raise ValueError('Expected frames inside captures')
    log = (base / 'run.txt').read_text(encoding='utf-8')
    if not log.rstrip().endswith('END failures=0'):
        raise ValueError('An inspection must finish successfully before encoding')
    hz, sections = REELS[reel]
    inputs = []
    pins = []
    total = 0
    for index, (tag, count) in enumerate(sections):
        images = base / tag
        if (f'{tag} {count} frames' not in log or
                sorted(p.name for p in images.glob('*.jpg')) != [f'{j:04d}.jpg' for j in range(count)]):
            raise ValueError(f'Incomplete frame sequence in {tag}')
        inputs.extend(['-threads', '2', '-framerate', str(hz), '-start_number', '0',
                       '-i', str(images / '%04d.jpg')])
        pins.append(f'[{index}:v:0]')
        total += count
    graph = ''.join(pins) + f'concat=n={len(pins)}:v=1:a=0[cut]'
    dest = base / (reel + '.mp4')
    result = subprocess.run([ffmpeg, '-nostdin', '-hide_banner', '-loglevel', 'error', '-n',
                             *inputs, '-filter_complex_threads', '2', '-filter_complex', graph,
                             '-map', '[cut]', '-an', '-c:v', 'libx264', '-crf', '16', '-preset', 'medium',
                             '-pix_fmt', 'yuv420p', '-threads', '4', '-movflags', '+faststart',
                             '-progress', 'pipe:1', str(dest)], check=True, text=True, stdout=subprocess.PIPE)
    written = re.findall(r'^frame=\s*(\d+)', result.stdout, re.MULTILINE)
    if not written or int(written[-1]) != total:
        raise RuntimeError(f'Check the duration of {dest}')
    print(f'{dest}   {total} frames, {total / hz:.3f} s')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('reel', choices=REELS)
    parser.add_argument('name', help='The --name given to inspect_player.py')
    parser.add_argument('--ffmpeg', default=os.getenv('RAINSHADOW_FFMPEG') or shutil.which('ffmpeg'))
    args = parser.parse_args()
    if not args.ffmpeg:
        parser.error('Specify --ffmpeg or put FFmpeg with libx264 on PATH')
    encode(args.name, args.reel, args.ffmpeg)
