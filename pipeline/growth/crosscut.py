"""[FICTIONAL] Split the original scan, keep the live crown and make matched torn faces.

Run after the headless pipeline/growth/scan_wood.gd export. Only the
stump, the two fracture surfaces and a narrow band of extra fibres are
stored. The standing and moving trees share their full foliage meshes.
"""
from pathlib import Path
import sys
import numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix, csgraph

ROOT = Path(__file__).resolve().parents[2] 
WORK = ROOT / '.work/wood47'
sys.path.insert(0, str(WORK / 'deps'))
import shapely as shape

# Centre, height and nominal radius in each source's local metres.
# These marks pick a section under the first major fork. The boundary
# of that section is the actual triangulated tree, including its lean.
STEMS = {
    'fir': (.010, .473, .001, .037),
    'spruce': (.007, .369, .001, .037),
    'lime': (-.089, .528, -.273, .233),
    'alder': (.029, .415, -.032, .076),
    'oak': (.022, .198, -.009, .201),
}


def read(name):
    with (WORK / (name+'.bin')).open('rb') as f:
        n, m = np.fromfile(f, '<u4', count=2).astype(int)
        fields = [np.fromfile(f, '<f4', count=n*k).reshape(n, k) for k in [3, 3, 2, 2, 4]]
        e = np.fromfile(f, '<i4').reshape(-1, 3)
        assert m == e.size
    return np.column_stack(fields).astype(float), e


def signed(v, axis):
    # Match the vertex evaluation in fracture.gdshaderinc. The cut between
    # two vertices interpolates linearly, even on an irregular long edge.
    x, y, z = (v[:, :3] - axis[:3]).T / axis[3]
    tear = .36*x - .207*z + .192*np.sin(x*7.6+z*2.64) + .093*np.sin(z*17.72-x*4.7)
    return np.where(v[:, 8] > 9.5, 1., (y - np.clip(tear, -.58, .58))*axis[3])


def clip(v, faces, axis):
    side = signed(v, axis)
    across = side[faces] <= 0.
    base = faces[across.all(1)]
    parts = []
    border = []
    other = []
    for tri in faces[across.any(1) & ~across.all(1)]:
        rim, cut = [], []
        for j, a in enumerate(tri):
            b = tri[(j + 1) % 3]
            if side[a] <= 0.:
                rim.append(a)
            if (side[a] <= 0.) != (side[b] <= 0.):
                fraction = side[a] / (side[a] - side[b])
                vertex = v[a] + (v[b] - v[a])*fraction
                vertex[3:6] /= max(1e-8, np.linalg.norm(vertex[3:6]))
                cut.append(vertex[:3])
                rim.append(len(v) + len(other))
                other.append(vertex)
        border.append(cut)
        for j in range(1, len(rim)-1):
            parts.append((rim[0], rim[j], rim[j+1]))
    unique, remap = np.unique(np.vstack([base, parts]), return_inverse=True)
    split = np.vstack([v, other])[unique]
    return split, remap.reshape(-1, 3), np.array(border)


def loops(edges):
    pts = edges.reshape(-1, 3)
    near = cKDTree(pts).query_pairs(.000045, output_type='ndarray')
    graph = coo_matrix((np.ones(len(near)), tuple(near.T)), shape=(len(pts),)*2)
    n, labels = csgraph.connected_components(graph, directed=False)
    avg = np.zeros((n, 3))
    np.add.at(avg, labels, pts)
    avg /= np.bincount(labels)[:, None]
    chains = {}
    for a, b in labels.reshape(-1, 2):
        if a == b: continue
        chains.setdefault(a, set()).add(b)
        chains.setdefault(b, set()).add(a)
    rings=[]
    while chains:
        start = min(chains, key=lambda a: len(chains[a]))
        line = [start]
        while chains.get(line[-1]):
            last = line[-1]
            following = min(chains[last])
            chains[last].remove(following)
            chains[following].remove(last)
            if not chains[last]: del chains[last]
            if not chains[following]: del chains[following]
            if following==start: break
            line.append(following)
        if len(line)>=3: rings.append(avg[line])
    return sorted(rings, key=lambda ring: -np.linalg.norm(np.ptp(ring, axis=0)))

