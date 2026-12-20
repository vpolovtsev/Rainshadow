# [FICTIONAL] Presentation rig, movement and surface response use game values.
"""python -B performance.py. Retarget Vicon skeletons to the field rig.

Channels: pelvis point; local rotations hips through load; each side's three free
and three braced arm rotations, level sole centre (w = plant confidence) and
boot orientation. Hip, knee, toe and ground slope are solved on the field.
"""
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation
from cmu import read, apply, xyz
from rig import BIND, ENGINE, OUT, smooth


def unit(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def inv(a):
    return a.swapaxes(-2, -1)


def align(a, b):
    a, b = unit(a), np.atleast_2d(unit(b))
    q = np.column_stack((np.cross(a, b), 1. + (a*b).sum(-1)))
    return Rotation.from_quat(q).as_matrix()


def quat(rot):
    return Rotation.from_matrix(ENGINE @ rot @ ENGINE).as_quat(canonical=True)


def vec(v, confidence):
    return np.column_stack((v @ ENGINE, confidence))


def ease_seam(x, n):
    # Distribute a correction across the two ends, not over the support interval.
    delta = x[-1] - x[0]
    bias = smooth(np.arange(n)/n)[:, None]*.5*delta
    x[:n] += bias[::-1]
    x[-n:] -= bias
    x[0] = x[-1] = (x[0]+x[-1])*.5


def arm(upper, lower, s, side, wrist=None):
    # Bind has slightly bent elbows. Transport the forearm with the upper arm
    # before taking the remaining rotation, so twist does not fold the sleeve.
    a = BIND[side+'Elbow'] - BIND[side+'Arm']
    b = BIND[side+'Hand'] - BIND[side+'Elbow']
    u = align(a, upper)
    v = align(b, apply(inv(u), lower))
    if wrist is None:
        hand = np.broadcast_to([-.092*s,.159,-.058],lower.shape)
        h = align(b, apply(inv(u@v),hand))
    else:
        # Transfer changes in wrist flexion and pronation, not the differing
        # calibration poses. The radius points along signed X in the capture.
        rotation = Rotation.from_matrix(wrist)
        delta = (rotation * rotation.mean().inv()).as_rotvec()
        delta = gaussian_filter1d(delta, 4., axis=0)
        delta = .24*np.tanh(delta*2.4)
        frame = align(np.array([s,0.,0.]), b)[0]
        h = align(b, b + np.array([-.019*s, -.014, 0])) @ Rotation.from_rotvec(delta @ frame.T).as_matrix()
    return [quat(u), quat(v), quat(h)]


def attention():
    # A real look-around, relative to the sternum: remove the deep bend of
    # this take but retain its search, small corrections, pauses and nods.
    _, look = read('139_01')
    neck = inv(look['thorax']) @ look['head']
    yaw = np.arctan2(neck[:,0,2], neck[:,2,2])
    pitch = np.arcsin(-neck[:,1,2])
    roll = np.arctan2(neck[:,1,0], neck[:,1,1])
    angles = np.rad2deg(np.column_stack((pitch, yaw, roll)))
    angles = gaussian_filter1d(angles, 10., axis=0)
    angles -= np.median(angles,axis=0)
    angles *= [.43, 1., .22]
    angles = np.clip(angles, [-12,-46,-7], [15,46,7])
    ease_seam(angles, 68)
    return quat(xyz(angles[::6]))[:,None,:]


def sleeves(upper, lower, s):
    # Preserve the anterior/posterior travel and actual elbow flexion. The
    # only substantial lateral change is clearance for the wider vest.
    upper[:,0] = s*(.058+np.clip(.65*upper[:,0]*s,-.009,.052))
    lower[:,0] = s*np.clip(lower[:,0]*s,-.080,.045)
    upper[:,2] += .012
    # Check wrist clearance on the target anatomy, not the longer source
    # forearm. The hand can cross in front of the vest once it clears the belt.
    shoulder = BIND['LArm'] * [s,1.,1.]
    elbow = shoulder + unit(upper)*np.linalg.norm(BIND['LElbow']-BIND['LArm'])
    length = np.linalg.norm(BIND['LHand']-BIND['LElbow'])
    wrist = elbow + unit(lower)*length
    margin = .316 - .122*smooth((wrist[:,2]-.092)/.15)
    reach = np.maximum(margin-elbow[:,0]*s, unit(lower)[:,0]*length*s)
    lower[:,0] = s*reach*np.linalg.norm(lower[:,1:],axis=1)/np.sqrt(length*length-reach*reach)
    return upper,lower


def support(foot, pitch, toe, clearance, side, kind, stride):
    """Map a measured recovery to a stationary sole on either end.

    Cycles begin on the left strike; the second strike is half a cycle later.
    Track the centre of a level sole, not the ankle marker, which travels even
    when the foot is planted as the performer rolls onto the forefoot.
    """
    run = kind == 'jog'
    phase = (np.linspace(0., 1., len(foot)) + (0. if side > 0 else .5)) % 1.
    # Heel-down to toe release measured on 16_15 and 16_35. The other
    # performers share these two windows so changing gait doesn't double-step.
    duty, mid = (.334, .15) if run else (.575, .278)
    swing = np.clip((phase-duty)/(1.-duty), 0., 1.)
    free = smooth(swing/.31)*smooth((1.-swing)/.23)
    # Take out the individual rest inclination of the marker shoe. Its axes
    # can differ by several degrees between the two sides of one calibration.
    flat = np.abs(phase-mid) < .054
    pitch -= np.median(pitch[flat])
    pitch = np.clip(pitch, -.34, 1.07)
    pitch *= .7 + .3*free
    toe = np.clip(toe, -.34, .34)
    heading = np.median(toe[flat])
    toe = heading*.52 + (toe-heading)*free*.43 + side*.047
    # Project the original ankle onto the retargeted level shoe. Blend back
    # into the measured recovery only in the air; both ends have zero drift.
    foot[:,2] += .045 + .0896*np.sin(pitch)
    foot[:,2] *= stride*(.32 if run else .52)/np.ptp(foot[:,2])
    plant = side*np.clip(np.median(foot[flat,0])*side, .078, .115)
    foot[:,0] = plant + free*(foot[:,0]-plant)*.84
    travel = (mid-phase)*stride + stride*smooth(swing)
    foot[:,2] = travel + free*(foot[:,2]-travel)
    # In a clipped running cycle the arriving foot can hover for several
    # frames. Land the heel, keep real flexion through recovery and preserve
    # a low arc even on walking takes whose forefoot marker grazes the floor.
    arc = np.sin(np.pi*swing)
    foot[:,1] = np.maximum(clearance*(.84 if run else 1.)*free, arc*(.097 if run else .058))
    # Signed distance inside the support window, remapped about .5. This is
    # linear at release so the blended walk/run has one continuous stance.
    distance = duty*.5 - np.abs((phase-duty*.5+.5) % 1. - .5)
    confidence = np.clip(.5+distance*1.8, 0., 1.)
    return pitch, toe, confidence


def retarget(kind, h, center, hips, torso, head, r, reflection, joint, mirror):
    """Shared rig mapping for cyclic locomotion and non-repeating gestures."""
    n = len(h)
    z = np.zeros(n)
    # The independent, free-running gaze track is added after gait selection.
    belt = (hips+torso)*.5
    neck = torso*.48 + head*.52
    # Lag the attachment, not the carrier. Load bounce follows the measured
    # vertical velocity, roll and pitch oppose their supporting shoulder.
    lag = gaussian_filter1d(torso, 5., axis=0) - torso
    lag[:,0] += np.clip(np.gradient(center[:,1])*380., -3.8, 3.8)
    lag[:,2] += (hips[:,2]-torso[:,2])*.24
    channels = [vec(center,z)]
    parent = np.eye(3)
    for track in [hips, belt, torso, neck, head]:
        bone = xyz(track)
        channels.append(quat(inv(parent) @ bone))
        parent = bone
    channels.append(quat(xyz(lag)))

    for side, s in [('L',1), ('R',-1)]:
        prefix = (('r' if side=='L' else 'l') if mirror else side.lower())
        def mark(k):
            return joint(prefix+k)
        # Shoulder/hand trajectories expressed in chest space: the chest may
        # incline further under load without an elbow swinging through it.
        upper = apply(inv(xyz(torso)), mark('humerus')-mark('clavicle'))
        lower = apply(inv(xyz(torso)), (mark('wrist')+mark('radius'))*.5-mark('humerus'))
        upper, lower = sleeves(upper,lower,s)
        wrist = reflection @ inv(r[prefix+'radius']) @ r[prefix+'hand'] @ reflection
        channels.extend(arm(upper, lower, s, side, wrist))
        upper = (upper-upper.mean(0))*.088+[s*.063,-.245,.173]
        lower = (lower-lower.mean(0))*.110+[-s*.123,.168,.103]
        channels.extend(arm(upper, lower, s, side))

        ankle = mark('tibia')
        ball = mark('foot')
        direction = unit(ball-ankle)
        pitch = np.arcsin(np.clip(-direction[:,1], -1, 1))-.345
        pitch = np.sign(pitch)*np.maximum(0., np.abs(pitch)-.048)
        # Toe yaw becomes indeterminate on the high recovery portion of a
        # jog. Hold the frontal reference as that segment approaches vertical.
        toe = np.arctan2(direction[:,0], np.maximum(direction[:,2], .36))
        toe = np.clip(toe, -.84, .84)
        foot = center + ankle-h
        foot[:,0] += s*.026
        foot[:,2] += .014
        if kind == 'idle':
            foot[:,0] = s*.158
            foot[:,2] = -.006+s*.063
            pitch *= 0
            toe = z + s*.09
        if kind == 'turn':
            foot[:,0] = s*.14 + (foot[:,0]-foot[:,0].mean())*.38
            foot[:,2] = (foot[:,2]-foot[:,2].mean())*.53
            toe *= .42
        # Sole must roll from the heel onto the forefoot. Calibrated marker
        # heights differ across actors, so measure clearance above each floor.
        clearance = np.minimum(ankle[:,1]-np.percentile(ankle[:,1],6),
                               ball[:,1]-np.percentile(ball[:,1],6))
        clearance = np.maximum(clearance-.006, 0.)
        if kind == 'transfer':
            # These are measured recoveries only. Runtime heel locks keep
            # control of the stride, terrain and the contacting sole.
            level = clearance < .012
            pitch = np.clip(pitch - np.median(pitch[level]), -.32, 1.04)
            toe = .60*np.clip(toe, -.54, .54) + s*.046
            foot[:, 0] = s*np.clip(foot[:, 0]*s, .036, .26)
            foot[:, 1] = np.minimum(.26, clearance*.84)
            foot[:, 2] = np.clip(foot[:, 2]+.045+.0896*np.sin(pitch), -.62, .54)
            confidence = 1.-smooth((clearance-.004)/.052)
        elif kind in ('walk', 'jog'):
            pitch, toe, confidence = support(foot, pitch, toe, clearance, s, kind,
                                            2.08 if kind == 'jog' else 1.295)
        else:
            foot[:,1] = 0.
            confidence = np.ones(n)
        channels.append(vec(foot,confidence))
        channels.append(quat(xyz(np.rad2deg(np.column_stack((pitch, toe, z))))))
    return channels


def take(kind, key, first, last, step, mirror=False):
    positions, rotations = read(key)
    sl = slice(first, last+1)
    p = {k:v[sl] for k,v in positions.items()}
    r = {k:v[sl] for k,v in rotations.items()}
    n = len(r['root'])
    z = np.zeros(n)
    moving = kind in ('walk', 'jog')
    yaw = np.rad2deg(np.unwrap(np.arctan2(r['root'][:,0,2], r['root'][:,2,2])))
    if kind == 'turn':
        ref = gaussian_filter1d(yaw, 8.)
    else:
        ref = np.full(n, np.median(yaw))
    base = xyz(np.stack([z,-ref,z], axis=1))
    reflection = np.diag([-1., 1., 1.]) if mirror else np.eye(3)
    frame = reflection @ base

    def local(k):
        m = frame @ r[k] @ reflection
        return Rotation.from_matrix(m).as_euler('xyz', degrees=True)

    def joint(k):
        return apply(frame, p[k])

    h = (joint('lhipjoint')+joint('rhipjoint'))*.5
    center = h.copy()
    center[:, [0,2]] -= np.linspace(h[0,[0,2]], h[-1,[0,2]], n)
    center[:, [0,2]] -= center[:, [0,2]].mean(0)
    if not moving:
        center[:,0] *= .65 if kind == 'idle' else .75
        center[:,2] *= .38
    else:
        center[:,0] *= 1.12
    center[:,1] -= center[:,1].mean()
    center[:,1] *= dict(idle=.70, turn=.82, walk=.95, jog=.78)[kind]
    center[:,1] += dict(idle=.899, turn=.882, walk=.884, jog=.852)[kind]

    def orient(k, mean, weight):
        raw = local(k)
        return (raw-raw.mean(0))*weight + mean

    hips = orient('root', [2,0,0], .88)
    torso = orient('thorax', [dict(idle=6,turn=8,walk=8,jog=14)[kind],0,0], .93)
    head = orient('head', [3,0,0], .82)
    if moving:
        # Scapular rise and protraction are visible at the two shoulder
        # markers but absent from the torso channel. Our rig has no clavicle
        # bones, so give the upper rib cage a share of that counter-motion.
        axis = joint('lclavicle') - joint('rclavicle')
        if mirror:
            axis *= -1.
        shoulders = np.rad2deg(np.arctan2(axis[:,[2,1]],axis[:,0:1]))
        torso[:,1:] += (shoulders-shoulders.mean(0))*[-.34,.48]
    if kind == 'turn':
        head[:,1] += -6 if mirror else 6
    channels = retarget(kind, h, center, hips, torso, head, r, reflection, joint, mirror)
    for i, arr in enumerate(channels):
        # Both support paths already meet at the same ground point. Blending
        # their ends would introduce slip at the very instant of heel strike.
        if not moving or i not in (13,21):
            ease_seam(arr, min(50, n//7))
    data = np.stack(channels, axis=1)[::step]
    return data


if __name__ == '__main__':
    clips = {
        'walk':take('walk', '16_15', 133, 273, 4),
        'jog':take('jog', '16_35', 1, 97, 3),
        'idle':take('idle', '140_06', 997, 2197, 6),
        'left':take('turn', '69_16', 207, 379, 4),
        'right':take('turn', '69_16', 207, 379, 4, mirror=True),
        # Retain each performer's weight transfer, not just their arms.
        # 07_01 and 16_45 start on the opposite foot.
        'passing':take('walk', '07_01', 126, 254, 4, mirror=True),
        'open':take('jog', '02_03', 53, 149, 3),
        'high':take('jog', '16_45', 12, 96, 3, mirror=True),
        'attention':attention(),
    }
    with (OUT/'performance.tres').open('w', encoding='ascii') as f:
        f.write('[gd_resource type="Resource" format=3]\n\n[resource]\n')
        for name, rows in clips.items():
            print(name, rows.shape, np.round(rows[:,0,:3].mean(0), 4))
            packed = ','.join('%.7g'%v for v in rows.ravel())
            f.write('metadata/%s = PackedVector4Array(%s)\n'%(name,packed))
