"""[FICTIONAL] Lossless native moving crops for the offline AA viewer.
Run from the project root after a sampling-2160 capture. No resampling.
"""
from pathlib import Path
from argparse import ArgumentParser
from tempfile import TemporaryDirectory
import json
import cv2
import numpy as np
from PIL import Image
from sampling import MODES, sample

ROOT = Path(__file__).resolve().parents[1]
# From the 1440 x 810 camera readback, in exact output pixels.
CUTS = {'roof': (864, 418), 'field': (159, 471)}
W,H = 424,256


def build(root, out):
    cv2.setNumThreads(2)
    data={}
    for view,(x,y) in CUTS.items():
        earlier=None
        for mode in MODES:
            name=mode+'-'+view
            metric,basis=sample(root,name)
            if earlier is not None and not np.allclose(basis,earlier,rtol=0.,atol=1.e-5):
                raise ValueError('Mismatched camera')
            earlier=basis
            info=json.loads((root/(name+'.json')).read_text())
            if (len(basis),info['hold'],info['width'],info['height'])!=(40,10,1440,810):
                raise ValueError('Expected the complete moving survey')
            with Image.open(root/(name+'-still.png')) as image:
                if image.size!=(3840,2160):
                    raise ValueError('Use a 4K capture')
            frames=np.memmap(root/(name+'.rgb'),np.uint8,mode='r',shape=(40,810,1440,3))
            crops=frames[:,y:y+H,x:x+W,:]
            wall=crops.reshape(10,4,H,W,3).transpose(0,2,1,3,4).reshape(H*10,W*4,3)
            dest=out/(name+'.webp')
            Image.fromarray(wall).save(dest,format='WEBP',lossless=True,method=4)
            with Image.open(dest) as result:
                if not np.array_equal(wall,np.asarray(result)):
                    raise ValueError('Lossy film strip')
            data[name]=np.round(metric,4).tolist()
            print(name,metric.round(4),dest.stat().st_size,flush=True)
    (out/'survey.js').write_text('// [FICTIONAL] Measured on the complete camera readback.\nconst metrics = '+
        json.dumps(data,indent=2)+'\n',encoding='utf-8',newline='\n')


if __name__=='__main__':
    parser=ArgumentParser(description=__doc__)
    parser.add_argument('folder',type=Path)
    parser.add_argument('--out',type=Path,default=ROOT/'design'/'atlas'/'sampling')
    args=parser.parse_args()
    args.out.mkdir(exist_ok=True,parents=True)
    with TemporaryDirectory(dir=args.out) as tmp:
        build(args.folder,Path(tmp))
        for p in Path(tmp).iterdir():
            p.replace(args.out/p.name)