def blank():
    return np.empty((0, 14)), np.empty((0, 3), dtype=int)


def join(parts):
    out, triangles = [], []
    start = 0
    for v, e in parts:
        out.append(v)
        triangles.append(e + start)
        start += len(v)
    return np.vstack(out), np.vstack(triangles)


def interior(pts, rng, primary):
    from scipy.spatial import Delaunay
    polygon = shape.Polygon(pts[:, [0, 2]])
    assert polygon.is_valid
    if primary:
        u, v = np.meshgrid(np.linspace(-1.66, 1.66, 131), np.linspace(-1.73, 1.73, 84))
        plane = np.stack([u.ravel(), v.ravel()], axis=1)
        plane += rng.uniform(-.386, .386, plane.shape)*[.025, .041]
        plane = plane[shape.contains_xy(polygon, *plane.T)]
        # Sharp shears make long, light fibres surrounded by dark recesses.
        # Remesh in narrow strips on both sides of each parting line.
        strips, faults = [], []
        for _ in range(16):
            point = rng.uniform(-.84, .84, 2)
            skew = rng.uniform(-.34, .05)
            half = rng.uniform(.075, .33)
            reach = rng.uniform(.054, .214)
            depth = rng.uniform(.103, .399)
            faults.append((*point, skew, half, reach, depth))
            path = np.linspace(-half, half, 10)
            for col in [-.017, -.002, .004, .021]:
                wave = .014*np.sin(20.*path) + .005*np.sin(47.2*path)
                strips.extend(point + np.stack([col + skew*path + wave, path], axis=1))
        strips = np.array(strips)
        plane = np.vstack([plane, strips[shape.contains_xy(polygon, *strips.T)]])
    else:
        plane = np.empty((0,2))
    # Split any ring segment that is absent from the triangulation. A new
    # vertex stays on its interpolated edge, so no crack enters the bark.
    for attempt in range(13):
        vertices = np.vstack([pts[:,[0,2]], plane])
        tri = Delaunay(vertices)
        e = tri.simplices
        mid = vertices[e].mean(1)
        e = e[shape.contains_xy(polygon, *mid.T)]
        if not len(e): raise ValueError('No break triangles')
        edges = np.sort(e[:, [0,1,1,2,2,0]].reshape(-1,2), axis=1)
        boundary, counts = np.unique(edges, return_counts=True, axis=0)
        pairs = set(map(tuple, boundary[counts == 1]))
        absent = [k for k in range(len(pts)) if tuple(sorted((k,(k+1)%len(pts)))) not in pairs]
        if not absent:
            assert len(pairs) == len(pts)
            break
        pts = np.insert(pts, np.array(absent)+1, (pts[absent] + np.roll(pts,-1,axis=0)[absent])*.5, axis=0)
    else:
        raise ValueError("Open boundary on a fracture")
    if not primary: return pts, e, pts
    # Exact position at the perimeter. Keep abrupt lifting in the direction
    # of the grain and leave low, stepped paths between the larger ridges.
    x, z = plane.T
    line = shape.LineString(polygon.exterior.coords)
    points = shape.points(plane)
    gap = shape.distance(points, line)
    ss = np.clip(gap/.235, 0., 1.)
    radial = ss*ss*(3.-2.*ss)
    sample = shape.line_locate_point(line, points)
    abscissa = np.linalg.norm((np.roll(pts,-1,axis=0)-pts)[:,[0,2]], axis=1)
    edge = np.interp(sample, np.cumsum(np.r_[0., abscissa]), np.r_[pts[:,1],pts[0,1]])
    grain = x + .17*z + .081*np.sin(3.36*z + .7*x)
    core = (x*.316 - z*.239 + .088*np.sin(7.62*grain+z)*np.cos(2.8*z)
            + .035*np.sin(grain*24.5+np.sin(7.4*z)) + .05*np.sin(8.4*z+x*1.6))
    rough = (rng.random(len(x))-.5)*.053 + .021*np.cos(109.*grain+z*3.1)
    # Long, abruptly torn ribbons instead of isolated, needle-like peaks.
    # Their steps mate exactly under the other face.
    shards = np.zeros_like(x)
    for j, (cx, cz, skew, half, reach, depth) in enumerate(faults):
        path = z - cz
        wave = .014*np.sin(20.*path) + .005*np.sin(47.2*path)
        off = x - cx - skew*path - wave
        lateral = np.clip(.5 + off/.006, 0., 1.)
        taper = np.clip(1. - abs(path/half)**1.58, .0, 1.)
        shape_lip = (lateral-.139) * np.exp(-np.maximum(0.,off)/reach)
        shape_lip *= np.exp(np.minimum(0.,off)/.032)
        shards += shape_lip * taper**.62 * depth * (-1 if j%3==0 else 1)
    # Fibres part in bundles. A few tongues remain long near the centre.
    for j in range(5):
        cx, cz = rng.uniform(-.72, .72, 2)
        height = rng.uniform(.39, .679)*(-1 if j%3==0 else 1)
        width, length = rng.uniform(.026,.053), rng.uniform(.097,.247)
        radius = np.hypot((x-cx+(z-cz)*.172)/width, (z-cz)/length)
        shards += height * np.clip((1.-radius)*1.54,0.,1.)**.7
    y = edge*(1.-radial) + (core+np.clip(shards,-.4,.673)+rough)*radial
    return np.vstack([pts, np.column_stack([x,y,z])]), e, pts


