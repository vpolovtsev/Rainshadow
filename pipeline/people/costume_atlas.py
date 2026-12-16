"""[FICTIONAL] Package two matched sets of native captures and the current
moving study without retiming. Folders contain only original game frames.
"""
from pathlib import Path
from argparse import ArgumentParser
from PIL import Image
import os
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[2]
DEST=ROOT/'design/atlas/costume'
KEYS=['look%d%s'%(i,k) for k in ('','-step') for i in range(4)]+['look0-group']
EXTRA=['look%d-%s'%(i,k) for i in range(4) for k in ('near','high','low','chest')]+['case']


def still(src,key,name):
    with Image.open(src/(key+'.png')) as image:
        assert image.size==(3840,2160),key
        image.convert('RGB').save(DEST/(name+'.webp'),quality=92,method=4)


def movie(folder):
    bundled=next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'),None)
    tool=os.environ.get('FFMPEG') or bundled or shutil.which('ffmpeg')
    if not tool:
        raise ValueError('Set FFMPEG to the local encoder')
    with tempfile.TemporaryDirectory(dir=ROOT/'.work') as tmp:
        frame=0
        for i in range(4):
            for n in range(76):
                src=folder/('look%d'%i)/('%04d.jpg'%n)
                dst=Path(tmp)/('%04d.jpg'%frame)
                with Image.open(src) as im: assert im.size==(1920,1080)
                try:
                    os.link(src,dst)
                except OSError:
                    shutil.copyfile(src,dst)
                frame+=1
        subprocess.run([tool,'-hide_banner','-loglevel','error','-y','-framerate','30',
            '-i',str(Path(tmp)/'%04d.jpg'),'-an','-vf','scale=in_range=full:out_range=tv,format=yuv420p',
            '-c:v','libx264','-threads','5','-preset','slow','-crf','15','-g','76',
            '-force_key_frames','expr:gte(n,n_forced*76)','-movflags','+faststart',str(DEST/'carried.mp4')],check=True)
        print(frame,'frames at 30 fps')


def main():
    parser=ArgumentParser()
    parser.add_argument('--earlier',type=Path)
    parser.add_argument('--current',type=Path)
    parser.add_argument('--motion',type=Path)
    args=parser.parse_args()
    if not any(vars(args).values()): parser.error('Select one or more capture folders')
    DEST.mkdir(parents=True,exist_ok=True)
    for src,tag in ((args.earlier,'-old'),(args.current,'-new')):
        if not src: continue
        for key in KEYS: still(src,key,key+tag)
        if src==args.current:
            for key in EXTRA: still(src,key,key)
        print('Converted',src,flush=True)
    if args.motion: movie(args.motion)


if __name__=='__main__':
    main()
