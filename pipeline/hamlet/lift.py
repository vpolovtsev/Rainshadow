"""[FICTIONAL] Assemble the optional lift film from the shared Godot export.

Run after lift.gd. Existing masonry layers come from pipeline/cards/prepare.py.
Provide frame numbers for a short check, or omit them for the full build.
"""
from pathlib import Path
from concurrent.futures import ProcessPoolExecutor
import json, sys
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
sys.path.insert(0,str(HERE.parent/'cards'))
from prepare import object_data,WORK,masonry
DATA=WORK/'lift'
LENGTH=384
part_arrays=None
raw=None

def convert(i):
    global part_arrays,raw
    if part_arrays is None:
        part_arrays=json.loads((DATA/'mesh.json').read_text())['arrays']
        raw=(DATA/'mesh.raw').read_bytes()
    pieces=json.loads((DATA/('pose%03d.json'%i)).read_text())
    assert pieces and pieces[0]['type']=='masonry'
    assert sum(p.get('type')=='cloth' for p in pieces)>=3
    cfg=dict(parts=pieces,arrays=part_arrays)
    object_data('lift/pose%03d'%i,(cfg,raw))


if __name__=='__main__':
    if not (WORK/'layer15.png').is_file(): masonry()
    frames=[int(x) for x in sys.argv[1:] if x.isdigit()] or range(LENGTH)
    with ProcessPoolExecutor(3) as pool:
        list(pool.map(convert,frames,chunksize=3))
