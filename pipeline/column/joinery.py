"""[FICTIONAL] Inspect patrol art before a release, using only baked GLBs.

python -B pipeline/column/joinery.py [130 131 132 133]

A voxel neighbourhood can bridge gaps of a few centimetres. This looks
for loose pieces at rest, not watertight edges. A second test casts 176
rays from each pane to catch an opaque donor skin behind transparent
glazing. Mirror edges and the rear spare are allowed to cover a corner.
"""
import argparse
import numpy as np
from scipy import ndimage
from embreex import rtcore_scene
from embreex.mesh_construction import TriangleMesh
from source import Original, ART
from foundry import merged, unit


def glazing(k,model):
    panels={model.materials[p.material]['name']:p for p in model.panels}
    lights=panels.pop('glazing').position.reshape(-1,4,3)
    assert len(lights)==[6,6,10,11][k-130]
    panels.pop('trim',None)  # Wiper blades are in front of the pane.
    mesh=merged(list(panels.values()))
    scene=rtcore_scene.EmbreeScene()
    geometry=TriangleMesh(scene,mesh.position.astype('f'),mesh.faces.astype('i'))
    u,v=np.mgrid[.2:.8:16j,.23:.77:11j]
    u,v=u.reshape(-1,1),v.reshape(-1,1)
    counts=[]
    for rim in lights:
        points=(1.-u)*((1.-v)*rim[0]+v*rim[3])+u*((1.-v)*rim[1]+v*rim[2])
        normal=unit(np.cross(rim[1]-rim[0],rim[3]-rim[0]))
        axis=np.eye(3)[np.argmax(abs(normal))]*np.sign(normal[np.argmax(abs(normal))])
        if abs(axis[1])>.3:
            axis=np.array([0.,0.,-1.])
        hits=scene.run((points+.051*axis).astype('f'),np.tile(-axis,(len(points),1)).astype('f'),output=1)
        counts.append(int(np.sum(hits['tfar']<.252)))
    print('Body',k,'blocked rays out of',len(u),'by pane',counts)
    assert max(counts)<=len(u)*.14, 'Glazing occluded'
    del geometry


def inspect(k,step=.015):
    model=Original(f'body{k}',ART)
    glazing(k,model)
    connected(k,merged(model.panels),step)
    # The detailed moving prop must stand on its own without an
    # adjacent shield accidentally joining two separated components.
    casting=[p for p in model.panels if model.materials[p.material]['name']=='paintTube']
    assert len(casting)==1
    connected(k,casting[0],.00187)


def connected(k,sheet,step):
    lo=sheet.position.min(0)
    v=(sheet.position-lo)/step+.5
    grid=np.zeros(tuple(np.ceil(v.max(0)).astype(int)+1),np.uint8)
    # Subdivide the long edge and the two legs until there are samples
    # in every intersected neighbourhood. Preserve subpixel door strips.
    f=v[sheet.faces]
    while len(f):
        work=[]
        grid[tuple(f.reshape(-1,3).astype(int).T)]=1
        lens=np.abs(f-np.roll(f,-1,axis=1)).max(2)
        high=lens.argmax(1)
        for start in range(3):
            sel=(high==start)&(lens[:,start]>1.03)
            t=f[sel]
            if len(t):
                a,b,c=t[:,start],t[:,(start+1)%3],t[:,(start+2)%3]
                d=(a+b)*.5
                work.append(np.r_[np.stack((a,d,c),axis=1),np.stack((b,d,c),axis=1)])
        if not work: break
        f=np.concatenate(work,axis=0)
    ids,n=ndimage.label(grid,structure=np.ones((3,3,3),int))
    counts=np.bincount(ids[tuple(v.astype(int).T)],minlength=n+1)
    boxes=ndimage.find_objects(ids)
    print('Body',k,'grid',step,'islands',n,'non-primary vertices',counts.sum()-counts.max())
    for i in np.argsort(-counts)[1:21]:
        if not counts[i]:continue
        spans=boxes[i-1]
        a,b=[np.array([getattr(s,attr) for s in spans])*step+lo for attr in ['start','stop']]
        print('%4d'%counts[i],' '.join('%5.2f'%v for v in np.r_[a,b]))
    assert counts.max()==counts.sum(), 'Disconnected patrol trim'


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('keys',nargs='*',type=int)
    for key in parser.parse_args().keys or range(130,134):
        if key not in range(130,134): parser.error('Choose 130, 131, 132 or 133')
        inspect(key)
