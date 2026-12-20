"""Read the published GLB bind pose. Work in metres, Y up, forward = -Z."""
from dataclasses import dataclass
from io import BytesIO
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image
from scipy.spatial.transform import Rotation

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / 'assets/units/column'
REF = ROOT / 'reference/column'

@dataclass
class Panel:
    position: np.ndarray
    normal: np.ndarray
    uv: np.ndarray
    faces: np.ndarray
    material: int

    def crop(self, keep):
        indices, remap = np.unique(self.faces[keep].ravel(), return_inverse=True)
        return Panel(self.position[indices], self.normal[indices], self.uv[indices],
                     remap.reshape(-1, 3), self.material)


class Original:
    def __init__(self, key, library=None):
        directory = REF / 'models' if library is None else library
        with open(directory / (key + '.glb'), 'rb') as f:
            f.seek(12)
            self.data = json.loads(f.read(struct.unpack('<I4x', f.read(8))[0]))
            self.blob = f.read(struct.unpack('<I4x', f.read(8))[0])
        self.materials = self.data['materials']
        self.panels = []
        for root in self.data['scenes'][self.data.get('scene', 0)]['nodes']:
            self._visit(root, np.eye(4))

    def texture(self, tex):
        image = self.data['images'][self.data['textures'][tex['index']]['source']]
        view = self.data['bufferViews'][image['bufferView']]
        start = view.get('byteOffset', 0)
        return Image.open(BytesIO(self.blob[start:start + view['byteLength']]))

    def _read(self, index):
        a = self.data['accessors'][index]
        v = self.data['bufferViews'][a['bufferView']]
        dtype = np.dtype({5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[a['componentType']])
        size = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
        return np.ndarray((a['count'], size), dtype, self.blob,
                          v.get('byteOffset', 0) + a.get('byteOffset', 0),
                          (v.get('byteStride', size * dtype.itemsize), dtype.itemsize))

    def _visit(self, index, parent):
        node = self.data['nodes'][index]
        if 'matrix' in node:
            m = np.array(node['matrix']).reshape(4, 4).T
        else:
            m = np.eye(4)
            m[:3, :3] = Rotation.from_quat(node.get('rotation', (0, 0, 0, 1))).as_matrix()
            m[:3, :3] *= node.get('scale', (1, 1, 1))
            m[:3, 3] = node.get('translation', (0, 0, 0))
        m = parent @ m
        for child in node.get('children', []):
            self._visit(child, m)
        if 'mesh' not in node:
            return
        for p in self.data['meshes'][node['mesh']]['primitives']:
            # Some of the bodywork studies carry loose wire guides.
            if p.get('mode', 4) != 4:
                continue
            attr = p['attributes']
            pos = self._read(attr['POSITION']) @ m[:3, :3].T + m[:3, 3]
            faces = self._read(p['indices']).reshape(-1, 3)
            if np.linalg.det(m[:3, :3]) < 0:
                faces = faces[:, ::-1]
            if 'NORMAL' in attr:
                n = self._read(attr['NORMAL']) @ np.linalg.inv(m[:3, :3])
            else:
                n = np.zeros_like(pos)
                a, b, c = pos[faces.T]
                area = np.cross(b - a, c - a)
                for part in faces.T:
                    np.add.at(n, part, area)
            n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-16)
            uv = self._read(attr['TEXCOORD_0']) if 'TEXCOORD_0' in attr else np.zeros((len(pos), 2))
            self.panels.append(Panel(pos, n, uv, faces, p['material']))

    def bounds(self):
        return (np.min([p.position.min(axis=0) for p in self.panels], axis=0),
                np.max([p.position.max(axis=0) for p in self.panels], axis=0))

    def transform(self, rotation, shift=0, scale=1):
        for panel in self.panels:
            panel.position = (panel.position @ rotation.T + shift) * scale
            normal = panel.normal @ rotation.T / scale
            panel.normal = normal / np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-12)
