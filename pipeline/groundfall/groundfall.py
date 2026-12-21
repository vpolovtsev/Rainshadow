# [FICTIONAL] Bake low, seated, rolling, sliding and stride-loss performances.
"""python -B pipeline/groundfall/groundfall.py. Writes game-space takes at 60 Hz."""
from pathlib import Path
import sys

import numpy as np
from scipy.spatial.transform import Rotation

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'people'))
from contacts import compression, lift, lows
from footprint import hull_samples
from landing import NAMES, RATE, inv, local
from rig import ENGINE, OUT, ROOT
from takes import CLIPS, source

LOADS = ('Day','Haul','Expedition')


def samples(cloud):
    # Start with six axes and fill the largest remaining support error.
    # Include diagonal slopes, a boot on its outer edge, the helmet brim.
    i = np.arange(401)
    y = (i+.5)*2./len(i)-1.
    radius = np.sqrt(1.-y**2)
    sphere = np.column_stack([np.cos(i*2.399963)*radius,y,np.sin(i*2.399963)*radius])
    choose = np.concatenate([np.eye(3),-np.eye(3),sphere])
    depths = cloud@choose.T
    ids = list(dict.fromkeys(np.argmax(depths[:,:6],axis=0)))
    for _ in range(len(cloud)):
        gap = depths.max(axis=0)-depths[ids].max(axis=0)
        if gap.max()<.009:
            break
        ids.append(depths[:,np.argmax(gap)].argmax())
    return cloud[ids]


def equipment():
    # Keep the rigid outline of each hand prop. A slung rifle has a
    # separately animated webbing channel which must not prop it up.
    for key in ('aid','case','toolbox','folio','carry0','carry1','carry2','carry3'):
        data = (ROOT/'assets/fieldwork'/(key+'.bin')).read_bytes()
        n = int.from_bytes(data[:4], 'little')
        xyz = np.frombuffer(data,'<f4',n*3,offset=8).reshape(n,3)
        if key.startswith('carry'):
            uv = np.frombuffer(data,'<f4',n*2,offset=8+n*24).reshape(n,2)
            xyz = xyz[uv[:,0]!=6.]
        # Cut the number of vertices before testing diagonal supports.
        from scipy.spatial import ConvexHull
        yield key, samples(xyz[ConvexHull(xyz).vertices])


def channels(key,t,pos,world,pack):
    center,q = lift(key,t,pos,world,pack)
    scale = compression(world,pos,pack)
    xyz,contact = lows(center,q,pack,scale=scale)
    assert np.abs(contact[:,:,1].min(axis=1)).max()<.0001
    data = local(q)
    peak = max(Rotation.from_matrix(inv(r[1:])@r[:-1]).magnitude().max() for r in data.values())
    supports = sum(1 for gap in contact[-1,:,1] if gap<.025)
    print(f'{key:6} {pack:11} {len(t):3} frames, {supports:2} supports, '
          f'peak joint step {np.rad2deg(peak):.2f} degrees')
    assert supports>=2 and np.rad2deg(peak)<19
    assert xyz['Head'][-1,1]<.58
    rows = [np.column_stack((center@ENGINE,scale))]
    for k in NAMES:
        stream = Rotation.from_matrix(ENGINE@data[k]@ENGINE).as_quat(canonical=True)
        rows.append(stream)
    result = np.stack(rows,axis=1)
    assert np.isfinite(result).all()
    return result


def bake(target):
    rows = ['[gd_resource type="Resource" format=3]','','[resource]']
    def array(name,data):
        count = data.shape[-1]
        text = ','.join('%.7g'%f for f in data.ravel())
        rows.append(f'metadata/{name} = PackedVector{count}Array({text})')

    def labels(key,names):
        text = ', '.join('"'+s+'"' for s in names)
        rows.append(f'metadata/{key} = PackedStringArray({text})')

    rows.append(f'metadata/rate = {RATE}')
    labels('skeleton',NAMES)
    labels('takes',CLIPS)
    labels('packs',LOADS)
    for k,points in hull_samples().items():
        pts = samples(points) @ ENGINE
        if k in LOADS:
            pts[:,2] /= .86
        array('probe_'+k,pts)
    for name,points in equipment():
        array('kit_'+name,points)
    for key in CLIPS:
        t,p,q = source(key)
        for index,pack in enumerate(LOADS):
            array(key+str(index),channels(key,t,p,q,pack))
    Path(target).write_text('\n'.join(rows)+'\n',encoding='ascii',newline='\n')


if __name__ == '__main__':
    bake(OUT/'groundfall.tres')
