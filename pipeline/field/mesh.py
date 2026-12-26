"""[FICTIONAL] Source readers and mesh operations for localized cover."""
from functools import lru_cache
from pathlib import Path
import json
import re
import math
import struct
import subprocess
import numpy as np
from scipy.spatial.transform import Rotation

from fetch import LIB, ROOT, WORK
from plates import MATERIALS

BUILD = WORK / 'mesh'
SIDES = ROOT / 'code/sim/field_cover.gd'
OPT = ROOT / 'reference/flight/meshoptimizer/meshopt_simplifier.mjs'
CHAIN = 'modular_chainlink_fence'


def units(x):
    return x / np.maximum(1e-12, np.linalg.norm(x, axis=-1, keepdims=True))


def size(zone, kind):
    table = ['MASS', 'BRUSH', 'FRAME'][kind]
    block = SIDES.read_text(encoding='utf-8').split('const ' + table + '=[')[1].split(']')[0]
    triples = re.findall(r'Vector3\(([^)]+)\)', block)
    return np.array([float(s) for s in triples[zone].split(',')])


def yaw(rad):
    return Rotation.from_rotvec([0, rad, 0]).as_matrix()


@lru_cache(None)
def document(name):
    doc = json.loads((LIB / name / (name + '_2k.gltf')).read_text(encoding='utf-8'))
    data = (LIB / name / doc['buffers'][0]['uri']).read_bytes()
    return doc, data


def accessor(doc, data, index):
    acc = doc['accessors'][index]
    view = doc['bufferViews'][acc['bufferView']]
    start = view.get('byteOffset', 0) + acc.get('byteOffset', 0)
    dtype = {5121: '<u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[acc['componentType']]
    channels = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)[acc['type']]
    stride = view.get('byteStride', channels * np.dtype(dtype).itemsize)
    return np.ndarray((acc['count'], channels), dtype, data, start, (stride, np.dtype(dtype).itemsize))


def join(*meshes):
    rows, tris = [], []
    offset = 0
    for v, t in meshes:
        rows.append(v)
        tris.append(t + offset)
        offset += len(v)
    return np.vstack(rows), np.vstack(tris)


def compact(v, t):
    used, remap = np.unique(t, return_inverse=True)
    return v[used], remap.reshape(-1, 3).astype('i')


def transform(pair, matrix, delta=(0., 0., 0.)):
    src, tri = pair
    v = src.copy()
    v[:, :3] = src[:, :3] @ matrix.T + delta
    v[:, 3:6] = units(src[:, 3:6] @ np.linalg.inv(matrix))
    return v, tri if np.linalg.det(matrix) > 0 else tri[:, ::-1]


def fit(pair, bounds, place=(0., 0., 0.), center=True, bury=0.):
    v, _ = pair
    p = v[:, :3]
    scale = np.asarray(bounds) / np.maximum(np.ptp(p, 0), 1e-6)
    ref = .5 * (p.max(0) + p.min(0)) if center else np.zeros(3)
    ref[1] = p[:, 1].min()
    return transform(pair, np.diag(scale), np.asarray(place) - ref * scale - (0., bury, 0.))


def batch(xyz, normals, uv, layer, role=0):
    return np.column_stack((xyz, normals, uv, np.tile([layer, role, 0., 1., 0., .5], (len(xyz), 1)))).astype('f')


@lru_cache(None)
def scan(name, node=0):
    doc, data = document(name)
    ref = doc['nodes'][node]
    result = []
    for prim in doc['meshes'][ref['mesh']]['primitives']:
        idx = accessor(doc, data, prim['indices']).reshape(-1, 3).astype('i')
        attrs = prim['attributes']
        p, n, uv = [accessor(doc, data, attrs[k]) for k in ('POSITION', 'NORMAL', 'TEXCOORD_0')]
        mat = doc['materials'][prim['material']]
        key = name if name != CHAIN else mat['name']
        slot = MATERIALS.index(key)
        mapping = mat['pbrMetallicRoughness']['baseColorTexture']
        xf = mapping.get('extensions', {}).get('KHR_texture_transform')
        if xf:
            rad = xf.get('rotation', 0.)
            s, c = math.sin(rad), math.cos(rad)
            uv = (uv * xf.get('scale', (1, 1))) @ np.array([[c, -s], [s, c]]) + xf.get('offset', (0, 0))
        alpha = 2 if slot == 14 else int(mat.get('alphaMode', 'OPAQUE') != 'OPAQUE')
        result.append((batch(p, n, uv, slot, alpha), idx))
    rot = Rotation.from_quat(ref.get('rotation', [0, 0, 0, 1])).as_matrix()
    return transform(join(*result), rot @ np.diag(ref.get('scale', [1., 1., 1.])))


