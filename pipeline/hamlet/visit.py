"""[FICTIONAL] Offline pose and texture preparation for the entrance study."""
from concurrent.futures import ProcessPoolExecutor
import json,sys
from pathlib import Path
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'.work/cards/visits'
sys.path.insert(0,str(ROOT/'pipeline/cards'))
from prepare import object_data,masonry


def bake(ids):
    template=json.loads((WORK/'arrival.json').read_text())
    base=(WORK/'arrival.raw').read_bytes()
    frames=json.loads((WORK/'movement.json').read_text())
    assert len(frames)==288
    for i in ids:
        template['parts']=frames[i]
        object_data('visits/front%03d'%i,(template,base))


if __name__=='__main__':
    if not (WORK.parent/'layer0.png').exists(): masonry()
    object_data('visits/street')
    pixels=(ROOT/'assets/structures/relief.dds').read_bytes()
    step=(len(pixels)-148)//16
    for i in range(16):
        raw=pixels[148+i*step:148+i*step+1024**2]
        im=Image.frombytes('RGBA',(1024,1024),raw,'bcn',7).convert('RGB')
        im.save(WORK/('surface%d.png'%i),compress_level=1)
    groups=[list(range(k,288,6)) for k in range(6)]
    with ProcessPoolExecutor(max_workers=6) as pool:
        list(pool.map(bake,groups))
