"""[FICTIONAL] Assemble and check full interior poses before filming."""
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import json,sys
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'.work/cards/rooms'
sys.path.insert(0,str(ROOT/'pipeline/cards'))
LENGTHS=(144,120,120)


def bake(job):
    from prepare import object_data
    k,start,end=job
    pose=(WORK/f'actor{k}.raw').read_bytes()
    data=json.loads((WORK/f'actor{k}.json').read_text())
    motion=json.loads((WORK/f'actor{k}-motion.json').read_text())
    assert len(motion)==LENGTHS[k]
    for frame in range(start,end):
        data['parts']=motion[frame]
        object_data('rooms/take%03d'%(frame+sum(LENGTHS[:k])),(data,pose))


def evaluate():
    for k,total in enumerate(LENGTHS):
        floor=[]
        roof=[]
        limits=[]
        changes=[]
        last=None
        n=0
        for frame in range(total):
            number=frame+sum(LENGTHS[:k])
            with np.load(WORK/('take%03d.npz'%number)) as scene:
                xyz=scene['pos']
            n+=len(xyz)
            if last is not None: changes.append(np.linalg.norm(xyz-last,axis=1).max())
            last=xyz
            x,z,y=xyz.T
            floor.append(y.min())
            roof.append(y.max())
            # Clear the desk, light and side walls as well as the sill.
            desk=(y<1.215)&(y>.276)
            light=(y>1.848)&(np.abs(x+.41)<.346) if k==1 else (y>1.223)&(y<1.424)&(np.abs(x-.686)<.138)
            limits.append([1.066-np.max(np.abs(x)),z.min(),1.662-z[desk].max(),1.342-z[light].max(initial=0)])
        margin=np.array(limits)
        print('Scene',k,'vertices',n,'floor',min(floor),'ceiling',max(roof),
              'margins',margin.min(0).round(4),'frames',margin.argmin(0),'step',round(max(changes),3),flush=True)
        assert min(floor)>-.061 and max(roof)<(2.113 if k==1 else 2.61)
        assert margin.min()>.0 and max(changes)<.26


if __name__=='__main__':
    if 'check' not in sys.argv:
        from prepare import object_data
        jobs=[]
        for k,c in enumerate(LENGTHS):
            object_data('rooms/place%d'%k)
            object_data('rooms/place%d-room'%k)
            jobs.extend((k,a,min(c,a+24)) for a in range(0,c,24))
        with ProcessPoolExecutor(max_workers=5) as pool:
            list(pool.map(bake,jobs))
    evaluate()
