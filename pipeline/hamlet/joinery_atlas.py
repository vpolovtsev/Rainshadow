"""[FICTIONAL] Pair the three fixed crew cameras and publish native stills.

Run after the joiners and joiners-film captures from two Windows players.
The extra 4K detail views use only the newer player and its two new lenses.
"""
from argparse import ArgumentParser
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

from fall_atlas import ROOT, encode

# First frame is exposed 1/30 s after the listed initial worksite clock.
FILM={'bench':(126,0.767,7),'trestle':(246,0.,78),'scaffold':(366,2.1,218)}
STILLS=['bench-a','bench-c','bench-f','collect','carry','deliver','climb','guide','release']
DETAIL=['bench-controls','seat','stroke','pickup','walk','place']


def check(folder,film=False,detail=False):
    report=(folder/'run.txt').read_text(encoding='utf-8')
    size=(3840,2160) if detail else (1920,1080)
    for line in [f'Native ({size[0]}.0, {size[1]}.0)','seed 17091','END failures=0',
                 'PASS Both ground workers and a deck hand','PASS Crew playback holds']:
        if line not in report: raise ValueError(f'{line} missing from {folder}')
    if 'HEADLESS' in report or 'FAIL ' in report or 'Source project' in report:
        raise ValueError(folder)
    for key,(count,start,_) in FILM.items():
        if f'{key} from {start:.3f} to {start+count/30:.3f}' not in report:
            raise ValueError(f'{folder} incorrect time for {key}')
        if film and sorted((folder/key).glob('*.jpg'))!=[folder/key/f'{i:04}.jpg' for i in range(count)]:
            raise ValueError(f'Incomplete {folder/key}')
    if not film:
        for label in DETAIL if detail else STILLS:
            if f'PASS frame {label} {size}' not in report:
                raise ValueError(f'{folder} lacks {label}')


def image(encoder,source,dest):
    subprocess.run([encoder,'-nostdin','-loglevel','error','-i',str(source),'-frames:v','1',
                    '-c:v','libwebp','-quality','86','-compression_level','4',str(dest)],check=True)
    if dest.stat().st_size<4096: raise ValueError(dest)


def main():
    parser=ArgumentParser(description=__doc__)
    parser.add_argument('--before',default='release63')
    parser.add_argument('--after',default='release64')
    parser.add_argument('--out',type=Path,default=ROOT/'design/atlas/joinery')
    parser.add_argument('--ffmpeg',default=shutil.which('ffmpeg'))
    args=parser.parse_args()
    if args.before==args.after: raise ValueError('Select two builds')
    encoder=args.ffmpeg or next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    def capture(prefix,suffix=''):
        return ROOT/'captures'/(prefix+'-joiners'+suffix)
    args.out.mkdir(parents=True,exist_ok=True)
    with TemporaryDirectory(dir=ROOT/'.work') as tmp:
        dest=Path(tmp)
        for tag,build in [('old',args.before),('new',args.after)]:
            still,film=capture(build),capture(build,'-film')
            check(still)
            check(film,film=True)
            for key in STILLS:
                image(encoder,still/(key+'.png'),dest/f'{key}-{tag}.webp')
            for key,(_,_,frame) in FILM.items():
                image(encoder,film/key/f'{frame:04}.jpg',dest/f'{key}-{tag}.webp')
        detailed=capture(args.after,'-2160')
        check(detailed,detail=True)
        for key in DETAIL:
            image(encoder,detailed/(key+'.png'),dest/f'{key}.webp')
        for key,(n,_,_) in FILM.items():
            encode(encoder,dest,capture(args.before,'-film'),capture(args.after,'-film'),key,[(key,n)])
        for path in dest.iterdir(): path.replace(args.out/path.name)


if __name__=='__main__':
    main()