def cap(points, axis, rng, height, primary):
    centered = (points-axis[:3])/axis[3]
    xyz, tri, edge = interior(centered, rng, primary)
    def side(lower):
        faces = tri.copy() if lower else tri[:,::-1].copy()
        coord = xyz*axis[3]+axis[:3]
        a, b, c = coord[faces].transpose(1,0,2)
        norm = -np.cross(b-a,c-a)
        norm /= np.maximum(1e-12,np.linalg.norm(norm,axis=1)[:,None])
        assert np.mean(norm[:,1])*(1 if lower else -1) > .09
        sums = np.zeros_like(xyz)
        for j in range(3): np.add.at(sums,faces[:,j],norm)
        sums /= np.maximum(1e-12,np.linalg.norm(sums,axis=1)[:,None])
        if primary:
            # A facet at a steep change of level keeps sun on one side
            # of the exposed fibres and shadow on the other.
            p = coord[faces.ravel()]
            uv = xyz[faces.ravel()][:,[0,2]]
            normals = .58*norm.repeat(3,axis=0)+.42*sums[faces.ravel()]
            normals /= np.maximum(1e-9,np.linalg.norm(normals,axis=1)[:,None])
            faces = np.arange(len(p)).reshape(-1,3)
        else:
            p, normals, uv = coord, sums, xyz[:,[0,2]]
        slot = np.column_stack([np.full(len(p),22.),p[:,1]/height])
        light = (.5+.46*np.abs(normals[:,1])) if primary else np.full(len(p),.79)
        color = np.column_stack([light,light,light,np.ones(len(p))])
        return np.column_stack([p,normals,uv,slot,color]), faces
    return side(True),side(False),edge*axis[3]+axis[:3]


def write(name, model):
    v, tri = model
    assert np.isfinite(v).all() and len(v)>0 and tri.max()<len(v) and tri.min()>=0
    assert np.allclose(np.linalg.norm(v[:,3:6],axis=1),1.,atol=.003)
    with (WORK / (name+'.bin')).open('wb') as f:
        np.asarray([len(v), tri.size],'<u4').tofile(f)
        for a,b in [(0,3),(3,6),(6,8),(8,10),(10,14)]:
            v[:,a:b].astype('<f4').tofile(f)
        tri.astype('<i4').tofile(f)



