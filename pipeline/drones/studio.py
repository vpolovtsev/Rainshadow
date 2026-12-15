# [FICTIONAL] Rendered vehicle fittings, shape and finish are game art.
"""Surface lofts and indexed glTF 2.0 output for the observation-drone collection."""
from collections import defaultdict
from pathlib import Path
import json
import math

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

OUT = Path(__file__).resolve().parents[2] / 'assets/units/drones'
WHITE = 'ffffff'
UP, REAR, RIGHT = (0, 1, 0), (0, 0, 1), (1, 0, 0)


def unit(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def frame(axis):
    z = unit(np.array(axis, float))
    x = unit(np.cross(UP if abs(z[1]) < .999 else REAR, z))
    return np.array([x, np.cross(z, x), z])


def tint(s):
    return (np.array(list(bytes.fromhex(s)))/255.)**2.2


def cap_uv(points):
    return .5 + .5*points/np.abs(points).max(axis=0)


def fair_sections(rows):
    """Monotone cubic between art stations, retaining flat crowns and end tangents."""
    p = np.array(rows, float)
    span = np.diff(p[:, :1], axis=0)
    slopes = np.diff(p, axis=0)/span
    a, b = slopes[:-1], slopes[1:]
    middle = np.divide(2.*a*b, a+b, out=np.zeros_like(a), where=a*b > 0.)
    tangent = np.vstack([slopes[0], middle, slopes[-1]])
    t = np.array([0., 1./3., 2./3.])[:, None, None]
    s = 1.-t
    samples = s*s*((1.+2.*t)*p[:-1]+t*span*tangent[:-1]) + t*t*((1.+2.*s)*p[1:]-s*span*tangent[1:])
    return np.vstack([samples.transpose(1, 0, 2).reshape(-1, p.shape[1]), p[-1]])


class Mesh:
    def __init__(self, name, pivot):
        self.name = name
        self.pivot = np.array(pivot, float)
        self.surfaces = defaultdict(list)

    def add(self, pos, normals, uv, material, faces, surface=0):
        color, tile = material
        uv = (np.array([tile % 4, tile//4]) + .044 + uv.reshape(-1, 2)*.912)*.25
        col = np.broadcast_to(tint(color), (len(uv), 3))
        self.surfaces[surface].append((pos.reshape(-1, 3), normals.reshape(-1, 3), uv, col, faces))

    def loft(self, pos, rows, color, tile=8, power=1., steps=16, axis=REAR, cap=None,
             surface=0, wing=False, mirror=False, open_ends=False):
        """Rows: longitudinal station, half-width, half-height, optional rise and sweep."""
        theta = np.arange(steps) * (math.tau/steps)
        profile = np.column_stack((np.sin(theta), -np.cos(theta)))
        profile[np.abs(profile) < 1.e-9] = 0
        profile = np.sign(profile)*np.abs(profile)**power
        s, w, h, dy, dx = np.array([(*row, 0, 0)[:5] for row in rows], float).T
        p = np.empty((len(rows), steps, 3))
        p[:, :, 0] = w[:, None]*profile[:, 0] + dx[:, None]
        p[:, :, 1] = h[:, None]*profile[:, 1] + dy[:, None]
        p[:, :, 2] = s[:, None]
        if wing:
            # Round forward edge, pinched trailing edge; the two skins meet at a narrow lip.
            chord = profile[:, 0]
            p[:, :, 1] *= .9 + .38*chord
            p[:, :, 1] += h[:, None]*(.18*(1.-chord**2) + .08*chord)
        transform = frame(axis)
        if mirror:
            transform[:, 0] *= -1
        world = np.array(pos) + p @ transform
        along = unit(np.diff(p, axis=0))
        along = np.concatenate([along[:1], along[1:]+along[:-1], along[-1:]])
        hoop = np.roll(p, -1, axis=1) - np.roll(p, 1, axis=1)
        normals = unit(np.cross(hoop, along)) @ transform
        distance = np.insert(np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=2).mean(axis=1)), 0, 0)
        u, v = np.meshgrid(np.arange(steps+1)/steps, distance/distance[-1])
        if tile < 4:
            u = 1. - u
        if wing:
            # Identical top and underside paint, measured along span, not around the tip.
            u, v = np.broadcast_to(((s-s[0])/(s[-1]-s[0]))[:, None], u.shape), .5-.5*np.sin(u*math.tau)
        uv = np.stack([u, v], axis=2)
        col, row = np.meshgrid(np.arange(steps), np.arange(len(rows)-1))
        a = (col + (steps+1)*row).ravel()
        faces = np.concatenate([np.stack([a, a+1, a+steps+1], 1), np.stack([a+1, a+steps+2, a+steps+1], 1)])
        if mirror:
            faces = faces[:, ::-1]
        close = np.arange(steps+1) % steps
        self.add(world[:, close], normals[:, close], uv, (color, tile), faces, surface)
        if open_ends:
            return
        for i, sign in ((0, -1), (-1, 1)):
            # A separate normal island preserves the molded lip even at tiny dimensions.
            vertices = np.vstack([world[i], world[i].mean(axis=0)])
            tc = p[i, :, :2] - p[i, :, :2].mean(axis=0)
            uv = np.vstack([cap_uv(tc), [.5, .5]])
            k = np.arange(steps)
            faces = np.stack([np.full(steps, steps), k, (k+1) % steps], 1)
            if (sign < 0) != mirror:
                faces = faces[:, ::-1]
            self.add(vertices, np.broadcast_to(transform[2]*sign, vertices.shape), uv,
                     cap or (color, tile), faces, surface)

    def rod(self, a, b, radius, color, tile=8, end=None, steps=12, cap=None, surface=0, lip=.11):
        delta = np.subtract(b, a)
        length = np.linalg.norm(delta)
        end = radius if end is None else end
        bevel = min(min(end, radius)*lip, length*.28)
        rows = [(0, radius-bevel, radius-bevel), (bevel, radius, radius),
                (length-bevel, end, end), (length, end-bevel, end-bevel)]
        self.loft(a, rows, color, tile, axis=delta, steps=steps, cap=cap, surface=surface)

    def pad(self, pos, dimensions, color, tile=8, axis=REAR, cap=None, power=.43, steps=16, surface=0):
        w, h, d = np.array(dimensions)*.5
        r = min(w, h, d)*.31
        rows = [(-d, w-r, h-r), (-d+r, w, h), (d-r, w, h), (d, w-r, h-r)]
        self.loft(pos, rows, color, tile, power, steps, axis, cap, surface)

    def tube(self, points, radius, color, tile=10, steps=8):
        """Continuous rounded cable/rail; parallel transport keeps the braid from flipping."""
        points = np.asarray(points, float)
        segments = np.diff(points, axis=0)
        tangents = unit(segments)
        tangents = unit(np.vstack([tangents[0], tangents[:-1]+tangents[1:], tangents[-1]]))
        x = frame(tangents[0])[0]
        basis = []
        for z in tangents:
            y = unit(np.cross(z, x))
            x = np.cross(y, z)
            basis.append([x, y])
        t = np.linspace(0, math.tau, steps+1)
        normals = np.column_stack((np.cos(t), np.sin(t))) @ np.asarray(basis)
        pos = points[:, None] + radius*normals
        distance = np.insert(np.cumsum(np.linalg.norm(segments, axis=1)), 0, 0)
        uv = np.stack(np.meshgrid(t/math.tau, distance/distance[-1]), axis=2)
        a = (np.arange(steps) + (steps+1)*np.arange(len(points)-1)[:, None]).ravel()
        faces = np.vstack([np.stack([a, a+1, a+steps+1], 1), np.stack([a+1, a+steps+2, a+steps+1], 1)])
        self.add(pos, normals, uv, (color, tile), faces)

    def glass(self, pos, radius, axis):
        """A domed front element, with one uninterrupted radial UV island."""
        transform = frame(axis)
        angle = np.arange(32)*math.tau/32
        rim = np.column_stack([np.cos(angle), np.sin(angle)])
        xy = np.vstack([np.zeros((1, 2)), *(r*rim for r in (.28, .58, .83, 1.))])
        rise = np.sqrt(1.64-(xy*xy).sum(axis=1, keepdims=True))
        local = np.hstack([xy, rise])
        world = pos + radius*((local-(0, 0, .8)) @ transform)
        a = np.arange(32)
        b = (a+1) % 32
        faces = [np.stack([a*0, a+1, b+1], 1)]
        for i in (1, 33, 65):
            faces.extend([np.stack([a+i, a+i+32, b+i+32], 1), np.stack([a+i, b+i+32, b+i], 1)])
        self.add(world, unit(local) @ transform, .5+xy*.5, (WHITE, 12), np.vstack(faces))


def combined(parts):
    p, n, uv, c, ix = zip(*parts)
    offsets = np.cumsum([0] + [len(a) for a in p[:-1]])
    return np.vstack(p), np.vstack(n), np.vstack(uv), np.vstack(c), np.vstack([i+o for i, o in zip(ix, offsets)])


def occlusion(points, normals, faces):
    # Cosine-weighted short rays let the camera mount, beads and rails contact the shell.
    bvh = BVHTree.FromPolygons(points.tolist(), faces.tolist(), all_triangles=True)
    samples = []
    count = 20
    for k in range(count):
        r = math.sqrt((k+.5)/count)
        a = k * 2.39996323
        samples.append((r*math.cos(a), r*math.sin(a), math.sqrt(1.-r*r)))
    result = np.zeros(len(points))
    reach = min(58., np.ptp(points, axis=0).max()*.09)
    for index, (pt, normal) in enumerate(zip(points, normals)):
        z = Vector(normal)
        x = z.orthogonal().normalized()
        y = z.cross(x)
        origin = Vector(pt) + z*.18
        blocked = 0.
        for u, v, w in samples:
            dist = bvh.ray_cast(origin, x*u+y*v+z*w, reach)[3]
            if dist is not None:
                blocked += (1.-dist/reach)**2
        result[index] = max(.18, 1.-.88*blocked/count)
    return result[:, None]


def export(name, meshes):
    gltf = {
        'asset': {'version': '2.0', 'generator': 'Rainshadow / survey studio'},
        'buffers': [], 'bufferViews': [], 'accessors': [], 'nodes': [], 'meshes': [],
        'scenes': [{'nodes': list(range(len(meshes)))}], 'scene': 0,
        'images': [{'uri': f'{src}.png'} for src in ('finish', 'nap', 'orm')],
        'textures': [{'source': i} for i in range(3)],
        'materials': [
            {'name': 'Enamel', 'pbrMetallicRoughness': {'baseColorTexture': {'index': 0},
             'metallicRoughnessTexture': {'index': 2}}, 'normalTexture': {'index': 1},
             'occlusionTexture': {'index': 2}},
            {'name': 'Amber', 'emissiveFactor': [1., .155, .038],
             'pbrMetallicRoughness': {'metallicFactor': .1, 'roughnessFactor': .21}},
            {'name': 'Ice', 'emissiveFactor': [.037, .92, .59],
             'pbrMetallicRoughness': {'metallicFactor': .1, 'roughnessFactor': .21}},
        ],
    }
    data = bytearray()

    def accessor(array, dim):
        buf = np.ascontiguousarray(array, dtype='<f4' if dim > 1 else '<u4')
        assert np.isfinite(buf).all(), name
        gltf['bufferViews'].append({'buffer': 0, 'byteOffset': len(data), 'byteLength': buf.nbytes})
        data.extend(buf.tobytes())
        acc = {'bufferView': len(gltf['bufferViews'])-1, 'componentType': 5126 if dim > 1 else 5125,
               'count': len(buf), 'type': f'VEC{dim}' if dim > 1 else 'SCALAR'}
        if dim > 1:
            acc.update(min=buf.min(axis=0).tolist(), max=buf.max(axis=0).tolist())
        gltf['accessors'].append(acc)
        return len(gltf['accessors'])-1

    tris = 0
    for mesh in meshes:
        prims = []
        for material, pieces in mesh.surfaces.items():
            p, n, uv, col, ix = combined(pieces)
            if mesh.name in ('Body', 'Optic') and material == 0:
                col *= occlusion(p, n, ix)
            assert 0 <= ix.min() and ix.max() < len(p)
            tris += len(ix)
            prims.append({'material': material, 'indices': accessor(ix.ravel(), 1), 'attributes': {
                'POSITION': accessor((p-mesh.pivot)*.001, 3), 'NORMAL': accessor(n, 3),
                'TEXCOORD_0': accessor(uv, 2), 'COLOR_0': accessor(col, 3)}})
        gltf['nodes'].append({'name': mesh.name, 'mesh': len(gltf['meshes']), 'translation': (mesh.pivot*.001).tolist()})
        gltf['meshes'].append({'name': mesh.name, 'primitives': prims})
    gltf['buffers'].append({'uri': name+'.bin', 'byteLength': len(data)})
    (OUT / (name+'.bin')).write_bytes(data)
    (OUT / (name+'.gltf')).write_text(json.dumps(gltf, separators=(',', ':')), encoding='utf-8')
    print(f'{name}: {tris} input triangles', flush=True)
