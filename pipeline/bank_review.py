"""[FICTIONAL] Match recorded sandbox impulses and a pair of ground studies.
These are complete player frames. The WebP copy retains the original dimensions.
"""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile

from street_review import ROOT, MODELS, validate

DEST=ROOT/'design/atlas/earth'
FRAMES={'saloon':8,'wagon':11,'van':15}
STILLS=('rim','clods','horizon')


def check_report(root):
    text=(root/'run.txt').read_text(encoding='utf-8')
    for token in ('Packaged player','seed 17091','END failures=0',
                  'Native (3840.0, 2160.0) scale 1.00, TAA false',
                  'PASS physical crater present',*('PASS frame '+key+' (3840, 2160)' for key in STILLS)):
        if token not in text:
            raise ValueError(f'{root} lacks {token}')


def build(older,revised,ground,next_ground,ffmpeg):
    if validate(older,True)!=validate(revised,True):
        raise ValueError('Sandbox car locations must match')
    with tempfile.TemporaryDirectory(dir=ROOT/'.work') as temp:
        stage=Path(temp)
        for road,bank,era in [(older,ground,'old'),(revised,next_ground,'new')]:
            check_report(bank)
            log=(road/'run.txt').read_text(encoding='utf-8')
            frames={key:bank/(key+'.png') for key in STILLS}
            for key in MODELS:
                if f'PASS after-{key} has a complete 30 Hz timeline' not in log:
                    raise ValueError('Missing fixed clock in '+str(road))
                frames[key]=road/('after-'+key)/f'{FRAMES[key]:04d}.jpg'
            for key,src in frames.items():
                dest=stage/f'{key}-{era}.webp'
                subprocess.run([ffmpeg,'-hide_banner','-loglevel','error','-nostdin','-n',
                                '-i',str(src),'-frames:v','1','-c:v','libwebp','-quality','95',
                                '-compression_level','5','-threads','2',str(dest)],check=True)
                data=dest.read_bytes()
                size=tuple(int.from_bytes(data[i:i+2],'little') for i in (26,28))
                want=(1920,1080) if key in MODELS else (3840,2160)
                if data[8:16]!=b'WEBPVP8 ' or size!=want: raise ValueError(str(dest))
                if era=='new' and data==(stage/f'{key}-old.webp').read_bytes():
                    raise ValueError('Identical pair '+key)
        DEST.mkdir(parents=True,exist_ok=True)
        for file in stage.glob('*.webp'):
            file.replace(DEST/file.name)
    print('Six matched ground pairs written to',DEST)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    for flag,folder in [('old','release56-film'),('new','release57-street'),
                        ('ground','before57-soil'),('next-ground','release57-soil')]:
        parser.add_argument('--'+flag,type=Path,default=ROOT/'captures'/folder)
    parser.add_argument('--ffmpeg',default=shutil.which('ffmpeg'))
    args=parser.parse_args()
    if not args.ffmpeg: parser.error('Specify --ffmpeg or put FFmpeg on PATH')
    build(args.old,args.new,args.ground,args.next_ground,args.ffmpeg)
