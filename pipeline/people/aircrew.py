"""[FICTIONAL] Two independent seated crew performances at 60 Hz.

CMU Graphics Lab 86_09 and 13_05. Preserve simultaneous turns, small
shifts and changes of posture in the recovered upper-body motion. The seat
and helmet limit the fitted travel. The game supplies legs and controls.
"""
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation
from cmu import read, apply
from rig import OUT
from motorists import loop


def gesture(signals,first,last):
    poses,orientations=signals
    clip=slice(first,last)
    body=orientations['root'][clip]
    assert len(body)==last-first
    forward=np.unwrap(np.arctan2(body[:,0,2],body[:,2,2]))
    facing=Rotation.from_euler('y',-np.median(forward)).as_matrix()

    def turn(joint,gain,bound):
        sample=Rotation.from_matrix(facing@orientations[joint][clip])
        raw=np.unwrap(sample.as_euler('YXZ'),axis=0)
        motion=gaussian_filter1d(raw,2.88,axis=0)
        angle=(motion-np.median(motion,axis=0))*[1.,-1.,-1.]
        return np.array(bound)*np.tanh(angle*gain/bound)

    waist=turn('lowerback',[.31,.203,.4],[.076,.048,.044])
    thorax=turn('thorax',[.513,.38,.569],[.144,.115,.088])
    scan=turn('head',[.955,.794,.733],[.941,.347,.227])
    arm=[]
    for side in 'lr':
        base=poses[side+'clavicle'][clip]
        relative=poses[side+'radius'][clip]-base
        vec=apply(orientations['thorax'][clip].transpose(0,2,1),relative)
        extension=vec[:,2]-.32*vec[:,0]+.182*vec[:,1]
        arm.append(np.tanh(4.76*gaussian_filter1d(extension-np.median(extension),4.1)))
    shift=poses['thorax'][clip,1]-poses['root'][clip,1]
    up=np.tanh(11.84*gaussian_filter1d(shift-np.median(shift),3.4))
    return np.stack([np.c_[waist,arm[0]],np.c_[thorax,arm[1]],np.c_[scan,up]],axis=1)[::2]


def build(path=OUT/'aircrew.tres'):
    watch=read('86_09')
    lean=read('13_05')
    # Split the quiet portion from the broader double look. Avoid repeating
    # the same transition at the same time in the two seats.
    pilot=loop([gesture(watch,1234,2762),gesture(lean,410,1268)],.741)
    observer=loop([gesture(lean,2074,2830),gesture(lean,3625,4378)],.843)
    with path.open('w',encoding='ascii',newline='\n') as f:
        f.write('[gd_resource type="Resource" format=3]\n\n[resource]\n')
        for label,curves in [('pilot',pilot),('observer',observer)]:
            print(label,'total head excursion',np.round(np.degrees(np.ptp(curves[:,2,:3],axis=0)),2))
            assert np.ptp(curves[:,2,0])>.748
            values=','.join('%.7g'%x for x in curves.ravel())
            f.write('metadata/%s = PackedVector4Array(%s)\n'%(label,values))


if __name__=='__main__':
    build()
