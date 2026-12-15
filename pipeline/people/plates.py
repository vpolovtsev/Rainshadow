"""[FICTIONAL] Prepare exact, unpremultiplied material inputs for offline face review."""
import json, hashlib
from pathlib import Path
from PIL import Image
ROOT=Path.cwd()
CACHE=ROOT/'.work'/'people46'
ASSETS=ROOT/'assets'/'units'/'people'
CACHE.mkdir(parents=True,exist_ok=True)
def convert(name):
    src=ASSETS/(name+'.png')
    out=CACHE/(name+'.tex')
    im=Image.open(src)
    out.write_bytes(im.convert('RGBA').tobytes())
    return dict(width=im.width,height=im.height,srgb=name=='portraits' or name.startswith('cloth_'),
                checksum=hashlib.sha256(src.read_bytes()).hexdigest())
data={name:convert(name) for name in ('fibre','finish','portraits','skin','cloth_0','cloth_1','cloth_2','cloth_3')}
(CACHE/'textures.json').write_text(json.dumps(data),encoding='utf-8')
print('Portrait material sheets',data['portraits']['width'],data['portraits']['height'])
