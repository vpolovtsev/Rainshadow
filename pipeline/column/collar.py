"""[FICTIONAL] Cut through the game hull while retaining its baked shading.

The table registers the fixed seat to the turning meshes.
"""
import numpy as np

# Local Z and height on the artist's decks. These are positions in the
# exported mesh, not dimensions or data for the vehicle simulation.
DECK = {
    '20': (-.243, 1.533), '21': (-.017, 1.468),
    '22': (.200, 1.351), '23': (.037, 1.480),
    '30': (1.080, 1.775), '31': (.991, 1.694),
    '32': (.526, 1.541), '33': (1.308, 1.710)
}
RADIUS = .891


def split(poly, plane):
    # Sutherland-Hodgman with the same edge interpolation on both sides.
    # Keep all material coordinates, normals, AO and wear channels.
    a, b = [], []
    p = poly[-1]
    d = p[:3] @ plane[:3]+plane[3]
    for q in poly:
        e = q[:3] @ plane[:3]+plane[3]
        if (d > 0.) != (e > 0.):
            edge = p+(q-p)*(d/(d-e))
            a.append(edge)
            b.append(edge)
        (a if e > 0. else b).append(q)
        p, d = q, e
    return a, b


def aperture(key, surface):
    pos, normals, uv, faces, colour, name, *metadata = surface
    assert name == 'paintLower'
    z, y = DECK[key]
    # The last closed body surface below the inset is left intact.
    planes = [[0., -1., 0., y-.728]]
    for a in np.arange(56)*np.pi/28:
        planes.append([np.cos(a), 0., np.sin(a), -RADIUS-z*np.sin(a)])
    planes = np.asarray(planes)
    xyz = np.column_stack((pos, normals, uv, colour))
    lo = np.min(pos[faces],axis=1)
    hi = np.max(pos[faces],axis=1)
    overlap = ((hi[:,1] > y-.728) & (lo[:,0] <= .894) & (hi[:,0] >= -.894)
               & (lo[:,2] <= z+.894) & (hi[:,2] >= z-.894))
    maybe = faces[overlap]
    test = (pos[maybe] @ planes[:, :3].T + planes[:, 3])
    # Cull entirely inside triangles. Reject faces on the far side
    # of any plane before considering individual edge intersections.
    outside = (test.min(axis=1) >= 0.).any(axis=1)
    inside = test.max(axis=(1,2)) < 0.
    intact = np.vstack((faces[~overlap], maybe[outside]))
    border = []
    for idx in np.flatnonzero(~(inside | outside)):
        poly = list(xyz[maybe[idx]].astype('d'))
        # Split at the nearest part of the rim first, skipping every
        # plane that cannot trim this triangle. Avoid tiny fan slivers.
        distances = test[idx]
        active = np.where(distances.max(axis=0)>0.)[0]
        order = np.argsort(-distances[:,active].mean(axis=0),kind='stable')
        for plane in planes[active[order]]:
            out, poly = split(poly, plane)
            for i in range(2, len(out)):
                border.append([out[0],out[i-1],out[i]])
            if len(poly) < 3:
                break
    strip = np.array(border)
    a, b, c = strip[:,:,:3].transpose(1,0,2)
    strip = strip[np.linalg.norm(np.cross(b-a,c-a),axis=1)>1.e-8]
    flat = strip.reshape(-1,xyz.shape[1])
    flat[:,3:6] /= np.maximum(1.e-8,np.linalg.norm(flat[:,3:6],axis=1,keepdims=True))
    # Reuse shared positions and strip out unused vertices under the cut.
    extra, index = np.unique(flat.astype('f'), axis=0, return_inverse=True)
    triangles = np.vstack((intact, len(xyz)+index.reshape(-1,3)))
    ids, rebuild = np.unique(triangles.ravel(),return_inverse=True)
    data = np.vstack((xyz,extra))[ids].astype('f')
    assert np.any(inside) and len(extra) > 45 and np.isfinite(data).all()
    return (data[:,:3],data[:,3:6],data[:,6:8],rebuild.reshape(-1,3),
            data[:,8:],name,*metadata)
