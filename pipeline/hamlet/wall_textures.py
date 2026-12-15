"""[FICTIONAL] Read the structure arrays out of the current game data.
Only the review fixture uses reduced resolution for distant layers.
"""
import json
import struct
from pathlib import Path
from PIL import Image

base=Path('assets/structures')
work=Path('.work/walls51')
work.mkdir(exist_ok=True,parents=True)
manifest={}
for key,source,res,srgb,repeat in [
    ('pigments','stone',1024,True,True),('relief','relief',1024,False,True),
    ('fractures','fractures',256,False,False),('exposure_maps','exposure',256,False,False),
    ('finishes','finishes',512,False,True),('courtyard','courtyard',256,True,True),
    ('mortar','chips/mortar',1024,True,True),('grit','chips/grit',1024,False,True)]:
    dds=(base/(source+'.dds')).read_bytes()
    info=struct.unpack_from('<37I',dds)
    side,count=info[3],info[35]
    assert info[32]==98 and side==info[4]
    stride=(len(dds)-148)//count
    offset=0
    while side>res:
        offset+=side*side
        side//=2
    assert side==res
    # Read an existing mip level directly from the release textures.
    with (work/(key+'.rgba')).open('wb') as f:
        for i in range(count):
            start=148+stride*i+offset
            src=dds[start:start+res*res]
            tile=Image.frombytes('RGBA',(res,res),src,'bcn',7)
            f.write(tile.tobytes())
    manifest[key]=[res,count,srgb,repeat]
    print(key,count,res)
(work/'maps.json').write_text(json.dumps(manifest),encoding='utf-8')
