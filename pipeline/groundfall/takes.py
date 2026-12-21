# [FICTIONAL] Editorial timing, blend regions and starting postures.
"""The frame numbers below are zero based. See reference/groundfall."""
import numpy as np
from scipy.interpolate import PchipInterpolator

from balance_loss import sample
from landing import (NAMES, RATE, blend, global_angles, local, mix,
                     resample, reverse, smooth, soften)

# Hold the approach a little longer than the transfer of weight.
# The reverse passages supply planted poses. We retime them for descent.
CLIPS = {
    'slip': ('90_18','slip', [(0,71),(.25,101),(.5,131),(.84,172),(1.38,237)]),
    'pitch': ('140_01','pitch', [(0,561),(.23,513),(.51,433),(.72,356),
                                 (.88,308),(1.07,245),(1.22,201),(1.52,132)]),
    'seat': ('140_09','back', [(0,563),(.32,490),(.56,420),(.72,324),
                              (.91,246),(1.14,159),(1.49,64)]),
    'sink': ('77_16','low', [(0,460),(.31,403),(.55,343),(.81,275),
                            (1.02,217),(1.33,139)]),
    'knee': ('77_17','knee', [(0,563),(.27,486),(.51,399),(.71,320),
                             (.95,229),(1.27,133)]),
    'roll': ('140_04','side', [(0,829),(.25,775),(.48,689),(.64,554),
                               (.85,446),(1.,372),(1.32,254),(1.61,139)]),
    'flank': ('77_18','turn', [(0,351),(.61,329),(.80,269),(.99,216),
                              (1.19,148),(1.45,73)]),
    'stride': ('104_13','brace', [(0,400),(.24,430),(.4,453),(.69,477),(1.24,482)])
}
# Prefix and contact section use different equipment and calibration.
# Bring the measured angular change with us, in the rig's standing frame.
def reaction(pose, cue, t):
    width = {'back':.39, 'turn':.38, 'pitch':.33, 'slip':.29}.get(cue,.305)
    phase = t/width
    active = sample(cue, phase)
    if cue=='turn':
        _,active = reverse(np.zeros((len(t),3)), active)
    _,stance = resample('90_18', np.full(len(t),53.))
    w = 1.-smooth((phase-.4)/1.01)
    measured = local({k:active[k] @ stance[k] for k in NAMES})
    relative = local(pose)
    result = {}
    for k in NAMES:
        amount = .93
        if k.endswith(('Arm','Hand','Elbow')):
            amount = .42
        if k.endswith(('Toe','Knee','Boot','Hip')):
            amount = .31
        if cue in ('back','side','low') and k in ('Chest','Head','Neck','Belt'):
            amount *= .68
        # Limit a single sleeve's change about its long axis without
        # replacing the independently measured left and right timings.
        response = measured[k]
        result[k] = mix(relative[k],response,amount*w)
    return global_angles(result)


def source(name):
    take,cue,curve = CLIPS[name]
    at,frame = np.array(curve).T
    t = np.arange(round(at[-1]*RATE)+1)/RATE
    ids = PchipInterpolator(at,frame)(np.minimum(t,at[-1]))
    pos,world = resample(take,ids)
    if name=='slip':
        pos[:,1] -= .268
        pos[:,2] -= .103*smooth(t/.64)
    if name=='flank':
        # Join a collapsing knee to a supported lateral roll. No mid-air
        # twist or lift from the acrobatic take enters this variation.
        first = resample('140_03', np.interp(t,[0,.29,.56,.77],[762,681,566,482]),
                         yaw=-23.)
        pos,world = blend(first,(pos,world),(t-.13)/.55)
        pos[:,0] = np.interp(t,[0,.18,.61,1.,1.44],[.0,.034,.334,.446,.482])
        pos[:,2] = np.interp(t,[0,.18,.62,1.45],[.0,-.015,-.172,-.234])
    if name=='stride':
        start = resample(take,ids,facing=431)
        end = resample('90_16', np.interp(t,[0,.37,.58,.79,1.,1.24],[404,416,433,451,476,504]),
                       facing=327, yaw=180.)
        pos,world = blend(start,end,(t-.236)/.47)
        pos[:,1] = PchipInterpolator([0,.19,.37,.51,.68,.762,.88,1.25],
                                     [.93,.841,.80,.694,.379,.14,.164,.152])(t)
        pos[:,2] = PchipInterpolator([0,.31,.58,.79,1.25],[0,.29,.75,1.056,1.133])(t)
        pos[:,0] = np.interp(t,[0,.23,.53,.8,1.25],[0.,.021,-.083,-.113,-.054])
    pos[:,1] = np.maximum(.106,pos[:,1])
    neutral = .768 if name=='knee' else .917
    pos[:,1] += (neutral-pos[0,1])*(1.-smooth(t/.37))
    world = reaction(world,cue,t)
    return t,pos,soften(world,1.18)
