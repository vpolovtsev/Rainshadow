"""[FICTIONAL] Pack the live-pose command portraits rendered by studio.py --command.

The older sheet is retained for the offline reference viewer and roster editor.
This one contains transparent silhouettes for the command interface at 4K.
"""
from pathlib import Path
import io
import numpy as np
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
CACHE=ROOT/'.work/cards/command/stills'
OUT=ROOT/'assets/desk/subjects.bin'
TILES=tuple(f'unit-{f}-{k}' for f in range(4) for k in range(16))+tuple(f'site-{k}' for k in range(9))


# Seven camera studies recorded with the Windows player. Fill the last
# row alongside the tank trap with a phase-specific view of the project.
PORT=('trail-tower','yard-works','yard-dispatch','way-convoy','dock-slide','pad-rise','pad-ascent')


def sheet(target=OUT):
    atlas=np.zeros((2560,3200,4),np.uint8)
    seen=set()
    for i,tag in enumerate(TILES):
        with Image.open(CACHE/(tag+'.png')) as src:
            assert src.mode=='RGBA' and src.size==(640,400),tag
            tile=src.resize((384,240),Image.Resampling.LANCZOS)
        raw=tile.tobytes()
        assert raw not in seen,tag
        seen.add(raw)
        image=np.asarray(tile)
        coverage=(image[:,:,3]>119).mean()
        assert .021<coverage<.89,(tag,coverage)
        x,y=i%8*400,i//8*256
        atlas[y:y+256,x:x+400]=np.pad(image,((8,8),(8,8),(0,0)),mode='edge')
    for i,tag in enumerate(PORT,len(TILES)):
        with Image.open(ROOT/'design/atlas/spaceport'/(tag+'.webp')) as capture:
            from PIL import ImageOps
            tile=ImageOps.fit(capture.convert('RGBA'),(384,240),method=Image.Resampling.LANCZOS)
        x,y=i%8*400,i//8*256
        atlas[y:y+256,x:x+400]=np.pad(np.asarray(tile),((8,8),(8,8),(0,0)),mode='edge')
    result=io.BytesIO()
    Image.fromarray(atlas).save(result,format='PNG',compress_level=8)
    target.parent.mkdir(exist_ok=True,parents=True)
    target.write_bytes(result.getvalue())
    print(len(seen),'portraits and',len(PORT),'orbital views',len(result.getvalue()),'bytes')


if __name__=='__main__':
    sheet()
