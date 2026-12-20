# [FICTIONAL] Field retarget, contact handling and pose envelopes are game choices.
"""Retarget non-periodic CMU performances. Run beside performance.py.

The reference motion follows the performer's path. Only residual hip movement,
joint rotations and the recovery of the free boot go into the field pose. The
trajectory, surface contact and absolute orientation stay with the game.
"""
from functools import lru_cache
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation
from cmu import apply, read
from rig import OUT
from performance import retarget

# Inclusive, zero based 120 Hz samples. Cut 143_02 before the performer
# turns to look behind them. No end matching on any of these tracks.
CUTS = {
    'push':    ('143_03', 116, 236),
    'drive':   ('128_07', 240, 345),
    'check':   ('143_02',  28, 118),
    'sink':    ('128_07',   3, 135),
    'brake':   ('16_57',   36, 240),
    'settle':  ('16_33',  116, 281),
    'veer_l':  ('16_17',  212, 380),
    'veer_r':  ('16_19',  161, 329),
    'cut_l':   ('16_41',   18, 150),
    'cut_r':   ('16_44',   40, 172),
}

# Rest calibration for each performer. Measured hip height, then
# neutral pitch and roll of pelvis, rib cage and skull, in degrees.
REST = {
    '16':  (.878,  0, 0,  1,  3,  9,  3),
    '128': (.912,  1,-3, -2,  5,  9, -2),
    '143': (.774, -1, 0,  6, -3, 10, -1),
}


@lru_cache(None)
def solve(key):
    p, r = read(key)
    hip = .5*(p['lhipjoint']+p['rhipjoint'])
    # Reflect about the end *point* as well as the end time. Ordinary
    # reflection introduces a false stop at both borders of a running take.
    x = np.pad(hip, ((64, 64), (0, 0)), mode='reflect', reflect_type='odd')
    travel = gaussian_filter1d(x, 15., axis=0)[64:-64]
    delta = np.gradient(travel, axis=0)
    path = np.unwrap(np.arctan2(delta[:, 0], delta[:, 2]))
    return p, r, hip, travel, path


def transfer(name, mirror=False):
    key, first, last = CUTS[name]
    positions, rotations, hip, travel, path = solve(key)
    sl = slice(first, last+1)
    r = {k: v[sl] for k, v in rotations.items()}
    turn = name.startswith(('cut_', 'veer_'))
    if turn:
        # Keep the head/shoulder lead and the cut across the planted boot.
        # The field actor has already travelled around the corner.
        ref = gaussian_filter1d(path, 7.)[sl]
    else:
        move = travel[last]-travel[first]
        ref = np.full(last-first+1, np.arctan2(move[0], move[2]))
    reflect = np.diag([-1., 1., 1.]) if mirror else np.eye(3)
    rot = Rotation.from_euler('y', -ref[:, None]).as_matrix()
    frame = reflect @ rot
    subject = key.split('_')[0]
    height, hp, hr, tp, tr, npitch, nr = REST[subject]

    def joint(k):
        return apply(frame, positions[k][sl])

    def angles(k, pitch, roll, target, limits):
        m = frame @ r[k] @ reflect
        a = Rotation.from_matrix(m).as_euler('xyz', degrees=True)
        a = gaussian_filter1d(a, 2.1, axis=0)
        a -= [pitch, 0., -roll if mirror else roll]
        # Soft stops only at unusually large angles. Preserve the temporal
        # relationship between shoulder roll, change in facing and head lead.
        bounds = np.array(limits)
        return bounds*np.tanh(a/bounds) + [target, 0., 0.]

    center = apply(frame, hip[sl]-travel[sl])
    center[:, 1] = .896 + (hip[sl, 1]-height)*(.82 if subject == '128' else .96)
    center[:, 0] = .073*np.tanh(center[:, 0]/.073)
    center[:, 2] = .054*np.tanh(center[:, 2]/.054)
    center[:, 1] = np.clip(center[:, 1], .755, .928)
    h = apply(frame, hip[sl])
    hips = angles('root', hp, hr, 2, (26., 26., 15.))
    torso = angles('thorax', tp, tr, 6, (37., 35., 22.))
    skull = angles('head', npitch, nr, 3, (25., 40., 19.))
    axis = joint('lclavicle')-joint('rclavicle')
    axis *= -1 if mirror else 1
    shoulder = np.rad2deg(np.arctan2(axis[:, [2, 1]], axis[:, :1]))
    torso[:, 1:] += (shoulder-np.median(shoulder, axis=0))*[-.22, .37]
    tracks = retarget('transfer', h, center, hips, torso, skull, r, reflect, joint, mirror)
    # At 40 Hz the final sample is the real final pose. Keep quaternion
    # neighbours in one hemisphere for nlerp at render frequency.
    data = np.stack(tracks, axis=1)[::3]
    assert len(data)*3-2 == len(h) and np.isfinite(data).all()
    for k in set(range(23))-{0, 13, 21}:
        channel = data[:, k]
        adjacent = (channel[1:]*channel[:-1]).sum(1)
        assert adjacent.min() > .84, (name, k, adjacent.min())
    return data


def build(path=OUT/'transitions.tres'):
    with path.open('w', encoding='ascii', newline='\n') as f:
        f.write('[gd_resource type="Resource" format=3]\n\n[resource]\n')
        for name in CUTS:
            data = transfer(name)
            print(name, len(data), 'frames, hip range', np.round(np.ptp(data[:, 0, :3], axis=0), 4))
            packed = ','.join('%.7g'%v for v in data.ravel())
            f.write('metadata/%s = PackedVector4Array(%s)\n'%(name, packed))


if __name__ == '__main__':
    build()
