# [FICTIONAL] Extract short balance responses, independent of a landing.
"""120 Hz angular velocity, Participant_25/No-Walker in the Bristol archive.

The Xsens source has no pose channel. Estimate a heading by fitting rigid
segments between the hips and across the shoulders. Preserve differences
between pelvis, rib cage, head, arms and knees as relative rotations.
Absolute accelerations never drive the game. See reference/groundfall.
"""
import os
from functools import lru_cache
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation, Slerp
from rig import ROOT

SRC = Path(os.getenv("RAINSHADOW_FALLS", ROOT/'.work/fall94'))
HZ = 120
# Windows include a brief run-in before the labelled displacement.
CUES = {
    "brace": (73737, 73836), "pitch": (61801, 61922),
    "slip": (76189, 76287), "back": (63036, 63135),
    "turn": (78148, 78252), "side": (65476, 65552),
    "low": (68644, 68719), "knee": (79961, 80043),
}
PARTS = {"Hips":0, "Belt":2, "Chest":4, "Neck":5, "Head":6, "Load":4}
for side, arm, leg in (("R",8,15), ("L",12,19)):
    for n, part in enumerate(("Arm","Elbow","Hand")):
        PARTS[side+part] = arm+n
    for n, part in enumerate(("Hip","Knee","Boot","Toe")):
        PARTS[side+part] = leg+n


@lru_cache(None)
def measurements(channel):
    path = SRC / ("bristol25-Segment-"+channel+".csv")
    samples = np.loadtxt(path, delimiter=",", skiprows=1, usecols=range(70))
    assert len(samples) == 82809 and np.isfinite(samples).all()
    assert np.array_equal(samples[:,0], np.arange(len(samples)))
    return samples[:,1:].reshape(-1,23,3)


def relative(omega):
    step = (omega[:-1]+omega[1:])/(2*HZ)
    delta = Rotation.from_rotvec(step.reshape(-1,3)).as_matrix().reshape(len(step),23,3,3)
    out = np.empty((*omega.shape,3))
    out[0] = np.eye(3)
    for i, q in enumerate(delta):
        out[i+1] = q @ out[i]
    return out


def studio_frame(q, acc):
    # For two ends of a rigid link, a2-a1 = R'' d. The two independent
    # baselines need only agree on left/right. Segment origins, marker
    # calibration and the harness prevent a precise skeleton fit.
    def filt(a):
        return gaussian_filter1d(a, 6., axis=0)[3:-3]

    curve = filt((q[2:]-2*q[1:-1]+q[:-2])*HZ**2)
    motion = filt(acc[1:-1])

    def link(a,b):
        target = (motion[:,b]-motion[:,a]).ravel()
        return np.linalg.lstsq(curve[:,a].reshape(-1,3), target, rcond=.0001)[0]

    base = np.stack([(link(0,19)-link(0,15))[:2],
                     (link(4,11)+link(11,12)-link(4,7)-link(7,8))[:2]])
    base /= np.linalg.norm(base,axis=-1,keepdims=True)
    assert base[0] @ base[1] > .87
    x,y = base.mean(0)/np.linalg.norm(base.mean(0))
    return np.array([[x,y,0.],[0.,0.,1.],[y,-x,0.]])


@lru_cache(None)
def movement(cue):
    a,b = CUES[cue]
    sl = slice(a-324, b+216)
    r = relative(measurements('Angular-Velocity')[sl])
    r = r @ r[324].swapaxes(-1,-2)
    frame = studio_frame(r, measurements('Acceleration')[sl])
    return frame @ r[324:325+b-a] @ frame.T


def sample(cue, phase):
    pose = movement(cue)
    times = np.linspace(0., 1., len(pose))
    return {k:Slerp(times, Rotation.from_matrix(pose[:,i]))(np.clip(phase,0.,1.)).as_matrix()
            for k,i in PARTS.items()}
