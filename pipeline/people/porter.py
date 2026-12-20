# [FICTIONAL] Optical performances fitted to human scale, uniform and wall height.
"""Build the loaded gait and the two-handed set-down. Run beside performance.py.

113_26 supplies independent approach strides for the two workers. 143_13
supplies the last step, bend, grip release and recovery. The second performer
sets a basket on the floor. Compress the vertical range to meet the top row
of the game mesh. Both edits retain the shoulder, hand and eye timing.
"""
from functools import lru_cache

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation

from cmu import apply, read
from performance import ease_seam, retarget, vec
from rig import OUT

# Zero-based Vicon samples, left/right/left on the straight sections.
STRIDES = {'inside': (289, 363, 445), 'outside': (765, 839, 918)}
SEAT = (331, 523)


@lru_cache
def raw(take):
    return read(take)


def local(take, first, last):
    p, r = raw(take)
    h = .5*(p['lhipjoint']+p['rhipjoint'])
    # Align the approach to the track. In the set-down take travel stops
    # early, so only the first part supplies a dependable heading.
    d = h[last if take == '113_26' else 376] - h[first]
    frame = Rotation.from_euler('y', -np.arctan2(d[0], d[2])).as_matrix()
    sl = slice(first, last+1)
    pos = {k: apply(frame, x[sl]) for k, x in p.items()}
    rot = {k: v[sl] for k, v in r.items()}
    angles = {}
    for name in ('root', 'thorax', 'head'):
        a = Rotation.from_matrix(frame @ rot[name]).as_euler('xyz', degrees=True)
        angles[name] = gaussian_filter1d(a, 2.2, axis=0)
    return pos, rot, apply(frame, h[sl]), angles


def grip(pos, h):
    left, right = pos['lhand'], pos['rhand']
    axis = left-right
    angle = np.arctan2(axis[:, [2, 1]], axis[:, :1])
    mid = (left+right)*.5-h
    return gaussian_filter1d(np.column_stack((mid, angle)), 2.2, axis=0)


def step(marks):
    first, second, last = marks
    pos, rot, h, a = local('113_26', first, last)
    center = h-np.linspace(h[0], h[-1], len(h))
    center -= center.mean(0)
    center *= [.84, .94, .58]
    center[:, 1] += .886

    def drift(k):
        return a[k]-a[k].mean(0)

    pelvis = drift('root')*[.93, .88, .87]+[2., 0., 0.]
    chest = drift('thorax')*[.9, .81, .9]+[5., 0., 0.]
    head = drift('head')*[.83, .85, .72]+[12., 0., 0.]
    axis = pos['lclavicle']-pos['rclavicle']
    lift = np.rad2deg(np.arctan2(axis[:, [2, 1]], axis[:, :1]))
    chest[:, 1:] += (lift-lift.mean(0))*[-.32, .43]
    tracks = retarget('walk', h, center, pelvis, chest, head, rot, np.eye(3), pos.get, False)
    # Preserve hand translation and side-to-side roll independently from
    # rib-cage attitude. A walking worker can steady a load with both elbows.
    g = grip(pos, h)
    g -= g.mean(0)
    tracks.extend([vec(g[:, :3], g[:, 3]), np.stack((g[:, 4], *[g[:, 4]*0]*3), axis=1)])
    phase = np.linspace(0., 1., 49)
    sample = np.interp(phase, [0., .5, 1.], [first, second, last])-first
    out = []
    for k, v in enumerate(tracks):
        t = (last-first)*phase if k in (13, 14, 21, 22) else sample
        x = np.stack([np.interp(t, np.arange(len(c)), c) for c in v.T], axis=1)
        if k not in (13, 21):
            ease_seam(x, 8)
        if 1 <= k < 23 and k not in (13, 21):
            x /= np.linalg.norm(x, axis=1)[:, None]
            assert np.min(np.sum(x[:-1]*x[1:], axis=1)) > .91, k
        assert np.allclose(x[0], x[-1])
        out.append(x)
    return np.stack(out[:23], axis=1), np.stack(out[23:], axis=1)


def place():
    first, last = SEAT
    pos, rot, h, a = local('143_13', first, last)
    # Use the stopped stance as horizontal origin. The pelvis moves back
    # as the arms reach over the front seam. Remove forward travel supplied
    # by the game and leave the change of support to the boot solver.
    feet = .5*(pos['ltibia']+pos['rtibia'])
    center = h-feet
    center -= center[:10].mean(axis=0)
    center[:, 0] = np.clip(center[:, 0]*.52, -.04, .04)
    center[:, 2] = np.clip(center[:, 2]*.28, -.065, .045)
    center[:, 1] = .886+.87*(h[:, 1]-h[:10, 1].mean())
    pelvis = (a['root']-a['root'][:10].mean(0))*[.72, .72, .85]+[2., 0., 0.]
    chest = (a['thorax']-a['thorax'][:10].mean(0))*[.53, .86, .9]+[6., 0., 0.]
    head = (a['head']-a['head'][:10].mean(0))*[.79, .93, .78]+[22., 0., 0.]
    tracks = retarget('idle', h, center, pelvis, chest, head, rot, np.eye(3), pos.get, False)
    g = grip(pos, h)
    fall = np.clip((g[0, 1]-g[:, 1])/(g[0, 1]-g[:, 1].min()), 0., 1.)
    reach = np.clip((g[:, 2]-g[0, 2])/(g[:, 2].max()-g[0, 2]), -1., 1.)
    track = np.column_stack((fall, reach, g[:, 3], g[:, 4]))
    return np.stack(tracks[:7]+[track], axis=1)[::2]


def build(path=OUT/'porter.tres'):
    clips = {'seat': place()}
    for k, marks in STRIDES.items():
        clips[k], clips[k+'_hands'] = step(marks)
    with path.open('w', encoding='ascii', newline='\n') as f:
        f.write('[gd_resource type="Resource" format=3]\n\n[resource]\n')
        for k, x in clips.items():
            assert np.isfinite(x).all()
            print(k, x.shape, np.round(np.ptp(x[:, 0], axis=0), 3))
            packed = ','.join('%.7g'%v for v in x.ravel())
            f.write('metadata/%s = PackedVector4Array(%s)\n'%(k, packed))


if __name__ == '__main__':
    build()