def flower(index):
    v, t = scan('shrub_01')
    x = np.sort(v[:, 0])
    b = np.r_[x[0], x[1:][np.diff(x) > .05], np.inf]
    i = index % (len(b)-1)
    a = v[t[:, 0], 0]
    return compact(v, t[(a >= b[i]) & (a < b[i+1])])


def tag(pair, piece, tint=1., phase=.5, flex=0.):
    v, t = pair
    v = v.copy()
    v[:, 10] = piece / 32.
    v[:, 11] = np.clip(tint / 1.35, 0., 1.)
    v[:, 12] = flex
    v[:, 13] = phase
    return v, t


def tangents(v, tri):
    a, b, c = (v[k] for k in tri.T)
    u, w = b-a, c-a
    d = (u[:, 6] * w[:, 7] - w[:, 6] * u[:, 7])[:, None]
    mask = np.where(np.abs(d) < 1e-12, 0, np.sign(d))
    t = (u[:, :3] * w[:, 7:8] - w[:, :3] * u[:, 7:8]) * mask
    b = (w[:, :3] * u[:, 6:7] - u[:, :3] * w[:, 6:7]) * mask
    tangent, bitangent = np.zeros((len(v), 3)), np.zeros((len(v), 3))
    for indices in tri.T:
        np.add.at(tangent, indices, units(t))
        np.add.at(bitangent, indices, units(b))
    n = v[:, 3:6]
    x = units(tangent - n * (n * tangent).sum(1, keepdims=True))
    bad = np.linalg.norm(x, axis=1) < .8
    alternate = np.eye(3)[np.argmin(np.abs(n[bad]), axis=1)]
    x[bad] = units(np.cross(n[bad], alternate))
    sign = np.where((np.cross(n, x) * bitangent).sum(1) < 0, -1, 1)
    return np.column_stack((x, sign))


def reduce(pair, target, *, sloppy=False, error=.16):
    v, idx = pair
    if target >= len(idx):
        return idx
    # Preserve the authored texel direction and normal breaks in close
    # levels. The distant stone outline alone can use a clustering pass.
    blob = struct.pack('<III f', len(v), int(target) * 3, int(sloppy), error)
    blob += v[:, :3].astype('<f4').tobytes()
    blob += v[:, 3:8].astype('<f4').tobytes()
    blob += idx.astype('<u4').tobytes()
    script = Path(__file__).with_name('reduce.mjs')
    data = subprocess.check_output(['node', str(script), OPT.as_uri()], input=blob,
                                   creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
    return np.frombuffer(data, '<u4').astype('i').reshape(-1, 3)


def shrink(pair, target, error=.16):
    return compact(pair[0], reduce(pair, target, error=error))


def save(name, pair, levels, pieces=None):
    # Godot uses clockwise faces. The tangent sign follows the UV mapping.
    v, idx = pair
    v[:, 3:6] = units(v[:, 3:6])
    assert np.isfinite(v).all() and (np.linalg.norm(v[:, 3:6], axis=1) > .98).all()
    assert len(idx) and idx.min() >= 0 and idx.max() < len(v)
    tg = tangents(v, idx)
    bounds = []
    for i in range(1, 1 + int(np.rint(v[:, 10].max() * 32))):
        p = v[np.rint(v[:, 10] * 32) == i, :3]
        assert len(p) > 0 and i < 32, (name, i)
        bounds.append(np.r_[p.min(0), np.ptp(p, 0)])
    BUILD.mkdir(exist_ok=True, parents=True)
    with (BUILD / (name + '.bin')).open('wb') as out:
        out.write(struct.pack('<IIII', len(v), len(idx)*3, len(levels), len(bounds)))
        for attr in [v[:, :3], v[:, 3:6], tg, v[:, 6:8], v[:, 8:10], v[:, 10:14]]:
            out.write(attr.astype('<f4').tobytes())
        out.write(idx[:, ::-1].astype('<i4').tobytes())
        for scale, indices in levels:
            assert indices.min() >= 0 and indices.max() < len(v) and len(indices)
            out.write(struct.pack('<fI', scale, len(indices)*3))
            out.write(indices[:, ::-1].astype('<i4').tobytes())
        out.write(np.array(bounds, '<f4').tobytes())
    print(name, len(v), len(idx), *[len(tris) for _, tris in levels], 'parts', len(bounds), flush=True)
