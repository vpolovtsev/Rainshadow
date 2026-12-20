# [FICTIONAL] Fit an upright photographic specimen to the occupied wall.
"""Ziggy Van Onacker, Sandbag - Photogrammetry. See reference/people/SOURCES.txt.

Work from the original triangle scan. Preserve the sewn ridge and the folded
mouth. Remove the floor, seal the standing end and distribute the fill along
the bed of the wall. A second set of indices uses the same fitted positions.
"""
from hashlib import sha256
from struct import pack

import fast_simplification
import numpy as np
import trimesh
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation

from fieldkit import Batch, OUT, CANVAS, rgb
from source import REF, Original, Panel

KEY = '9b7d708af'
DIGEST = '6197f78b2cf9a85b999be1adb795d91a30e065641c57e7cf94b8f833ea016dd0'


def close(verts, faces):
    # The upright scan has a room floor. Remove the plane and everything
    # below the selected boundary. Its two boundaries
    # comprise the standing base and a five-edge scanner pinhole.
    shell = trimesh.Trimesh(verts, faces[(verts[faces, 0] > 4.3).all(axis=1)])
    shell.remove_unreferenced_vertices()
    border = np.bincount(shell.edges_unique_inverse) == 1
    edges = shell.edges[border[shell.edges_unique_inverse]]
    successor = dict(edges)
    assert len(successor) == len(edges)
    points, cells = [shell.vertices], [shell.faces]
    count = len(shell.vertices)
    while successor:
        first = next(iter(successor))
        ring = []
        i = first
        while True:
            ring.append(i)
            i = successor.pop(i)
            if i == first:
                break
        rim = np.asarray(ring)
        p = shell.vertices[rim]
        if len(rim) > 100:
            # Turn the cut inwards, narrowing the depth faster than the
            # width. Leave a short cloth roll along its final closed edge.
            for advance, height, breadth in ((.74, .78, .975), (1.23, .34, .921),
                                              (1.52, .11, .915), (1.66, .064, .89)):
                q = (p-p.mean(0))*[.33, height, breadth]+p.mean(0)
                q[:, 0] -= advance
                q[:, 1] += .186*np.sin(q[:, 2]*1.14)+advance*.227
                q[:, 2] += .093*np.cos(q[:, 1]*1.81)
                extra = count+np.arange(len(p))
                count += len(p)
                points.append(q)
                b, c = np.roll(rim, -1), np.roll(extra, -1)
                cells.extend((np.c_[b, rim, extra], np.c_[extra, c, b]))
                rim = extra
            p = q
        points.append(p.mean(0, keepdims=True))
        cells.append(np.c_[np.roll(rim, -1), rim, np.full(len(rim), count)])
        count += 1
    surface = trimesh.Trimesh(np.vstack(points), np.vstack(cells), process=False)
    assert surface.is_watertight and surface.is_winding_consistent
    if surface.volume < 0:
        surface.invert()
    return surface


def recumbent(q):
    x, y, z = q.T
    # Subtract the lean in the scan before compressing its two main axes.
    height = y-np.interp(x, [3, 7, 12, 19, 26, 33, 39, 42],
                         [5.1, 5.8, 7.25, 7.8, 7.1, 6.8, 7.8, 9.1])
    width = z-np.interp(x, [3., 8., 15., 24., 32., 40.],
                       [1.8, -.42, -2.39, -4.62, -5.93, -8.91])
    along = (x-22.25)*.01841
    high = height*.0102
    wide = width*.01726
    high -= .020*np.clip((x-30.)/9., 0., 1.)**2
    return np.column_stack((along, high, wide))


def material(original, panel, points, bent):
    # Keep the photo's larger stains and the shadow under its seam.
    # Let the tiled CC0 hessian supply near-field relief and the thread.
    albedo = original.texture(original.materials[0]['pbrMetallicRoughness']['baseColorTexture'])
    image = np.asarray(albedo.convert('RGB'), 'f')/255.
    x, y = (panel.uv%1.*albedo.size).astype(int).T
    colors = image[y, x]
    tree = cKDTree(bent)
    distances, source = tree.query(points, k=6)
    weight = 1./(.002+distances)
    weight /= weight.sum(1)[:, None]
    swatch = (colors[source]*weight[:, :, None]).sum(axis=1)
    tone = swatch@np.array([.263, .652, .085])
    # Lift the very darkest self-shadow in the photographed knot.
    sample = np.clip((tone/.721)**1.27, .37, 1.48)
    return sample[:, None]*np.clip(.61+.39*swatch/np.maximum(.21, tone[:, None]), .75, 1.19)


