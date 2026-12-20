# [FICTIONAL] Extract two local movement deltas for the clothed field rig.
"""python -B reaction.py. Source CMU 77_09. No whole-body trajectory."""
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation
from cmu import read, xyz
from rig import OUT, ENGINE, smooth


def gesture(p, q, start, end, flip):
    # The actor stays on both soles throughout these two movements. Use
    # relative rotations so an actor already running can retain their gait.
    sl = slice(start, end+1)
    hip = (p['lhipjoint'][sl]+p['rhipjoint'][sl])*.5
    facing = q['root'][sl][:10].mean(0)
    az = np.rad2deg(np.arctan2(facing[0, 2], facing[2, 2]))
    # Positive local X is the side the hips move toward in both clips.
    mirror = np.diag([-1., 1., 1.]) if flip else np.eye(3)
    frame = mirror @ ENGINE @ xyz([0., -az, 0.])
    active = np.linspace(0., 1., len(hip))
    fade = smooth(active/.043)*smooth((1.-active)/.154)

    def delta(k, limit, gain):
        rot = q[k][sl]
        rest = Rotation.from_matrix(rot[:9]).mean().as_matrix()
        relative = frame @ rot @ rest.T @ frame.T
        angles = Rotation.from_matrix(relative).as_rotvec()
        angles = gaussian_filter1d(angles, 3.0, axis=0)
        low = np.array(limit)
        return low*np.tanh(angles*np.array(gain)/low)

    # Compress the deep crouch and trunk roll to allow for the filled
    # pack, visor and the load held across the front of the chest.
    hips = delta('root', (.122, .164, .085), (.53, .41, .56))
    chest = delta('thorax', (.46, .252, .23), (.78, .51, .63))
    head = delta('head', (.74, .415, .298), (.89, .49, .58))
    travel = (hip-hip[:9].mean(0)) @ frame.T
    drop = travel[:, 1].min()
    travel[:, 1] *= -.2/drop
    travel[:, 0] = .067*np.tanh(travel[:, 0]*8.1)
    travel[:, 2] = .068*np.tanh(travel[:, 2]*9.2)
    # In the rig the load follows the upper spine. Keep two distinct
    # controls above it so the person can look up while still crouched.
    keys = [travel, hips, chest-hips, head-chest]
    values = np.stack(keys, axis=1)*fade[:, None, None]
    data = np.pad(values[::3], ((0, 0), (0, 0), (0, 1)))
    assert len(data)*3-2 == len(hip) and np.isfinite(data).all()
    assert np.abs(data[[0, -1]]).max() < 1.e-6
    assert data[:, 0, 0].max() > .025 and data[:, 0, 1].min() < -.17
    return data


def build():
    p, q = read('77_09')
    with (OUT/'avoid.tres').open('w', encoding='ascii', newline='\n') as f:
        f.write('[gd_resource type="Resource" format=3]\n\n[resource]\n')
        for name, start, end, mirror in [('fold', 204, 510, False), ('duck', 596, 914, True)]:
            data = gesture(p, q, start, end, mirror)
            print(name, len(data), np.round(np.ptp(data[:, 0, :3], axis=0), 4))
            packed = ','.join('%.7g'%v for v in data.ravel())
            f.write('metadata/%s = PackedVector4Array(%s)\n'%(name, packed))


if __name__ == '__main__':
    build()
