"""[FICTIONAL] Blender CPU clearance check on the unpacked game poses.
The legs can contact the floor. Test the full body and every carried prop
against the room furniture, wall, ceiling and front opening.
"""
from pathlib import Path
from mathutils.bvhtree import BVHTree
import sys
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'.work/cards/rooms'
sys.path.insert(0,str(Path(__file__).resolve().parent))
from sightline import LENGTHS


def check(k):
    with np.load(WORK/f'place{k}-room.npz') as room:
        xyz=room['pos']
        triangles=room['tri']
        # Exclude only faces at and below the walkable floor.
        keep=xyz[triangles,2].max(1)>.004
        walls=BVHTree.FromPolygons(xyz.tolist(),triangles[keep].tolist(),all_triangles=True)
    hits=[]
    checked=0
    closest=2.
    for frame in range(LENGTHS[k]):
        i=frame+sum(LENGTHS[:k])
        with np.load(WORK/('take%03d.npz'%i)) as body:
            vertices=body['pos']
            if frame==0: faces=body['tri'].tolist()
        closest=min(closest,float(vertices[:,1].min()))
        current=BVHTree.FromPolygons(vertices.tolist(),faces,all_triangles=True)
        touching=walls.overlap(current)
        if touching: hits.append((i,len(touching),vertices[faces[touching[0][1]]].mean(0)))
        checked+=len(faces)
    print(f'Scene {k}, {checked} moving triangles. Nearest vertex to sash {closest:.4f}. {len(hits)} poses with surface intersections.',flush=True)
    assert not hits and closest>.05,hits[:4]


if __name__=='__main__':
    for k in range(len(LENGTHS)): check(k)
