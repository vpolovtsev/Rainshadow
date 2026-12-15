"""[FICTIONAL] Collect unretouched GPU frames of the authored maps for the review page.

Run with two successful --districts inspection directories. The base only needs
the five aerial views. FFmpeg is used only for WebP encoding, with no filters.
"""
import argparse
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT/'design/atlas'
PLACES = ['Village','Forest','City','Desert','Tundra']


def inspect(path, final):
    log = (path/'run.txt').read_text(encoding='utf-8')
    if 'Native (1920.0, 1080.0)' not in log or 'END failures=0' not in log:
        raise ValueError(f'Incomplete native run in {path}')
    if 'seed 17091' not in log or 'HEADLESS' in log:
        raise ValueError(f'Use the standard replay seed in {path}')
    if final:
        for name in PLACES:
            if 'PASS Test shot reached the selected '+name+' wall' not in log:
                raise ValueError(f'No confirmed hit for {name}')
    return log


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before',type=Path,default=ROOT/'captures/districts-before53')
    parser.add_argument('--after',type=Path,default=ROOT/'captures/release53-districts')
    parser.add_argument('--ffmpeg',default=shutil.which('ffmpeg'))
    parser.add_argument('--only-before',action='store_true')
    args=parser.parse_args()
    encoder=args.ffmpeg or next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    first=inspect(args.before,False)
    last=inspect(args.after,True) if not args.only_before else ''
    DEST.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=ROOT/'.work') as temp:
        for name in PLACES:
            for view in (['before'] if args.only_before else ['before','plan','quarter','house','break','cut']):
                baseline=view=='before'
                label=('plan' if baseline else view)+'-'+name
                if not re.search('PASS frame '+re.escape(label)+r' \(1920, 1080\)',first if baseline else last):
                    raise ValueError(label+' was not captured at native size')
                path=(args.before if baseline else args.after)/(label+'.png')
                target=Path(temp)/(view+'-'+name+'.webp')
                subprocess.run([str(encoder),'-nostdin','-loglevel','error','-i',str(path),'-frames:v','1',
                                '-c:v','libwebp','-quality','84','-compression_level','4',str(target)],check=True)
                if target.stat().st_size<4096:
                    raise ValueError('Incomplete image '+target.name)
            print('Encoded',name,flush=True)
        for item in Path(temp).glob('*.webp'):
            item.replace(DEST/item.name)


if __name__=='__main__':
    main()
