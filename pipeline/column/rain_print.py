"""[FICTIONAL] Extract the cab's own swatches for the local wet glass study.
Godot exports geometry through cab_rain.gd. For the --street option
run night_drive.gd first to produce the additional body profiles.
"""
import io
import sys
import json
import struct
from pathlib import Path

from PIL import Image

source=Path('assets/units/column')
street='--street' in sys.argv
work=Path('.work/light49' if street else '.work/rain48')
work.mkdir(parents=True, exist_ok=True)
swatches={}
surfaces={}


def add(name, texture):
    swatches[name]=list(texture.size)
    (work/(name+'.rgba')).write_bytes(texture.convert('RGBA').tobytes())


for key in ['treeline','enamel','depot','canvas']:
    add(key,Image.open(source/(key+'.png')))
add('white',Image.new('RGBA',(1,1),(255,255,255,255)))
cabs=[int(k) for k in json.loads((work/'mounts.json').read_text())] if street else [91,92,93]
for cab in cabs:
    data=(source/f'body{cab}.glb').read_bytes()
    size=struct.unpack_from('<I',data,12)[0]
    desc=json.loads(data[20:20+size])
    sheets=[]
    for mat in desc['materials']:
        key=mat['name']
        surface=f'body{cab}_{key}'
        albedo=mat.get('pbrMetallicRoughness',{}).get('baseColorTexture')
        if albedo:
            sample=desc['images'][desc['textures'][albedo['index']]['source']]
            view=desc['bufferViews'][sample['bufferView']]
            start=28+size+view.get('byteOffset',0)
            img=Image.open(io.BytesIO(data[start:start+view['byteLength']]))
            add(surface,img)
            texture=surface
        else:
            texture={'glazing':'treeline','trim':'depot'}.get(key,'white')
        sheets.append([surface,texture,key])
    surfaces[cab]=sheets
print(swatches)
(work/'palette.json').write_text(json.dumps(dict(swatches=swatches,surfaces=surfaces)),encoding='utf-8')
