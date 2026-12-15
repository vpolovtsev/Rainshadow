"""[FICTIONAL] Publish the field atlas comparison from two successful pairs
of local 1080p Godot replays. Both halves of each video share one frame time.
The earlier movie needs the matching seed and layout. The earlier stills
need the --deposits inspection from this revision in the older source.
"""
from argparse import ArgumentParser
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory

ROOT=Path(__file__).resolve().parents[2]
FILM={'estate':('exposed',32),'shop':('gone',34),'lodge':('exposed',27)}
CUTS=[('standing',21),('exposed',145),('gone',104)]
STILLS=['front-estate','full-estate','full-shop','front-works','full-works','front-timber',
        'full-lodge','front-adobe','full-chapel']


def check(folder,film):
    report=(folder/'run.txt').read_text(encoding='utf-8')
    for line in ['Native (1920.0, 1080.0)','seed 17091','END failures=0','PASS All building stages']:
        if line not in report:
            raise ValueError(f'{line} missing from {folder}')
    if 'HEADLESS' in report or 'FAIL ' in report:
        raise ValueError(folder)
    if film:
        for key in FILM:
            for stage,n in CUTS:
                label=stage+'-'+key
                if f'PASS {label} has a complete 30 Hz timeline' not in report:
                    raise ValueError(f'{folder} lacks {label}')
                if sorted((folder/label).glob('*.jpg'))!=[folder/label/f'{i:04}.jpg' for i in range(n)]:
                    raise ValueError(f'Broken sequence {folder/label}')
    else:
        for label in STILLS:
            if f'PASS frame {label} (1920, 1080)' not in report:
                raise ValueError(f'{folder} lacks {label}')
    return re.findall(r'PASS Clear lot for .*',report)


def encode(encoder,folder,earlier,revised,key,parts=None):
    # Concatenate the original frames. The two simultaneous camera views
    # share a single decoder, so scrubbing cannot introduce phase drift.
    cmd=[encoder,'-nostdin','-loglevel','error','-filter_complex_threads','3']
    parts=parts or [(stage+'-'+key,n) for stage,n in CUTS]
    count=len(parts)
    graph=[]
    for j,run in enumerate((earlier,revised)):
        for stage,_ in parts:
            cmd+=['-threads','2','-framerate','30','-i',str(run/stage/'%04d.jpg')]
        inputs=''.join(f'[{i}:v]' for i in range(j*count,(j+1)*count))
        graph.append(inputs+f'concat=n={count}:v=1:a=0,scale=1280:720:flags=lanczos,setsar=1[strip{j}]')
    graph.append('[strip0][strip1]hstack=inputs=2[pair]')
    video=folder/(key+'.mp4')
    cmd+=['-filter_complex',';'.join(graph),'-map','[pair]','-an','-pix_fmt','yuv420p',
          '-threads','6','-c:v','libx264','-preset','slow','-g','30','-crf','24','-r','30',
          '-movflags','+faststart',str(video)]
    subprocess.run(cmd,check=True)
    result=subprocess.run([encoder,'-nostdin','-loglevel','error','-xerror','-threads','3',
                           '-i',str(video),'-progress','pipe:1','-nostats','-f','null','-'],
                          capture_output=True,text=True,check=True)
    counts=re.findall(r'^frame=(\d+)$',result.stdout,re.M)
    if not counts or int(counts[-1])!=sum(n for _,n in parts):
        raise ValueError(f'Unexpected length {counts} {video}')
    print(key,counts[-1],'paired frames',video.stat().st_size,'bytes',flush=True)


def main():
    parser=ArgumentParser(description=__doc__)
    for name,default in [('old_movie','release61-bays-film'),('new_movie','release62-bays-film'),
                         ('old_stills','before62-deposits'),('new_stills','release62-deposits')]:
        parser.add_argument('--'+name.replace('_','-'),type=Path,default=ROOT/'captures'/default)
    parser.add_argument('--out',type=Path,default=ROOT/'design/atlas/fall')
    parser.add_argument('--ffmpeg',default=shutil.which('ffmpeg'))
    args=parser.parse_args()
    encoder=args.ffmpeg or next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    for a,b,film in [(args.old_movie,args.new_movie,True),(args.old_stills,args.new_stills,False)]:
        left,right=check(a,film),check(b,film)
        if left!=right or len(left)!=(3 if film else 17):
            raise ValueError(f'Mismatched sites {a} {b}')
    args.out.mkdir(parents=True,exist_ok=True)
    with TemporaryDirectory(dir=ROOT/'.work') as tmp:
        dest=Path(tmp)
        for name,video,photos in [('old',args.old_movie,args.old_stills),('new',args.new_movie,args.new_stills)]:
            sources={key:photos/(key+'.png') for key in STILLS}
            for key,(stage,i) in FILM.items():
                sources[key]=video/(stage+'-'+key)/f'{i:04}.jpg'
            for key,source in sources.items():
                out=dest/f'{key}-{name}.webp'
                subprocess.run([encoder,'-nostdin','-loglevel','error','-i',str(source),'-frames:v','1',
                                '-c:v','libwebp','-quality','86','-compression_level','4',str(out)],check=True)
                if out.stat().st_size<4096: raise ValueError(out)
            print(name,len(sources),'native frames',flush=True)
        for key in FILM: encode(encoder,dest,args.old_movie,args.new_movie,key)
        for path in dest.iterdir(): path.replace(args.out/path.name)


if __name__=='__main__':
    main()
