"""[FICTIONAL] Sample game airframes for local dent and fracture contacts.

Use the final in-game geometry, in metres of the viewer's coordinate space.
The inputs are the existing GLB files. No separate asset library is required.
"""
import struct
import json
from pathlib import Path
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
BANK=ROOT/'assets/units/flight'
NAMES=('apache','storm','hind','cobra','falcon','chengdu','flanker','phantom')


class Hull:
    def __init__(self,name):
        self.name=name
        self.blob=(BANK/(name+'.glb')).read_bytes()
        magic,version,length,size,kind=struct.unpack_from('<4s4I',self.blob)
        assert magic==b'glTF' and length==len(self.blob) and version==2
        self.data=json.loads(self.blob[20:20+size])
        self.offset=28+size
        self.parts={}
        for p in self.data['meshes'][0]['primitives']:
            material=self.data['materials'][p['material']]['name']
            arrays={k:self.read(j) for k,j in p['attributes'].items()}
            arrays['face']=self.read(p['indices']).reshape(-1,3)
            self.parts[material.removeprefix(name+'_')]=arrays
        self.v=np.vstack([p['POSITION'] for p in self.parts.values()])

    def read(self,j):
        a=self.data['accessors'][j]
        view=self.data['bufferViews'][a['bufferView']]
        n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        kind={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]
        assert not view.get('byteStride')
        start=self.offset+a.get('byteOffset',0)+view.get('byteOffset',0)
        return np.frombuffer(self.blob,dtype=kind,count=n*a['count'],offset=start).reshape(-1,n)
