"""[FICTIONAL] Publish exact frames from a native paired lighting replay.

Uses Pillow only to compare decoded pixels. FFmpeg writes lossless RGB WebPs.
The original PNGs, clean exposure and field log stay in captures.
"""
from pathlib import Path
import argparse
import re
import shutil
import subprocess
import tempfile
from PIL import Image, ImageChops

ROOT=Path(__file__).resolve().parents[1]
DEST=ROOT/'design/atlas/light'
VIEWS=('arrival','passing','road','facade','breach','sample')


def read(path):
    with Image.open(path) as raw:
        if raw.size!=(1920,1080): raise ValueError(f'Unexpected resolution in {path}')
        return raw.convert('RGB')


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('run',nargs='?',type=Path,default=ROOT/'captures/release54-gloss')
    parser.add_argument('--ffmpeg',default=shutil.which('ffmpeg'))
    args=parser.parse_args()
    exe=args.ffmpeg or next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    trace=(args.run/'run.txt').read_text(encoding='utf-8')
    for token in ('Packaged player','Native (1920.0, 1080.0) scale 1.00, TAA false','seed 17091',
                  'PASS Gloss test card outside the camera','PASS Removing the off-screen card restores the sky',
                  'PASS Gloss scene has a breached shell','END failures=0'):
        if token not in trace: raise ValueError('Missing '+token)
    with tempfile.TemporaryDirectory(dir=ROOT/'.work') as scratch:
        for view in VIEWS:
            files={key:args.run/f'{view}-{key}.png' for key in ('screen','hybrid','control')}
            screen=read(files['screen'])
            hybrid=read(files['hybrid'])
            control=read(files['control'])
            if view!='sample':
                if ImageChops.difference(screen,control).getbbox():
                    raise ValueError('Camera or simulation moved during '+view)
                if not re.search('PASS Hybrid image changed [0-9]+ of 32400 samples in '+view+', control drift 0',trace):
                    raise ValueError('Driver check missing for '+view)
            delta=ImageChops.difference(screen,hybrid)
            if max(v[1] for v in delta.getextrema())<8: raise ValueError('No visible change on '+view)
            for key in ('screen','hybrid'):
                out=Path(scratch)/f'{view}-{key}.webp'
                subprocess.run([str(exe),'-hide_banner','-nostdin','-loglevel','error','-i',str(files[key]),
                        '-frames:v','1','-pix_fmt','bgra','-c:v','libwebp','-lossless','1','-compression_level','4',str(out)],check=True)
                if ImageChops.difference(read(files[key]),read(out)).getbbox(): raise ValueError(out.name)
            print('Verified',view,flush=True)
        DEST.mkdir(parents=True,exist_ok=True)
        for file in Path(scratch).glob('*.webp'): file.replace(DEST/file.name)


if __name__=='__main__':
    main()