def beams(v, axis):
    # Local bark vertices that project furthest in each direction, over
    # successive sections of the main limb. Thin, outlying sprays can bend.
    center = v[:, :3] - axis[:3]
    reach = np.linalg.norm(center[:, [0, 2]], axis=1)
    cut = signed(v, axis)
    u = center[:, 1] / (v[:,1].max()-axis[1])
    hard = (v[:, 8] < 9.5) & (cut > -.0005) & (u < .73)
    hard &= reach < (1.317 + 1.94*np.clip(u,0.,.68))*axis[3]
    hard &= u > -.019
    out = []
    angles = np.linspace(0., 2*np.pi, 12, endpoint=False)
    headings = np.stack([np.sin(angles), np.cos(angles)])
    for j in range(7):
        indices = np.flatnonzero(hard & (u >= (j/10 if j else -.02)) & (u < (j+1)/10))
        if not len(indices): continue
        projection = center[indices][:, [0,2]] @ headings
        far = np.unique(indices[projection.argmax(axis=0)])
        out += list(v[far,:3])
    assert 8 < len(out) <= 84
    return np.array(out)

def shorter(bark, faces, border, axis):
    # Keep every cut corner and UV seam. Collapse clusters on the roots,
    # using the original UVs on each surviving side of an edge.
    v = bark.copy()
    side = cKDTree(border.reshape(-1,3))
    pinned = side.query(v[:,:3])[0] < .0001
    voxels = np.rint((v[:,:3] - axis[:3]) / (axis[3]*.213))
    _, group = np.unique(voxels, axis=0, return_inverse=True)
    group = group.ravel()
    group[pinned] = group.max() + 1 + np.arange(pinned.sum())
    mean = np.zeros((int(group.max())+1, 3))
    np.add.at(mean, group, v[:,:3])
    mean /= np.maximum(1, np.bincount(group))[:,None]
    v[:,:3] = mean[group]
    a, b, c = v[faces,:3].transpose(1,0,2)
    size = np.linalg.norm(np.cross(b-a,c-a),axis=1)
    tri = faces[size>axis[3]**2*1.e-8]
    keep, remap = np.unique(tri, return_inverse=True)
    return v[keep], remap.reshape(-1,3)


def prepare(name, axis, seed):
    v, tri = read(name)
    bark, faces, border = clip(v, tri, axis)
    rings = loops(border)
    rng = np.random.default_rng(seed)
    low, high = [(bark, faces)], []
    roots, rim = [shorter(bark, faces, border, axis)], []
    height = v[:,1].max()
    for j, ring in enumerate(rings):
        bottom, top, matched_edge = cap(ring,axis,rng,height,j==0)
        low.append(bottom)
        high.append(top)
        # The fine triangulation may split an edge into several collinear
        # segments. Retain those identical vertices across the LOD change.
        base, end, _ = cap(matched_edge,axis,rng,height,False)
        roots.append(base)
        rim.append(end)
    assert len(rings[0]) >= 20
    root, butt = join(low), join(high)
    # Both faces use exactly the same triangles with opposite winding.
    assert np.array_equal(root[0][root[1][len(faces):],:3],butt[0][butt[1][:,::-1],:3])
    print(name, len(border), 'matched boundary edges.',len(root[1]),'stump faces.',len(butt[1]),'crown end faces.')
    shorter_base, shorter_end = join(roots), join(rim)
    print(name,'medium', len(shorter_base[1]),len(shorter_end[1]))
    write(name+'_heel_mid',shorter_base)
    write(name+'_cap_mid',shorter_end)
    write(name+'_heel',root)
    write(name+'_cap',butt)
    beams(v,axis).astype('<f4').tofile(WORK/(name+'_beam.bin'))


if __name__ == '__main__':
    from scipy.spatial import ConvexHull
    rock, _ = read('stone')
    rock = np.unique(rock[:,:3], axis=0)
    hull = rock[ConvexHull(rock).vertices]
    hull.astype('<f4').tofile(WORK/'stone_beam.bin')
    print(len(hull),'stone shell contacts')
    for i, (name, values) in enumerate(STEMS.items()):
        prepare(name,np.array(values),44057+i)
