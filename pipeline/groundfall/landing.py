# [FICTIONAL] Floor-contact performances for Rainshadow's outdoor sections.
"""Studio retargeting. +X anatomical left, +Y high, +Z forward until export."""
from functools import lru_cache

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d as blur
from scipy.spatial.transform import Rotation as Rot, Slerp

import cmu
from cmu import apply
from rig import PARENT, BIND, SCALE, smooth
from balance_loss import SRC

NAMES = tuple(BIND)
RATE = 60
MIRROR = np.diag([-1.,1.,1.])
UP = np.array([0.,1.,0.])
SIDE = np.array([1.,0.,0.])
DELTA = {k: SCALE*(BIND[k]-BIND[p]) for k,p in PARENT.items() if p}
TRANSFERS = {'Hips':'root', 'Belt':'lowerback', 'Chest':'thorax',
             'Neck':'upperneck', 'Head':'head', 'Load':'thorax'}


def unit(x):
    return x/np.maximum(1e-8, np.linalg.norm(x,axis=-1,keepdims=True))


def frame(direction, hint):
    # First column down a long bone, second along its hinge.
    d = unit(direction)
    cross = unit(np.cross(d,hint))
    return np.stack([d,np.cross(cross,d),cross],axis=-1)


def mate(side, sign):
    upper = DELTA[side+'Elbow']
    lower = DELTA[side+'Hand']
    shoulder = frame(SIDE*sign, np.array([.0,-.8660254,.5])*sign)
    shin = Rot.from_euler('z', sign*20., degrees=True).as_matrix()
    knee = frame(-shin[:,1], shin[:,0])
    bend = np.cross(upper, lower)
    return {'Arm':('humerus',shoulder @ frame(upper,bend).T),
            'Elbow':('radius',shoulder @ frame(lower,bend).T),
            'Hand':('hand',shoulder @ frame(lower,bend).T),
            'Hip':('femur',knee @ frame(DELTA[side+'Knee'],SIDE).T),
            'Knee':('tibia',knee @ frame(DELTA[side+'Boot'],SIDE).T),
            'Boot':('foot',shin), 'Toe':('toes',shin)}


def turn(degrees):
    return Rot.from_euler('y', degrees, degrees=True).as_matrix()


def inv(q):
    return q.swapaxes(-1,-2)


def mix(a,b,w):
    weight = np.asarray(w)
    delta = Rot.from_matrix(inv(a) @ b)
    if not weight.ndim:
        angle = delta.as_rotvec()
    else:
        # Use one lift to the quaternion sphere through the transition.
        # Independent shortest arcs can flip by a full turn at pi.
        q = delta.as_quat()
        q[1:] *= np.where((q[1:]*q[:-1]).sum(1)<0,-1.,1.).cumprod()[:,None]
        if q[np.argmin(np.abs(weight-.5)),3]<0.:
            q *= -1.
        angle = unit(q[:,:3])*2*np.arccos(np.clip(q[:,3:],-1.,1.))
    return a @ Rot.from_rotvec(angle*weight[...,None]).as_matrix()


def local(r):
    return {k:inv(r[p]) @ r[k] if p else r[k] for k,p in PARENT.items()}


def global_angles(q):
    world = {}
    for k,p in PARENT.items():
        world[k] = world[p] @ q[k] if p else q[k]
    return world


def joints(pos,world):
    points = {}
    for k,p in PARENT.items():
        points[k] = points[p] + apply(world[p],DELTA[k]) if p else pos
    return points


@lru_cache(None)
def capture(take):
    cmu.ORIGINAL = SRC
    p,r = cmu.read(take)
    out = {k:r[v] for k,v in TRANSFERS.items()}
    for side, sign in [('L',1),('R',-1)]:
        for bone,(stream,base) in mate(side,sign).items():
            out[side+bone] = r[side.lower()+stream] @ base
        # The game mittens use one hand joint. Apply only the measured
        # flexion relative to the forearm, avoiding a wind-up of the thumb.
        elbow = out[side+'Elbow']
        wrist = inv(elbow) @ out[side+'Hand']
        bend = Rot.from_matrix(wrist).as_rotvec()
        bend = .51*np.tanh(bend*1.24)
        out[side+'Hand'] = elbow @ Rot.from_rotvec(bend).as_matrix()
        toe = out[side+'Toe']
        out[side+'Toe'] = mix(out[side+'Boot'],toe,.61)
    return p['root'],out


def resample(take, ids, facing=None, yaw=0., mirror=False):
    xyz,r = capture(take)
    # One yaw per passage. Keep the turn of the shoulders across a landing.
    if facing is None: facing = ids[0]
    front = r['Hips'][int(facing),:,2]
    adjust = turn(yaw-np.rad2deg(np.arctan2(front[0],front[2])))
    left,right = int(np.floor(ids.min())),int(np.ceil(ids.max()))+1
    use = np.arange(max(0,left-3),min(len(xyz),right+3))
    pos = PchipInterpolator(use,xyz[use])(ids) @ adjust.T
    pose = {}
    for k in NAMES:
        rot = Rot.from_matrix(r[k][use])
        pose[k] = adjust @ Slerp(use,rot)(ids).as_matrix()
    pos -= pos[0]*[1.,0.,1.]
    return reverse(pos, pose) if mirror else (pos, pose)


def reverse(pos,pose):
    def other(k):
        if k[0] not in 'LR' or k=='Load': return k
        return ('R' if k[0]=='L' else 'L')+k[1:]
    return pos @ MIRROR, {k:MIRROR @ pose[other(k)] @ MIRROR for k in NAMES}


def blend(a,b,t):
    weight = smooth(t)
    qa,qb = local(a[1]),local(b[1])
    return (a[0]+(b[0]-a[0])*weight[:,None],
            global_angles({k:mix(qa[k],qb[k],weight) for k in NAMES}))


def soften(world,sigma):
    # Denoise the relative channels. A shoulder should move its wrist
    # without leaving artificial drag in every joint below it.
    body = local(world)
    for k, rot in body.items():
        q = Rot.from_matrix(rot).as_quat()
        q[1:] *= np.where((q[1:]*q[:-1]).sum(1)<0,-1.,1.).cumprod()[:,None]
        width = sigma
        if sigma > 1. and k not in ('Hips','Belt','Chest','Load'):
            # Suppress isolated joint flips in the original wrist/hand
            # markers. Retain the faster impact on the centre of mass.
            peak = np.linalg.norm(np.diff(q,axis=0),axis=-1).max()
            width *= 1.+min(3.,peak*6.7)
            if k.endswith(('Arm','Hand','Boot')):
                width *= 1.38
        body[k] = Rot.from_quat(blur(q,width,axis=0,mode='nearest')).as_matrix()
    return global_angles(body)
