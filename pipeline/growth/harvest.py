"""Run from the private work directory. Raw Poly Haven downloads stay outside res://assets."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import md5
from pathlib import Path
import json
import os
import requests

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / '.work' / os.getenv('GROWTH_STUDIO', 'Growth') / 'raw'
PLANTS = ('grass_medium_01', 'dandelion_01', 'nettle_plant', 'fern_02', 'flower_ursinia',
          'wild_rooibos_bush', 'searsia_lucida', 'fir_sapling_medium', 'island_tree_01',
          'namaqualand_boulder_06', 'namaqualand_stones_01', 'tree_small_02',
          'island_tree_02', 'grass_medium_02', 'grass_bermuda_01')
HEADERS = {'User-Agent': 'Rainshadow botanical reference / Godot environment art'}
FIELDS = ('wildflower_field', 'small_rural_road_02', 'niederwihl_forest', 'dry_meadow',
          'rural_winter_roadside')


def get(url):
    r = requests.get(url, headers=HEADERS, timeout=90)
    r.raise_for_status()
    return r.content


def fetch(path, record):
    if path.exists() and md5(path.read_bytes()).hexdigest() == record['md5']:
        return
    data = get(record['url'])
    if md5(data).hexdigest() != record['md5']:
        raise ValueError(f"Checksum mismatch: {record['url']}")
    path.parent.mkdir(exist_ok=True, parents=True)
    path.write_bytes(data)


def plant(name):
    base = RAW / name
    listing = RAW / (name + '.json')
    if not listing.exists():
        listing.write_bytes(get('https://api.polyhaven.com/files/' + name))
    files = json.loads(listing.read_bytes())
    source = files['gltf']['1k']['gltf']
    fetch(base / (name + '_1k.gltf'), source)
    for path, record in source['include'].items():
        fetch(base / path, record)
    for key in files:
        if key.lower().endswith('alpha') or key == 'dry_diff':
            record = files[key]['1k']['jpg']
            fetch(base / 'textures' / record['url'].split('/')[-1], record)
    print('Fetched', name, flush=True)


if __name__ == '__main__':
    RAW.mkdir(exist_ok=True, parents=True)
    with ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(plant, PLANTS))
    catalog = json.loads(get('https://api.polyhaven.com/assets?t=models'))
    credits = ['Poly Haven — CC0 1.0 Universal, https://polyhaven.com/license',
               'Original models and maps at the links below. Geometry adapted for real-time use;',
               'textures recombined and colour-balanced; foliage reprojected for distance use.', '']
    for name in PLANTS:
        people = ', '.join(f'{person} ({role})' for person, role in catalog[name]['authors'].items())
        credits.append('https://polyhaven.com/a/' + name + ' — ' + people)
    catalog = json.loads(get('https://api.polyhaven.com/assets?t=hdris'))
    credits.extend(('', 'Photographic observation only, not in-game textures. Unmodified '
                    'tonemapped panoramas; same CC0 license.'))
    for name in FIELDS:
        photo = json.loads(get('https://api.polyhaven.com/files/' + name))['tonemapped']
        fetch(ROOT / 'reference/growth' / (name + '.jpg'), photo)
        people = ', '.join(catalog[name]['authors'])
        credits.append('https://polyhaven.com/a/' + name + ' — ' + people)
    (ROOT / 'reference/growth/SOURCES.txt').write_text('\n'.join(credits) + '\n', encoding='utf-8')
