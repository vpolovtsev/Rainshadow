"""[FICTIONAL] Archive paired native street captures for the field atlas.
The two runs use the same seeded plots and lens commands. Different geometry
can change the final click coordinates and therefore the hole in the ground.
"""
import argparse
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

from PIL import Image, ImageChops

ROOT=Path(__file__).resolve().parents[1]
DEST=ROOT/'design/atlas/street'
MODELS=['saloon','wagon','van']
SCENES=['nose','rear','shell']


def validate(path,packaged):
    report=(path/'run.txt').read_text(encoding='utf-8')
    checks=['Native (1920.0, 1080.0) scale 1.00, TAA false','seed 17091','END failures=0']
    if packaged: checks.append('Packaged player')
    for key in MODELS:
        checks.extend(['PASS Sandbox pick reaches '+key,'PASS Sandbox clears '+key])
        checks.extend('PASS frame '+v+'-'+key+' (1920, 1080)' for v in SCENES)
        if packaged: checks.append('PASS Crumpled body and separate broken glass for '+key)
    for token in checks:
        if token not in report:
            raise ValueError(f'Missing {token} in {path}')
    locations=re.findall(r'Body (\w+) at (\(.*?\)), side (-?[.\d]+)',report)
    if len(locations)!=len(MODELS): raise ValueError('Missing camera records')
    return locations


def build(old,new,ffmpeg):
    if validate(old,False)!=validate(new,True):
        raise ValueError('Cannot compare cars at different locations')
    with tempfile.TemporaryDirectory(dir=ROOT/'.work') as working:
        staging=Path(working)
        for key in MODELS:
            for scene in SCENES:
                name=f'{scene}-{key}'
                before=None
                for folder,label in [(old,'old'),(new,'new')]:
                    src=folder/(name+'.png')
                    with Image.open(src) as im:
                        if im.size!=(1920,1080): raise ValueError('Expected 1080p native captures')
                        current=im.convert('RGB')
                        if before and not ImageChops.difference(before,current).getbbox():
                            raise ValueError('Same scene on both sides of comparison')
                        before=current
                    dest=staging/f'{name}-{label}.webp'
                    subprocess.run([ffmpeg,'-hide_banner','-nostdin','-loglevel','error','-n',
                                    '-i',str(src),'-frames:v','1','-c:v','libwebp','-quality','95',
                                    '-compression_level','5','-threads','2',str(dest)],check=True)
        DEST.mkdir(parents=True,exist_ok=True)
        for path in staging.glob('*.webp'):
            path.replace(DEST/path.name)
    print('Nine matched street pairs written to',DEST)


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--old',type=Path,default=ROOT/'captures/before56-street')
    cli.add_argument('--new',type=Path,default=ROOT/'captures/release56-parked')
    cli.add_argument('--ffmpeg',default=shutil.which('ffmpeg'))
    args=cli.parse_args()
    if not args.ffmpeg: cli.error('Specify --ffmpeg or place FFmpeg on PATH')
    build(args.old,args.new,args.ffmpeg)
