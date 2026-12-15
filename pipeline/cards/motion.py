"""[FICTIONAL] Optional inspection clip. A studio check of game poses, not a player capture.
First run the portable headless project with --script res://pipeline/cards/stages.gd -- 2 film.
To refresh just the two deliveries after a full construction render, pass --fortify --force.
For the building cut, run with --script res://pipeline/cards/ruins.gd then pass --ruins here.
For the map scene, use --script res://pipeline/cards/reader.gd then pass --reader here.
"""
from pathlib import Path
from concurrent.futures import ProcessPoolExecutor
import os, sys, subprocess
from prepare import ROOT, WORK, masonry, object_data

def main():
    scratch=ROOT/'.work'
    reader='--reader' in sys.argv
    folder,prefix,length,title=('walk','reader-',192,'Scout') if reader else ('jobs','2-f',432,'Construction')
    ruin='--ruins' in sys.argv
    fortify='--fortify' in sys.argv
    if sum((reader,ruin,fortify))>1:
        raise SystemExit('Choose at most one study per render')
    if ruin:
        folder,prefix,length,title='decay','1-f',168,'Collapse'
    poses=WORK/folder
    if ruin:
        assert (poses/'barracks.json').is_file(), 'Run res://pipeline/cards/ruins.gd'
    else:
        frames=sorted(poses.glob(prefix+'???.json'))
        assert [f.stem for f in frames]==[prefix+f'{i:03d}' for i in range(length)], 'Incomplete pose sequence'
    tags=[folder+'/'+prefix+f'{i:03d}' for i in range(length)]
    # Through second eleven the camera and all geometry are unchanged.
    pending=tags[265:] if fortify else tags
    if fortify and not all((WORK/(tag+'.png')).exists() for tag in tags[:265]):
        raise SystemExit('Run a complete construction render first')
    if not reader and not (WORK/'layer15.png').exists(): masonry()
    with ProcessPoolExecutor(3) as pool:
        list(pool.map(object_data,pending,chunksize=6))
    blender=scratch/'tools/Blender/blender.exe'
    ffmpeg=next((scratch/'video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    fresh='--force' in sys.argv
    render=[tag for tag in pending if fresh or not (WORK/(tag+'.png')).exists()]
    if render:
        with (scratch/('ruin-render.log' if ruin else ('reader-render.log' if reader else 'motion-render.log'))).open('w',encoding='utf-8') as log:
            subprocess.run([str(blender),'--background','--factory-startup','--threads',('11' if ruin or fortify else '16'),'--python-exit-code','1',
                            '--python',str(ROOT/'pipeline/cards/studio.py'),'--',*render],check=True,cwd=ROOT,
                           stdout=log,stderr=subprocess.STDOUT,
                           creationflags=subprocess.CREATE_NO_WINDOW | subprocess.BELOW_NORMAL_PRIORITY_CLASS)
    assert all((WORK/(tag+'.png')).exists() for tag in tags)
    result=WORK/(title+'-study.mp4')
    result_tmp=WORK/('pending-'+title+'.mp4')
    subprocess.run([str(ffmpeg),'-v','error','-y','-framerate','24','-i',str(poses/(prefix+'%03d.png')),
                    '-frames:v',str(length),'-vf','scale=1024:640:flags=lanczos,format=yuv420p',
                    '-c:v','libx264','-crf','16','-preset','slow','-threads','8','-movflags','faststart',
                    str(result_tmp)],check=True,cwd=ROOT,creationflags=subprocess.CREATE_NO_WINDOW)
    result_tmp.replace(result)
    print('Completed',result)

if __name__=='__main__': main()

