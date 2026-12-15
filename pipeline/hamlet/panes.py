"""[FICTIONAL] Decode the player texture arrays for the glazing study."""
from pathlib import Path
import numpy as np
from PIL import Image
import sys
ROOT=Path(__file__).resolve().parents[2]
HERE=ROOT/'.work/cards/glass'
sys.path.insert(0,str(ROOT/'pipeline/cards'))
from prepare import masonry,object_data


def layers(name,res,count):
    pixels=(ROOT/'assets/structures'/(name+'.dds')).read_bytes()
    stride=(len(pixels)-148)//count
    for i in range(count):
        start=148+i*stride
        yield Image.frombytes('RGBA',(res,res),pixels[start:start+res*res],'bcn',7)


def prepare():
    HERE.mkdir(parents=True,exist_ok=True)
    if not (HERE.parent/'layer1.png').exists(): masonry()
    for k in [0,2]: object_data('site-%d'%k)
    atlas=Image.new('RGBA',(2048,2048))
    for i,im in enumerate(layers('fractures',512,16)):
        atlas.paste(im,((i%4)*512,(i//4)*512))
    atlas.save(HERE/'panes.png',compress_level=2)
    for i,im in enumerate(layers('courtyard',1024,4)):
        if i<2:
            im.convert('RGB').resize((2048,1024),Image.Resampling.BICUBIC).save(HERE/('room%d.png'%i),compress_level=1)
    for i,im in enumerate(layers('finishes',1024,7)):
        if i in (2,4,5,6): im.save(HERE/('dress%d.png'%i),compress_level=1)
    target=HERE.parent/'visits'
    target.mkdir(exist_ok=True)
    for i,im in enumerate(layers('relief',1024,16)):
        file=target/('surface%d.png'%i)
        if not file.exists(): im.convert('RGB').save(file,compress_level=1)
    pano=ROOT/'.work/Hamlet/raw/urban_street_01.jpg'
    if pano.exists():
        im=Image.open(pano)
        im.thumbnail((4096,2048),Image.Resampling.LANCZOS)
        im.save(HERE/'sky.jpg',quality=97)
    print('Glazing study textures ready')


if __name__=='__main__': prepare()
