"""[FICTIONAL] Cut a silent review reel from two recorded game fixtures.
Motion from the damage test plays at the recorded rate. Stills from the later
soil test are separate views. Never use this export as a performance sample.
"""
import argparse
from pathlib import Path
import re
import subprocess
import cv2

ROOT = Path(__file__).resolve().parents[1]
FPS = 30
SIZE = (1920,1080)
# (folder, sample, duration). None denotes the full recorded frame sequence.
SHOTS = [
    (0, '10-ground', .7), (0, 'earth', None), (0, '11-cut', .6), (0, '13-settled', 1.),
    (1, 'plan', 1.1), (1, 'rim', 1.5), (1, 'clods', 1.5), (1, 'horizon', 1.3),
    (0, '20-clean', 1.), *((0, f'strike{i}', None) for i in range(4)),
    (0, '21-hit', .7), (0, 'wreck', None), (0, '22-wreck', .8),
    (0, '30-whole', 1.), (0, 'breach', None), (0, '31-breach', .9),
    (0, 'collapse', None), (0, '33-settled', 1.8),
]


def main():
    options=argparse.ArgumentParser(description=__doc__)
    options.add_argument('--damage',default='damage19b')
    options.add_argument('--soil',default='soil-c3')
    options.add_argument('--output',default='field-review')
    args=options.parse_args()
    folders=[ROOT/'captures'/name for name in [args.damage,args.soil]]
    out=ROOT/'captures'/args.output
    out.mkdir(parents=True,exist_ok=True)
    logs=[(d/'run.txt').read_text(encoding='utf8') for d in folders]
    assert all('END failures=0' in s and 'Native' in s and 'HEADLESS' not in s for s in logs)
    ffmpeg=next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    tmp=out/'Field-footage.tmp.mp4'
    cv2.setNumThreads(4)
    command=[str(ffmpeg),'-v','error','-y','-f','rawvideo','-pix_fmt','bgr24',
             '-video_size','1920x1080','-framerate',str(FPS),'-i','pipe:0','-an',
             '-vf','scale=in_range=full:out_color_matrix=bt709:out_range=tv,format=yuv420p',
             '-c:v','libx264','-crf','15','-preset','slow','-threads','10',
             '-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709',
             '-movflags','faststart',str(tmp)]
    frames=0
    cuts=[]
    with subprocess.Popen(command,stdin=subprocess.PIPE,creationflags=subprocess.CREATE_NO_WINDOW |
                          subprocess.BELOW_NORMAL_PRIORITY_CLASS) as enc:
        for index,key,still in SHOTS:
            folder=folders[index]
            if still is None:
                record=re.search(r'\s'+key+r' (\d+) frames in ([.0-9]+)s simulation',logs[index])
                files=sorted((folder/key).glob('*.jpg'))
                assert record and len(files)==int(record[1])==round(float(record[2])*FPS)
                assert files==[folder/key/f'{i:04d}.jpg' for i in range(len(files))]
                repeat=1
            else:
                files=[folder/(key+'.png')]
                repeat=round(FPS*still)
            cuts.append(f'{frames/FPS:05.2f}s   {folder.name}/{key}   {len(files)*repeat} frames   '+('hold' if still else 'motion'))
            for file in files:
                image=cv2.imread(str(file))
                h,w=image.shape[:2]
                assert w*9==h*16
                if (w,h)!=SIZE:
                    image=cv2.resize(image,SIZE,interpolation=cv2.INTER_AREA)
                raw=image.tobytes()
                for _ in range(repeat):
                    enc.stdin.write(raw)
                frames += repeat
        enc.stdin.close()
        if enc.wait():
            raise RuntimeError('ffmpeg failed')
    cap=cv2.VideoCapture(str(tmp))
    assert cap.get(cv2.CAP_PROP_FPS)==FPS
    for _ in range(frames):
        ok,frame=cap.read()
        assert ok and frame.shape==(1080,1920,3) and frame[::40,::40].std()>5
    assert not cap.read()[0]
    cap.release()
    tmp.replace(out/'Field-footage.mp4')
    (out/'cuts.txt').write_text('\n'.join(cuts)+'\n',encoding='utf8')
    print('Decoded',frames,'frames at',FPS,'fps.',frames/FPS,'seconds.')


if __name__=='__main__':
    main()
