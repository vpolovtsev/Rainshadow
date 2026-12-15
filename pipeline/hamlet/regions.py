"""[FICTIONAL] Compile regional facade scans for the game from Poly Haven CC0 sources.

Run with --fetch once, or stage the exact originals and JSON in .work/regional/raw.
Then run Godot --headless --path . --script res://pipeline/hamlet/pack.gd -- regions
"""
import argparse
import hashlib
import json
from pathlib import Path
from urllib.request import urlopen, Request

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT/'.work/regional'
RAW = WORK/'raw'
SOURCES = ROOT/'reference/hamlet/SOURCES.txt'
SLOTS = [
    ('old_stone_wall_02', 'Charlotte Baglioni', 166),
    ('beam_wall_01', 'Rob Tuytel', 149),
    ('exterior_wall_cladding_02', 'Charlotte Baglioni', 148),
    ('clay_block_wall', 'Amal Kumar', 173),
    ('corrugated_iron_03', 'Charlotte Baglioni', 176),
    ('raw_plank_wall', 'Dimitrios Savva', 166),
    ('precast_concrete_wall', 'Dimitrios Savva', 156),
]
LABEL = 'Regional cladding. CC0 1.0 from Poly Haven. Diffuse, DirectX normals, AO/roughness and displacement.'
END = 'End of regional cladding.'


def obtain(path, url, fetch, expect=None):
    if not path.is_file():
        if not fetch:
            raise FileNotFoundError(path)
        request = Request(url, headers={'User-Agent':'Rainshadow CC0 material compiler/1.0'})
        with urlopen(request, timeout=90) as stream:
            data = stream.read()
        if expect and hashlib.md5(data).hexdigest() != expect:
            raise ValueError('Source checksum mismatch for '+url)
        path.write_bytes(data)
    if expect and hashlib.md5(path.read_bytes()).hexdigest() != expect:
        raise ValueError('Staged scan checksum mismatch for '+url)


def compile_layer(index, key, author, value, credits, fetch):
    path = RAW/(key+'.json')
    obtain(path, 'https://api.polyhaven.com/files/'+key, fetch)
    source = json.loads(path.read_bytes())
    credits.append(f'{key} / {author} / https://polyhaven.com/a/{key}')
    layers = {}
    for channel in ('Diffuse', 'nor_dx', 'arm', 'Displacement'):
        channel_info = source[channel]['1k']['png']
        url = channel_info['url']
        assert url.startswith('https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/'+key+'/')
        file = RAW / url.split('/')[-1]
        obtain(file, url, fetch, channel_info['md5'])
        credits.extend((url, 'SHA-256 '+hashlib.sha256(file.read_bytes()).hexdigest()))
        with Image.open(file) as im:
            assert im.size == (1024,1024)
            if channel=='Displacement':
                height = np.asarray(im,dtype=np.float32)
                if height.ndim==3: height=height[:,:,0]
                lo,hi = np.percentile(height,[.5,99.5])
                layers[channel]=np.clip((height-lo)/max(hi-lo,1),0,1)*255
            else:
                layers[channel]=np.asarray(im.convert('RGB'),dtype=np.float32)
    rgb=layers['Diffuse']
    rgb*=value/np.mean(rgb)
    rgb*=.45+.55*layers['arm'][:,:,:1]/255.
    # Albedo alpha stores relief for parallax. The second array packs XY
    # normals, roughness and AO together and is sampled in linear space.
    maps={'district':np.dstack([rgb,layers['Displacement']]),
          'district_detail':np.dstack([layers['nor_dx'][:,:,:2],layers['arm'][:,:,1],layers['arm'][:,:,0]])}
    for prefix,data in maps.items():
        Image.fromarray(np.clip(np.rint(data),0,255).astype(np.uint8)).save(WORK/f'{prefix}{index}.png')
    print('Verified',key,flush=True)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--fetch',action='store_true')
    flags=parser.parse_args()
    RAW.mkdir(parents=True,exist_ok=True)
    lines=[LABEL]
    for i,(key,author,value) in enumerate(SLOTS):
        compile_layer(i,key,author,value,lines,flags.fetch)
    text=SOURCES.read_text(encoding='utf-8-sig')
    if LABEL in text:
        before,rest=text.split(LABEL,1)
        _,after=rest.split(END,1)
    else:
        before,after=text.rstrip()+'\n\n','\n'
    SOURCES.write_text(before+'\n'.join(lines+[END])+after,encoding='utf-8',newline='\n')


if __name__=='__main__':
    main()
