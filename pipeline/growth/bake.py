"""Make hero geometry, cutout atlases and view-independent sliced LODs from glTF.

Run harvest.py, then this script (numpy, scipy, Pillow, numba, fast-simplification).
Run pack.gd with the Godot editor binary in the private work project afterwards.
"""
# [FICTIONAL] Wind weights and plant variation control visual motion.
from pathlib import Path
from dataclasses import dataclass
import json
import struct
import numpy as np
from PIL import Image
from scipy import ndimage, sparse
from scipy.spatial import cKDTree
from numba import njit
import fast_simplification
from harvest import PLANTS, RAW

OUT = RAW.parent / 'meadow'
OUT.mkdir(exist_ok=True)
# First 14 addresses get a full 1k tile, the last two tiles each hold four
# small specimens. Reserve adjacent scan pairs for summer / cured grass.
SLOTS = [PLANTS[0], PLANTS[13], PLANTS[0] + '_dry', PLANTS[13] + '_dry',
         PLANTS[12], PLANTS[11], PLANTS[6], 'fir_sapling_medium_branches',
         PLANTS[8], PLANTS[9], 'island_tree_01_leaves', 'tree_small_02_leaves',
         'fir_sapling_medium_twigs', 'island_tree_01_branches',
         PLANTS[1], PLANTS[2], PLANTS[3], PLANTS[4], PLANTS[5], PLANTS[10],
         PLANTS[14], 'tree_small_02_branch']


def bleed(img):
    empty = img[..., 3] < 64
    if empty.any() and not empty.all():
        near = ndimage.distance_transform_edt(empty, return_distances=False, return_indices=True)
        img[empty, :3] = img[near[0][empty], near[1][empty], :3]
    return img


def atlases():
    maps = []
    details = []
    for key in SLOTS:
        name = next(k for k in PLANTS if key.startswith(k))
        path = RAW / name / 'textures'
        def rgb(label):
            return np.array(Image.open(path / (label + '_1k.jpg')).convert('RGB').resize((1024, 1024)))
        surface = key.removesuffix('_dry')
        color = rgb(key + '_diff')
        normal = rgb(surface + '_nor_gl')
        arm = rgb(surface + '_arm')
        alpha = np.full((1024, 1024), 255, np.uint8)
        if (path / (surface + '_alpha_1k.jpg')).exists():
            alpha = rgb(surface + '_alpha')[..., 0]
        # Retain fine cavities, not the studio's baked shadows, under the game sun.
        color = (color * (0.64 + 0.36 * arm[:, :, :1] / 255)).astype('u1')
        maps.append(bleed(np.dstack((color, alpha))))
        details.append(np.dstack((normal[:, :, :2], arm[:, :, 1])))
    for source, name in ((maps, 'canopy'), (details, 'micro')):
        tiles = source[:14]
        for i in (14, 18):
            tiny = [np.asarray(Image.fromarray(t).resize((512,512), Image.Resampling.BOX))
                    for t in source[i:i+4]]
            tiles.append(np.vstack((np.hstack(tiny[:2]), np.hstack(tiny[2:]))))
        img = np.vstack([np.hstack(tiles[i:i+4]) for i in range(0, 16, 4)])
        Image.fromarray(img).save(OUT / (name + '.png'), compress_level=1)
    return np.stack(maps)


def unit(x):
    return x / np.maximum(1.e-9, np.linalg.norm(x, axis=-1, keepdims=True))


@dataclass
class Part:
    pos: np.ndarray
    norm: np.ndarray
    uv: np.ndarray
    idx: np.ndarray
    slot: int

    def islands(self):
        edges = self.idx[:, (0, 1, 1, 2)].reshape(-1, 2)
        graph = sparse.coo_matrix((np.ones(len(edges), 'u1'), edges.T),
                                  shape=(len(self.pos), len(self.pos)))
        return sparse.csgraph.connected_components(graph, directed=False)[1]

    def select(self, faces):
        chosen = self.idx[faces]
        verts, idx = np.unique(chosen, return_inverse=True)
        return Part(self.pos[verts], self.norm[verts], self.uv[verts], idx.reshape(-1, 3), self.slot)

    def simplify(self, count):
        pos, idx = fast_simplification.simplify(self.pos, self.idx, target_count=count)
        closest = cKDTree(self.pos).query(pos)[1]
        return Part(pos, self.norm[closest], self.uv[closest], idx, self.slot)


