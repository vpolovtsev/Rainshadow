# [FICTIONAL] Field posture, character scale, support and blend times are artistic choices.
"""Fit the two CMU crouched walks to the field rig. Run beside performance.py.

Keep two whole, distinct strides per take. Piecewise time alignment puts the
first and second landing of each side on the same clock as the normal walk.
The high/low transition is a separate performance, so the centre of gravity
can move without changing an order or uprooting a stationary foot.
"""
from functools import lru_cache

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation

from cmu import apply, read
from performance import ease_seam, retarget
from rig import OUT

# Zero-based sample indices on the 120 Hz source timeline. Use the first
# stable part of heel contact, a few samples after peak forward extension.
STEPS = {
    'short': ('136_09', (431, 510, 588, 664, 740)),
    'long':  ('136_10', (497, 576, 653, 732, 812)),
}


@lru_cache
def actor(take):
    pos, rot = read(take)
    mid = .5*(pos['lhipjoint']+pos['rhipjoint'])
    line = mid[-80] - mid[295]
    yaw = -np.arctan2(line[0], line[2])
    frame = Rotation.from_euler('y', yaw).as_matrix()
    joints = {k: apply(frame, x) for k, x in pos.items()}
    angles = {}
    for name in ['root', 'thorax', 'head']:
        a = Rotation.from_matrix(frame @ rot[name]).as_euler('xyz', degrees=True)
        angles[name] = gaussian_filter1d(a, 2.2, axis=0)
    return joints, rot, apply(frame, mid), angles


def pair(name):
    take, marks = STEPS[name]
    pos, rot, h, angles = actor(take)
    data = []
    for n in (0, 2):
        first, other, last = marks[n:n+3]
        # Work at the native frequency for the support projection. Keep a
        # single seam between strides, including the different toe-off angles.
        sl = slice(first, last+1)
        r = {k: v[sl] for k, v in rot.items()}
        center = h[sl].copy()
        center[:, [0, 2]] -= np.linspace(h[first, [0, 2]], h[last, [0, 2]], len(center))
        center[:, 0] *= .81
        center[:, 1] = .892 + (center[:, 1]-.866)*.94
        center[:, 2] = center[:, 2]*.65 - .087
        # At rest the performer stands with the pelvis behind the shoulders.
        # Keep the rhythm and rotations, leaving room for the pack and helmet.
        pelvis = (angles['root'][sl]-[-2., 3., -3.])*[.86, .94, .77]+[2., 0., 0.]
        chest = (angles['thorax'][sl]-[3., 1., -2.])*[.60, .95, .88]+[6., 0., 0.]
        head = (angles['head'][sl]-[2., .5, 1.])*[.44, .92, .85]+[1., 0., 0.]
        lateral = (pos['lclavicle']-pos['rclavicle'])[sl]
        shoulders = np.rad2deg(np.arctan2(lateral[:, [2, 1]], lateral[:, :1]))
        chest[:, 1:] += (shoulders-shoulders.mean(axis=0))*[-.27, .38]
        tracks = retarget('walk', h[sl], center, pelvis, chest, head, r,
                          np.eye(3), lambda k: pos[k][sl], False)
        t = np.linspace(0., 1., 49)
        # Foot paths are already normalised to the shared contact clock.
        # The hands, shoulders and eyes follow the captured loading phase.
        pose_time = np.interp(t, [0., .5, 1.], [first, other, last])-first
        joint_time = (last-first)*t
        sub = []
        for i, track in enumerate(tracks):
            frames = joint_time if i in (13, 14, 21, 22) else pose_time
            if i in (13, 21):
                # Both strikes have the same projected stance width. Vary the
                # swing path while the foot is up, never the support point.
                track[:, 0] += (.106 if i == 13 else -.106)-track[0, 0]
            sub.append(np.stack([np.interp(frames, np.arange(len(x)), x)
                                 for x in track.T], axis=1))
        data.append(np.stack(sub, axis=1))
    out = np.concatenate([data[0][:-1], data[1]], axis=0)
    for k in range(out.shape[1]):
        v = out[:, k]
        if k in (13, 21):
            assert np.allclose(v[-1], v[0])
            continue
        ease_seam(v, 8)
        if k:
            v /= np.linalg.norm(v, axis=1)[:, None]
            assert np.min(np.sum(v[:-1]*v[1:], axis=1)) > .91, (name, k)
    assert out.shape == (97, 23, 4) and np.isfinite(out).all()
    return out


def change(up):
    # The opening drop in 09 has no step. Take the rise from the end of
    # 10, trimming before the performer turns away. Index both from high
    # to low so a change of direction never has to restart a clip.
    take, first, last = ('136_10', 1245, 1140) if up else ('136_09', 84, 198)
    p, _, h, a = actor(take)
    sl = slice(first, last + (-1 if up else 1), -1 if up else 1)
    # On the moving rise replace translation with the residual behind the
    # shoulder line. Absolute motion belongs to the match, even on a slope.
    shoulders = (p['lclavicle']+p['rclavicle'])*.5
    back = h[:, 2]-shoulders[:, 2] if up else h[:, 2]
    raw = np.stack([h[:, 1], back, a['root'][:, 0], a['thorax'][:, 0],
                    a['head'][:, 0]], axis=1)[sl]
    root = gaussian_filter1d(raw, 3.4, axis=0)
    x = (root-root[:1])/(root[-1:]-root[:1])
    x = np.clip(x, -.07, 1.07)
    # Preserve small counter-motion at the top. Taper the derivatives only
    # in the first and final samples for a quiet hand-off to breathing.
    t = np.linspace(0., 1., len(x))[:, None]
    x *= np.clip(t/.072, 0, 1)
    x = 1. + (x-1.)*np.clip((1.-t)/.072, 0, 1)
    assert np.isfinite(x).all()
    return np.pad(x[::3], ((0, 0), (0, 3))).reshape(-1, 2, 4)


def build(path=OUT/'posture.tres'):
    clips = {name: pair(name) for name in STEPS}
    clips.update(lower=change(False), rise=change(True))
    with path.open('w', encoding='ascii', newline='\n') as f:
        f.write('[gd_resource type="Resource" format=3]\n\n[resource]\n')
        for key, data in clips.items():
            print(key, data.shape, np.round(np.ptp(data[:, 0], axis=0), 3))
            packed = ','.join('%.7g'%v for v in data.ravel())
            f.write('metadata/%s = PackedVector4Array(%s)\n'%(key, packed))


if __name__ == '__main__':
    build()
