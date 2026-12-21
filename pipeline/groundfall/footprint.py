# [FICTIONAL] Compact support samples from clothed skin and packs.
"""Read a project's own crew GLB without requiring a headless import."""
import json
import struct
from itertools import product

import numpy as np

from rig import BIND, point, ENGINE, OUT


def hull_samples():
    raw = (OUT / 'crew_0.glb').read_bytes()
    count = struct.unpack_from('<I',raw,12)[0]
    data = json.loads(raw[20:20+count])
    names = [data['nodes'][i]['name'] for i in data['skins'][0]['joints']]

    def read(attr):
        a = data['accessors'][attr]
        b = data['bufferViews'][a['bufferView']]
        dtype = {5126:'<f4',5121:'u1',5123:'<u2',5125:'<u4'}[a['componentType']]
        width = {'VEC3':3, 'VEC4':4}[a['type']]
        offset = 28 + count + a.get('byteOffset',0) + b.get('byteOffset',0)
        assert b.get('byteStride', 0) == 0
        return np.frombuffer(raw,dtype=dtype,count=width*a['count'],offset=offset).reshape(-1,width)

    # Extremes of the actual mesh along a sphere of directions, including
    # both ends of the long bones. Keep separate outlines for the bags.
    directions = np.array([p for p in product(range(-2,3),repeat=3) if max(map(abs,p))==2])
    probes = {}
    for m in data['meshes']:
        if m['name']=='Shades':
            continue
        body = m['name']=='Walker'
        attr = m['primitives'][0]['attributes']
        xyz = read(attr['POSITION'])
        weights,indices = read(attr['WEIGHTS_0']),read(attr['JOINTS_0'])
        for n,bone in enumerate(names):
            if body == (bone=='Load'):
                continue
            chosen = ((indices==n)*weights).sum(1)>.49
            if not chosen.any():
                continue
            pts = (xyz[chosen] - point(BIND[bone])) @ ENGINE
            key = bone if body else m['name']
            # The soft parts give a little at contact. The toe and sole
            # margins leave the leather in the same place as the walk.
            if not body:
                pts[:,2] *= .86
            if key in ('Chest','Belt','Neck','Hips'):
                pts = pts*np.array([.95,.97,.91])
            samples = np.unique(np.argmax(pts @ directions.T,axis=0))
            probes[key] = pts[samples]
    assert set(probes)==set(BIND)-{'Load'} | {'Day','Haul','Expedition'}
    return probes