def specimen(plant, variant):
    name = PLANTS[plant]
    folder = RAW / name
    gltf = json.loads((folder / (name + '_1k.gltf')).read_bytes())
    raw = (folder / gltf['buffers'][0]['uri']).read_bytes()
    def attr(i):
        a = gltf['accessors'][i]
        b = gltf['bufferViews'][a['bufferView']]
        offset = b.get('byteOffset', 0) + a.get('byteOffset', 0)
        count = a['count'] * {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
        return np.frombuffer(raw, {5126:'f4', 5123:'u2', 5125:'u4'}[a['componentType']],
                             count=count, offset=offset).reshape(a['count'], -1)
    parts = []
    for item in gltf['meshes'][variant]['primitives']:
        at = item['attributes']
        mat = gltf['materials'][item['material']]['pbrMetallicRoughness']['baseColorTexture']
        src = gltf['textures'][mat['index']]['source']
        key = Path(gltf['images'][src]['uri']).name.removesuffix('_diff_1k.jpg')
        # Both island trees use identical twig and leaf photographs.
        if key.startswith('island_tree_02_'):
            key = key.replace('island_tree_02_', 'island_tree_01_')
        slot = SLOTS.index(key)
        uv = attr(at['TEXCOORD_' + str(mat.get('texCoord', 0))])
        if 'extensions' in mat:
            xform = mat['extensions']['KHR_texture_transform']
            uv = (uv * xform['scale'] + xform['offset']).astype('f4')
        pos = attr(at['POSITION'])
        if name == 'namaqualand_stones_01':
            pos = pos - [pos[:, 0].mean(), 0, pos[:, 2].mean()]
        parts.append(Part(pos.astype('f4'), attr(at['NORMAL']), uv,
                          attr(item['indices']).astype('i4').reshape(-1, 3), slot))
    return parts


def leaf_planes(part, vertices, keep, spread, labels=None):
    # Each leaf in the original is a contiguous, curved grid. Preserve the individual
    # stem attachments, UV islands, sizes and orientations; fit a ruled quad to each.
    one_size = labels is not None
    if not one_size:
        labels = part.islands()
    sizes = np.bincount(labels)
    chosen = np.flatnonzero(sizes == vertices)
    rng = np.random.default_rng(741)
    chosen = chosen[rng.random(len(chosen)) < keep]
    groups = np.argsort(labels, kind='stable')
    offsets = sizes.cumsum() - sizes
    ids = groups[offsets[chosen, None] + np.arange(vertices)]
    uv = part.uv[ids]
    top = uv.min(1)
    bottom = uv.max(1)
    quad = np.stack((top, np.stack((bottom[:, 0], top[:, 1]), -1), bottom,
                     np.stack((top[:, 0], bottom[:, 1]), -1)), 1)
    src = np.concatenate((uv - uv.mean(1, keepdims=True), np.ones((*uv.shape[:2], 1))), 2)
    # Centre the least squares fit, then expand a little to conserve projected area.
    fit = np.linalg.pinv(src) @ part.pos[ids]
    pos = ((quad - uv.mean(1, keepdims=True)) @ fit[:, :2]) * spread + fit[:, 2:]
    normals = unit(part.norm[ids].mean(1)).repeat(4, 0)
    idx = (np.arange(len(quad))[:, None] * 4 + [0, 1, 2, 0, 2, 3]).reshape(-1, 3)
    reduced = Part(pos.reshape(-1, 3), normals, quad.reshape(-1, 2), idx, part.slot)
    if one_size:
        return [reduced]
    other = sizes[labels[part.idx[:, 0]]] != vertices
    return [reduced, part.select(other)] if other.any() else [reduced]


def prune_branches(part):
    # Retain full tube topology at the cambium; tiny outer twigs are masked by leaves.
    label = part.islands()
    length = np.zeros((label.max() + 1, 3))
    for dim in range(3):
        a = part.pos[:, dim]
        length[:, dim] = ndimage.maximum(a, label, np.arange(len(length))) - ndimage.minimum(a, label, np.arange(len(length)))
    return part.select(np.linalg.norm(length, axis=1)[label[part.idx[:, 0]]] > .275)


def fine_crown(part):
    groups = part.islands()
    sizes = np.bincount(groups)
    crown = []
    for length in np.unique(sizes):
        crown.extend(leaf_planes(part, length, 1., 1.10, groups))
    return crown


def meadow(size, count, seed, upright, short=False):
    # Draw from bent turf, uncut meadow and Bermuda seed spikes. The scans are
    # separate crowns: distribute their roots over a patch before projection.
    rng = np.random.default_rng(seed)
    result = []
    sources = ([(13, 0), (13, 1), (13, 2), (0, 4), (0, 5), (14, 9), (14, 12)]
               if upright else [(0, 0), (0, 6), (0, 7), (13, 0), (14, 7), (14, 9)])
    if short:
        sources = [(14, i) for i in (8, 4, 17, 3, 18, 6, 16)]
    for n in range(count):
        blade = specimen(*sources[n % len(sources)])[0]
        a = rng.uniform(0, np.pi*2)
        rot = np.array([[np.cos(a),0,np.sin(a)], [0,1,0], [-np.sin(a),0,np.cos(a)]])
        r = size * np.sqrt((n+.5)/count)
        offset = np.array([np.cos(n*2.4),0,np.sin(n*2.4)]) * r
        height = rng.uniform(.8,1.24) * (1.08 if upright else .93) * (1. - .24*r/size)
        blade.pos = ((blade.pos @ rot)*[.88, height, .88] + offset).astype('f4')
        blade.norm = (blade.norm @ rot).astype('f4')
        result.append(blade)
    return result


class Crown:
    """Sky access and outward normals from the actual distribution of fronds."""
    def __init__(self, leaves):
        points = leaves.pos
        self.origin = points.min(0)
        self.scale = 56. / max(np.ptp(points, axis=0))
        cells = self.cells(points)
        density = np.bincount(np.ravel_multi_index(cells, (66,)*3),
                              minlength=66**3).reshape((66,)*3).astype('f4')
        density = ndimage.gaussian_filter(np.log1p(density), 1.28)
        # A broad skylight cone and a much narrower local cavity. No baked sun.
        sky = np.cumsum(ndimage.gaussian_filter(density, 2.1)[:, ::-1], axis=1)[:, ::-1]
        self.light = .47 + .67*np.exp(-sky/(.47*sky.max()) - density/(1.3*density.max()))
        self.slope = np.stack(np.gradient(ndimage.gaussian_filter(density, 1.7)), -1)

    def cells(self, pos):
        return tuple(np.clip(np.rint((pos-self.origin)*self.scale+5), 0, 65).astype('i4').T)

    def normals(self, pos, radial):
        gradient = -self.slope[self.cells(pos)]
        return unit(.72*unit(gradient) + radial + [0, .32, 0])

    def shade(self, part):
        return self.light[self.cells(part.pos)]


def whorl(part, angle):
    # A staggered, shorter whorl under each sparse conifer branch, about
    # the same leader. The scanned needles and their twigs stay together.
    c, s = np.cos(angle), np.sin(angle)
    rot = np.array([[c,0,s], [0,1,0], [-s,0,c]], 'f4')
    pos = (part.pos @ rot) * np.array([.91, .908, .91], 'f4')
    return Part(pos, part.norm @ rot, part.uv, part.idx, part.slot)


def save(name, parts, height, crown=None):
    with (OUT / (name + '.bin')).open('wb') as out:
        vertex_count = sum(len(p.pos) for p in parts)
        faces = sum(len(p.idx) for p in parts)
        out.write(struct.pack('<II', vertex_count, 3 * faces))
        for field in ('pos', 'norm', 'uv'):
            for p in parts:
                getattr(p, field).astype('<f4').tofile(out)
        for p in parts:
            np.column_stack((np.full(len(p.pos), p.slot), p.pos[:, 1] / height)).astype('<f4').tofile(out)
        for p in parts:
            # Geometry and baked slices share the same light volume. Only raw
            # geometry needs it as a vertex attribute; slices carry it in RGB.
            if crown is not None and p.slot >= 0:
                np.clip(crown.shade(p)**2 * 255,0,255).astype('u1').tofile(out)
            else:
                out.write(bytes([255])*len(p.pos))
        base = 0
        for p in parts:
            (base + p.idx[:, ::-1]).astype('<i4').tofile(out)
            base += len(p.pos)
        print(name, faces, flush=True)


@njit(cache=True)
def project(p, uv, faces, texture, zbuffer, color, light):
    # Orthographic z-buffer for each slab, including alpha-tested foliage behind holes.
    size = zbuffer.shape[1]
    for a, b, c in faces:
        ax, ay, az = p[a]
        bx, by, bz = p[b]
        cx, cy, cz = p[c]
        layer = min(len(zbuffer)-1, max(0, int((az + bz + cz) / 3)))
        det = (bx-ax)*(cy-ay) - (by-ay)*(cx-ax)
        if abs(det) < 1.e-6:
            continue
        for y in range(max(0, int(min(ay, by, cy))), min(size, 1 + int(max(ay, by, cy)))):
            for x in range(max(0, int(min(ax, bx, cx))), min(size, 1 + int(max(ax, bx, cx)))):
                s = ((x-ax)*(cy-ay)-(y-ay)*(cx-ax))/det
                t = ((y-ay)*(bx-ax)-(x-ax)*(by-ay))/det
                r = 1.0-s-t
                if min(s,t,r) < 0:
                    continue
                z = r*az+s*bz+t*cz
                if z <= zbuffer[layer,y,x]:
                    continue
                u = int((r*uv[a,0]+s*uv[b,0]+t*uv[c,0])*1024) % 1024
                v = int((r*uv[a,1]+s*uv[b,1]+t*uv[c,1])*1024) % 1024
                if texture[v,u,3] <= 100:
                    continue
                zbuffer[layer,y,x] = z
                shade = r*light[a]+s*light[b]+t*light[c] if len(light) else 1.
                for k in range(3):
                    color[layer,y,x,k] = min(255,texture[v,u,k]*shade)
                color[layer,y,x,3] = 255


class Slices:
    def __init__(self):
        self.sheet = np.zeros((4096,4096,4), 'u1')
        self.large = 0
        self.small = 12 * 16

    def place(self, image, size):
        if size == 512:
            assert self.large < 48
            x, y = self.large % 8, self.large // 8
            self.large += 1
        else:
            assert self.small < 256
            x, y = self.small % 16, self.small // 16
            self.small += 1
        x *= size
        y *= size
        img = Image.fromarray(image).resize((size, size), Image.Resampling.BOX)
        self.sheet[y:y+size,x:x+size] = bleed(np.array(img))
        return np.array([x, y])

    @staticmethod
    def spray(low, ext, offset, size):
        # A single shallow, bowed ribbon is four triangles like crossed
        # quads, but never draws a repeated X on the ground under a high lens.
        strip = np.array([[0,0], [.48,0], [1,0], [0,1], [.48,1], [1,1]])
        uv = (offset + 8.5 + strip * (size-17)) / 4096.
        depth = np.array([.43,.55,.38,.51,.63,.46])
        pos = low + ext*np.column_stack((strip,depth))
        normal = unit(np.column_stack((strip[:,0]-.5, np.ones(6), depth-.5)))
        return Part(pos, normal, uv, np.array([[0,1,4],[0,4,3],[1,2,5],[1,5,4]]), -1)

    def bake(self, parts, maps, size, layers, grid, crown=None, blades=False):
        points = np.vstack([p.pos for p in parts])
        low, high = points.min(0), points.max(0)
        ext = high-low
        center = (high+low)*0.5
        result = []
        # Turf gets inclined sprays only. A flat overhead reconstruction reads
        # as a floating disc from ankle height, particularly on a bank.
        planes = ([0,1,2],) if blades else ([0,1,2], [2,1,0], [0,2,1])
        light = [crown.shade(p) if crown else np.empty(0, 'f4') for p in parts]
        for axes in planes:
            ss = 2*size
            zbuf = np.full((layers, ss, ss), -1., 'f4')
            rgba = np.zeros((layers, ss, ss, 4), 'u1')
            for part, weight in zip(parts, light):
                # The trunk is already solid in the upright views. A horizontal cut
                # through it would read as a floating ring when seen from the road.
                if axes[2] == 1 and part.slot in (4, 5, 7, 8):
                    continue
                pos = (part.pos[:,axes] - low[axes]) / ext[axes]
                pos[:,:2] = pos[:,:2] * (ss-34) + 16.5
                pos[:,2] *= layers
                project(np.ascontiguousarray(pos), part.uv, part.idx, maps[part.slot], zbuf, rgba, weight)
            for i in range(layers):
                offset = self.place(rgba[i], size)
                if blades:
                    result.append(self.spray(low,ext,offset,size))
                    continue
                coords = np.linspace(0, 1, grid+1)
                planar = np.stack(np.meshgrid(coords, coords), -1).reshape(-1,2)
                uv = (offset + 8.5 + planar * (size-17)) / 4096.
                depth = np.full(len(uv), i+.5)
                faces = []
                step = (ss-34)/grid
                for j, (x, y) in enumerate(planar):
                    x, y = int(16.5+x*(ss-34)), int(16.5+y*(ss-34))
                    patch = zbuf[i, max(0, int(y-step)):int(y+step), max(0,int(x-step)):int(x+step)]
                    if np.any(patch >= 0):
                        depth[j] = patch[patch>=0].mean()
                    if j%(grid+1)<grid and j//(grid+1)<grid and np.any(zbuf[i,y-1:int(y+step+2),x-1:int(x+step+2)]>=0):
                        faces.extend(((j,j+1,j+grid+2),(j,j+grid+2,j+grid+1)))
                if not faces:
                    continue
                pos = np.empty((len(uv),3))
                pos[:,axes] = np.column_stack((planar, ((i+.5)*.32 + depth*.68)/layers))
                pos = low + ext*pos
                norm = (pos-center) / ext
                if crown:
                    norm = crown.normals(pos, norm)
                result.append(Part(pos, unit(norm), uv, np.array(faces), -1))
        return result


def pasture(sheets, maps):
    # An offset pair of curved fans, not two copies through the same axis.
    # One dense green heart and a looser shoulder carrying taller culms.
    result = []
    for size, count, seed, yaw, dx, dz in [(.145, 34, 248, -.48, -.063, -.045),
                                           (.134, 27, 931, .78, .072, .046)]:
        tuft = meadow(size, count, seed, False)
        tuft += meadow(size*.8, 13, seed+1, True)
        fan = sheets.bake(tuft, maps, 256, 1, 1, blades=True)[0]
        c, s = np.cos(yaw), np.sin(yaw)
        rot = np.array([[c,0,s], [0,1,0], [-s,0,c]])
        fan.pos = fan.pos @ rot + [dx, 0, dz]
        fan.norm = fan.norm @ rot
        result.append(fan)
    save('pasture', result, max(p.pos[:,1].max() for p in result))


def petals(sheets, maps, plant):
    # A low side photograph loses nearly all of an upward-facing flower head.
    # Take a second projection down onto it from across the row. Reproject
    # the curved sheet back to the plant, so the head has a visible top.
    c, s = np.cos(.74), np.sin(.74)
    view = np.array([[0,-s,c], [0,c,s], [-1,0,0]])
    tilted = [Part(p.pos @ view, p.norm @ view, p.uv, p.idx, p.slot) for p in plant]
    cap = sheets.bake(tilted, maps, 256, 1, 1, blades=True)[0]
    # Follow the stem in depth; otherwise the oblique view floats halfway
    # up the stalk and the head falls short of its side-on counterpart.
    cap.pos[:,2] = cap.pos[:,1]*(s/c) + .43*(cap.pos[:,2] - cap.pos[:,2].mean())
    cap.pos = cap.pos @ view.T
    cap.norm = cap.norm @ view.T
    return cap


def build():
    maps = atlases()
    sheets = Slices()
    flowers = []
    # Internal ids are botanical groups only. Source names and authors in SOURCES.txt.
    for name, plant, variant in [('sward',0,0), ('oat',0,4), ('lion',1,0), ('nettle',2,4),
                                  ('fern',3,2), ('daisy',4,2), ('scrub',5,1), ('hedge',6,3),
                                  ('fir',7,0), ('spruce',7,1), ('lime',8,0), ('stone',9,0),
                                  ('flint',10,1), ('alder',11,0), ('oak',12,0),
                                  ('bent',13,0), ('spike',14,9)]:
        parts = specimen(plant, variant)
        height = max(p.pos[:,1].max() for p in parts)
        crown = None
        if plant in (7, 8, 11, 12):
            trunk = parts[2 if plant == 11 else 0]
            branches = [p for p in parts if p is not trunk]
            angle = 2.23 + variant*.86
            if plant == 7:
                branches.append(whorl(parts[1], angle))
            crown = Crown(parts[1])
            mid = [trunk.simplify(760)] + sheets.bake(branches, maps, 512, 3, 9, crown)
            save(name + '_wood', mid, height, crown)
            save(name + '_far', sheets.bake([trunk]+branches, maps, 256, 1, 3, crown), height)
            if plant == 7:
                needles, twigs = leaf_planes(parts[1], 10, .36, 1.57)
                parts = [trunk, parts[2], twigs.simplify(23000), needles, whorl(needles, angle)]
            elif plant == 11:
                parts = [trunk, parts[0].simplify(19500)] + fine_crown(parts[1])
            else:
                parts = [trunk, prune_branches(parts[2])] + leaf_planes(parts[1], 21, .74, 1.27)
        elif plant == 6:
            crown = Crown(parts[1])
            save(name + '_wood', sheets.bake(parts, maps, 256, 3, 4, crown), height)
            save(name + '_far', sheets.bake(parts, maps, 256, 1, 1, crown), height)
        elif plant == 9:
            save(name + '_far', [parts[0].simplify(360)], height)
            parts = [parts[0].simplify(5500)]
        elif plant == 10:
            parts = [parts[0].simplify(180)]
        elif plant in (0, 13, 14):
            save(name, parts, height)
            continue
        else:
            proxy = sheets.bake(parts, maps, 256, 1, 1, blades=True)
            if plant in (1, 4):
                flowers.append((name, parts, proxy, height))
            else:
                save(name + '_far', proxy, height)
        save(name, parts, height, crown)
    runners = meadow(.096, 7, 336, False, short=True)
    save('stubble', runners, max(p.pos[:,1].max() for p in runners))
    for name, width, stems, seed, upright, tile in [
            ('turf', .14, 25, 398, False, 512), ('hay', .19, 21, 474, True, 512),
            ('swathe', .39, 98, 892, True, 512)]:
        patch = meadow(width, stems, seed, upright)
        if name == 'hay':
            patch += meadow(.177, 29, 823, False)
        save(name, sheets.bake(patch, maps, tile, 1, 1, blades=True),
             max(p.pos[:,1].max() for p in patch))
    pasture(sheets, maps)
    for name, plant, side, height in flowers:
        save(name + '_far', side + [petals(sheets, maps, plant)], height)
    Image.fromarray(sheets.sheet).save(OUT / 'groves.png', compress_level=1)


if __name__ == '__main__':
    build()
