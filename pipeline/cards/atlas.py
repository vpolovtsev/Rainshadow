"""[FICTIONAL] Assemble the 64 unit and nine facility renders into one padded game texture."""
from pathlib import Path
import numpy as np
from PIL import Image
import io

ROOT=Path(__file__).resolve().parents[2]
TILES=ROOT/'.work/cards/stills'
out=np.zeros((8*128,10*200,3),dtype='uint8')
names=[f'unit-{f}-{k}' for f in range(4) for k in range(16)]+[f'site-{k}' for k in range(9)]
for i,name in enumerate(names):
    x,y=i%10*200,i//10*128
    with Image.open(TILES/(name+'.png')) as source:
        assert source.size==(400,250)
        im=source.convert('RGB').resize((192,120),Image.Resampling.LANCZOS)
        assert np.asarray(im).std()>12,name
        out[y:y+128,x:x+200]=np.pad(np.asarray(im),((4,4),(4,4),(0,0)),mode='edge')
packed=io.BytesIO()
Image.fromarray(out).save(packed,format='PNG',compress_level=9)
(ROOT/'assets/cards.bin').write_bytes(packed.getvalue())
print(len(names),'portraits',len(packed.getvalue()),'bytes')
