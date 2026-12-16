"""[FICTIONAL] Check camera alignment and measure the rendered cinder layers.
python -B pipeline/atmos/cinders_atlas.py release75 release76
"""
from argparse import ArgumentParser
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

import numpy as np
from PIL import Image
from plume_atlas import ROOT, poses, source, stills

ARCHIVE='near rim blue night'.split()
ISOLATED='hot stream crosswind rest cut'.split()
DETAIL='wake rise drain along bed fold'.split()


def check_pose(reference, candidate, name):
    # The trace prints six fractional digits for the forward vector.
    # A camera cut from a different starting yaw can round the last one
    # differently. Require an exact eye and clock, then check the angular
    # discrepancy at the centre of this 2160-line, 24 degree lens.
    t0, a = reference
    t1, b = candidate
    eye0, d0 = a.split(' forward ')
    eye1, d1 = b.split(' forward ')
    u, v = [np.array([float(c) for c in d.strip('()').split(',')]) for d in (d0,d1)]
    if t0 != t1 or eye0 != eye1 or u.shape != (3,) or v.shape != (3,):
        raise ValueError(f'Camera or field age moved for {name} {reference} {candidate}')
    delta = np.linalg.norm(u-v)
    interval = delta * (1080./np.tan(np.deg2rad(12.)))
    if not np.isfinite(interval) or interval > .006 or abs(np.linalg.norm(u)-1.) > 2.e-6:
        raise ValueError(f'Camera direction changed for {name} {d0} {d1}')
    if interval:
        print(f'{name} direction rounding at frame centre, {interval:.5f} px')


def compare(current, key):
    # Count changed pixels in the actual native frame before WebP encoding.
    # Subtract any settling at the very same pixels after restoring the draw.
    def read(suffix):
        file=current/(key+suffix+'.png')
        with Image.open(file) as pic:
            if pic.size!=(3840,2160): raise ValueError(file)
            return np.asarray(pic.convert('RGB')).astype(np.int16)
    shown=read('')
    hidden=read('-without')
    back=read('-restored')
    change=np.max(np.abs(shown-hidden),axis=-1)
    drift=np.max(np.abs(shown-back),axis=-1)
    hit=(change>21) & (drift<8)
    count=int(hit.sum())
    diff=np.maximum(change-drift-20,0)
    # Locate a good centre for the viewer's crop. Clip the search at
    # the frame edge and keep pixel values out of the game assets.
    tiles=diff.reshape(12,180,16,240).sum(axis=(1,3))
    y,x=np.unravel_index(tiles.argmax(),tiles.shape)
    fraction=count/max(1,int((change>21).sum()))
    print(f'{key} {count} stable pixels, restored {fraction:.2%}, peak {change.max()} '
          f'centre {(x+.5)/16:.3f}, {(y+.5)/12:.3f}')
    if count<36 or fraction<.71 or count>change.size*.082:
        raise ValueError(f'Check {key} and the matching held restore')


def main():
    parser=ArgumentParser(description=__doc__)
    parser.add_argument('baseline')
    parser.add_argument('build')
    parser.add_argument('--out',type=Path,default=ROOT/'design/atlas/cinders')
    parser.add_argument('--audit',action='store_true')
    args=parser.parse_args()
    old=source(args.baseline,'plumes')
    now=source(args.build,'cinders')
    first,last=poses(old),poses(now)
    for key in ARCHIVE:
        check_pose(first[key],last[key],key)
    check_pose(last['night'],last['night-again'],'return')
    print('Matched the 4K camera, sky and field age for',*ARCHIVE)
    for key in ISOLATED:
        compare(now,key)
    if args.audit: return
    tool=shutil.which('ffmpeg') or next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    args.out.mkdir(parents=True,exist_ok=True)
    with TemporaryDirectory(dir=ROOT/'.work') as tmp:
        dest=Path(tmp)
        stills(tool,old,dest,ARCHIVE,'-old')
        stills(tool,now,dest,ARCHIVE+ISOLATED,'-new')
        stills(tool,now,dest,[key+'-without' for key in ISOLATED])
        stills(tool,now,dest,DETAIL)
        for file in dest.iterdir(): file.replace(args.out/file.name)


if __name__=='__main__':
    main()
