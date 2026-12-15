"""Read just the bind geometry, materials and images from the licensed originals."""
import io
import json
from pathlib import Path
import struct
import subprocess
import numpy as np
from PIL import Image
from scipy.spatial.transform import Rotation
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import connected_components

ROOT = Path(__file__).resolve().parents[2]
REFERENCE = ROOT / 'reference/flight'
OUTPUT = ROOT / 'assets/units/flight'
NAMES = ('falcon', 'chengdu', 'flanker', 'phantom', 'apache', 'storm', 'hind', 'cobra')

# Expand compressed accessors into their declared fallback buffer, not a new asset.
DECODE = '''
const decoder = require(process.argv[1]);
const glb = require('fs').readFileSync(process.argv[2]);
const end = glb.readUInt32LE(12) + 20;
const doc = JSON.parse(glb.subarray(20, end));
const bin = glb.subarray(end + 8);
decoder.ready.then(() => {
  const out = Buffer.alloc(doc.buffers[1].byteLength);
  for (const view of doc.bufferViews) if (view.buffer === 1) {
    const enc = view.extensions.EXT_meshopt_compression;
    decoder.decodeGltfBuffer(out.subarray(view.byteOffset, view.byteOffset + view.byteLength),
      enc.count, enc.byteStride, bin.subarray(enc.byteOffset, enc.byteOffset + enc.byteLength),
      enc.mode, enc.filter);
  }
  process.stdout.write(out);
});
'''


class Source:
    def __init__(self, name):
        path = REFERENCE / 'originals' / (('tiger' if name == 'storm' else name) + '.glb')
        with path.open('rb') as fd:
            length = struct.unpack_from('<I', fd.read(20), 12)[0]
            self.doc = json.loads(fd.read(length))
            fd.read(8)
            self.binary = [fd.read()]
        if 'EXT_meshopt_compression' in self.doc.get('extensionsRequired', []):
            self.binary.append(subprocess.check_output(['node', '-e', DECODE,
                REFERENCE / 'meshoptimizer/meshopt_decoder.cjs', path],
                creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0)))
        self.name = name

    def image(self, index):
        view = self.doc['bufferViews'][self.doc['images'][index]['bufferView']]
        start = view.get('byteOffset', 0)
        data = self.binary[view['buffer']][start:start + view['byteLength']]
        return Image.open(io.BytesIO(data))

    def array(self, i):
        acc = self.doc['accessors'][i]
        view = self.doc['bufferViews'][acc['bufferView']]
        code = {5120:'i1', 5121:'u1', 5122:'<i2', 5123:'<u2', 5125:'<u4', 5126:'<f4'}[acc['componentType']]
        dtype = np.dtype(code)
        n = {'SCALAR':1, 'VEC2':2, 'VEC3':3, 'VEC4':4}[acc['type']]
        data = np.ndarray((acc['count'], n), dtype, self.binary[view['buffer']],
            view.get('byteOffset', 0) + acc.get('byteOffset', 0),
            (view.get('byteStride', n * dtype.itemsize), dtype.itemsize))
        if acc.get('normalized'):
            data = np.maximum(-1., data.astype(np.float32) / np.iinfo(dtype).max)
        return data

    def primitives(self):
        def visit(index, transform):
            node = self.doc['nodes'][index]
            if 'matrix' in node:
                local = np.array(node['matrix']).reshape(4, 4).T
            else:
                local = np.eye(4)
                local[:3,:3] = Rotation.from_quat(node.get('rotation', [0,0,0,1])).as_matrix() * node.get('scale', [1]*3)
                local[:3,3] = node.get('translation', [0]*3)
            world = transform @ local
            for child in node.get('children', []):
                yield from visit(child, world)
            if 'mesh' in node:
                for prim in self.doc['meshes'][node['mesh']]['primitives']:
                    xyz = self.array(prim['attributes']['POSITION']) @ world[:3,:3].T + world[:3,3]
                    uv = (self.array(prim['attributes']['TEXCOORD_0']) if 'TEXCOORD_0' in prim['attributes']
                          else np.zeros((len(xyz), 2)))
                    faces = self.array(prim['indices']).reshape(-1, 3).astype(np.int32)
                    if np.linalg.det(world[:3,:3]) < 0:
                        faces = faces[:, ::-1]
                    yield node['mesh'], prim['material'], xyz, faces, uv
        for index in self.doc['scenes'][self.doc.get('scene', 0)]['nodes']:
            yield from visit(index, np.eye(4))


def islands(xyz, faces, precision=5):
    """Connected components ignoring UV/normal splits."""
    _, welded = np.unique(xyz.round(precision), axis=0, return_inverse=True)
    welded = welded.ravel()
    a,b,c = welded[faces].T
    i,j = np.r_[a,b], np.r_[b,c]
    graph = csr_matrix((np.ones(len(i), 'b'), (i, j)), shape=(welded.max()+1,)*2)
    count, components = connected_components(graph, directed=False)
    labels = components[a]
    for k in range(count):
        group = labels == k
        if group.any():
            yield group