def capture():
    path = REF/'models'/(KEY+'.glb')
    if sha256(path.read_bytes()).hexdigest() != DIGEST:
        raise ValueError('Wrong scan. See reference/people/SOURCES.txt')
    model = Original(KEY)
    scan = model.panels[0]
    axis = np.array([[0., -.53952539, -.84196933], [1., 0., 0.],
                     [0., -.84196933, .53952539]])
    q = scan.position@axis
    shell = close(q, scan.faces)
    points = recumbent(shell.vertices)
    high, faces = fast_simplification.simplify(points, shell.faces, target_count=4380, agg=5)
    # A collapse at the knot can leave two coincident triangles whose
    # normals oppose each other. Retire both halves of such a doublet.
    _, mapped, counts = np.unique(np.sort(faces, axis=1), axis=0, return_inverse=True, return_counts=True)
    faces = faces[counts[mapped.reshape(-1)] == 1]
    assert trimesh.Trimesh(high, faces, process=False).is_volume
    coarse, cells = fast_simplification.simplify(high, faces, target_count=384, agg=6)
    # The low mesh may only reference existing vertices of this same bag.
    # Select distinct representatives in the high-resolution triangle set.
    _, candidates = cKDTree(high).query(coarse, k=24)
    chosen = set()
    ids = []
    for row in candidates:
        k = next(i for i in row if i not in chosen)
        chosen.add(k)
        ids.append(k)
    low = np.asarray(ids)[cells]
    assert trimesh.Trimesh(high, low, process=False).is_volume
    tint = material(model, scan, high, recumbent(q))
    return high, faces, low, tint

def lay(points, layer, i, rng):
    length = .673
    count = 5-layer%2
    # Preserve the two delivery seats. The folded mouth can hang over
    # the end of the course but must not obstruct either seated palm.
    carried = layer == 3 and i in (0, 3)
    flip = (1 if i==0 else -1) if carried else rng.choice([-1., 1.])
    side = -flip if carried else rng.choice([-1., 1.])
    x, y, z = points.T.copy()
    rim = np.clip((-x-.282)/.071, .0, 1.)
    y *= 1.-.22*rim
    x += .016*rim*(y/.12)**2
    # Pull the gathered cloth inward along the free end. Keep the same
    # outside silhouette over both sets of gloves on the fitted pieces.
    f = np.clip((x-.174)/.165, 0., 1.)
    z += f*(.071 if carried else rng.uniform(.039, .101))
    y += f*.018
    w = (x/.36)**2
    height = rng.uniform(.010, .031)
    wave = rng.uniform(.0, 6.28)
    # The underside presses against the curved courses below. A shallow
    # ridge, an opposing roll and the load above vary across each layer.
    y += w*height-.012+.006*np.sin(x*14.+wave)
    z += np.sin(8.*x+wave)*.011
    x += .012*np.cos(11.*z+wave)
    if not carried:
        y *= rng.uniform(.921, 1.052)
        z *= rng.uniform(.92, 1.09)
    yaw = rng.uniform(-.19, .19) if not carried else .048*flip
    pitch = rng.uniform(-.143, .143) if not carried else -.016
    cant = rng.uniform(-.064, .064) if not carried else .009
    turn = Rotation.from_euler('yxz', [yaw, pitch, cant]).as_matrix()
    center = (i-(count-1)*.5)*length+rng.uniform(-.015, .015)
    pos = [center, .082+layer*.203, .019*layer+rng.uniform(-.04, .04)]
    return np.column_stack((x*flip, y, z*side))@turn.T+pos, side*flip < 0


def sacks():
    source, faces, low, colors = capture()
    a = Batch()
    rng = np.random.default_rng(835)
    far = []
    offset = 0
    for layer in range(4):
        for i in range(5-layer%2):
            p, mirror = lay(source, layer, i, rng)
            tri = faces[:, ::-1] if mirror else faces
            cloth = trimesh.Trimesh(p, tri, process=False)
            assert cloth.is_volume and cloth.volume > .025
            # Each normal belongs to the final shape under compression.
            a.parts.append(Panel(p, cloth.vertex_normals, np.zeros((len(p), 2)), tri, 0))
            hue = rng.choice([rgb('d1ab73'), rgb('bc995f'), rgb('a78a60'),
                              rgb('bfa26c'), rgb('baa177'), rgb('c4a474')])
            # Vary the dye with the contact along each folded edge.
            lower = np.clip((p[:, 1]-.203*layer)/.15, .0, 1.)
            shade = (.766+.274*lower)*(1.-.061*(3-layer))
            a.colours.append(hue*colors*shade[:, None])
            a.mark(CANVAS, layer*.225+i*.035, 1.5)
            far.append((low[:, ::-1] if mirror else low)+offset)
            offset += len(p)
    a.save('parapet')
    tris = np.vstack(far)
    with (OUT/'parapet.bin').open('ab') as f:
        f.write(b'LOD1'+pack('<I', tris.size))
        f.write(tris[:, ::-1].astype('<u4').tobytes())
    print('parapet distant', len(tris))


if __name__ == '__main__':
    sacks()
