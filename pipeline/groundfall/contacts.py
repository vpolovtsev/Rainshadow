# [FICTIONAL] Weighted pose fit against the support surface.
"""Analytic contact Jacobian. The game samples the actual local terrain later."""
from functools import lru_cache
import numpy as np
from scipy.ndimage import gaussian_filter1d as blur
from scipy.spatial.transform import Rotation as Rot

from footprint import hull_samples
from landing import (DELTA, NAMES, PARENT, UP, SIDE, apply, global_angles,
                     inv, joints, local, smooth, soften, unit)

COUNT = len(NAMES)


@lru_cache(None)
def support(pack):
    probes = hull_samples()
    return {k:probes[pack if k=='Load' else k] for k in NAMES}


def compression(world,pos,pack):
    loaded = smooth((world["Chest"][:,1,2]-.27)/.64) * smooth((.77-pos[:,1])/.55)
    # Divide the give through the packed fabric. The rope and flat
    # backplate remain at the load joint. Retain the full shoulder width.
    return 1.-loaded*{'Day':.25,'Haul':.33,'Expedition':.397}[pack]


def lows(pos,world,pack,patch=False,scale=None):
    lowest = []
    xyz = joints(pos,world)
    for key,pts in support(pack).items():
        q = world[key]
        if key=='Load' and scale is not None:
            q = q.copy()
            q[:,:,2] *= (scale/.86)[:,None]
        h = q[:,1]@pts.T
        height = h.min(axis=1)
        share = np.exp((height[:,None]-h)/.006)
        average = (share@pts)/share.sum(1,keepdims=True)
        arm = apply(q,average)
        arm[:,1] = height
        lowest.append(xyz[key]+arm)
    if patch:
        # The two cross sections carry a couple when a pack is flat.
        # Tracking a single corner would let the solver tip it to and fro.
        q = world['Load'].copy()
        if scale is not None:
            q[:,:,2] *= (scale/.86)[:,None]
        bag = support(pack)['Load']
        for high in [True,False]:
            for left in [True,False]:
                pts = bag[((bag[:,1]>-.15)==high) & ((bag[:,0]>.0)==left)]
                idx = np.argmin(q[:,1]@pts.T,axis=1)
                lowest.append(xyz['Load']+apply(q,pts[idx]))
    return xyz,np.stack(lowest,axis=1)


def chain(name):
    while name:
        yield name
        name = PARENT[name]


LINKS = np.array([[key in chain(tip) for key in NAMES] for tip in NAMES])
GIVE = np.array([.067,.15,.118,.185,.12,.068]+[.30,.243,.14,.185,.228,.17,.19]*2)


def freedom(world):
    # Knees/elbows only bend around the rig's own hinges.
    axes = (np.tile(np.eye(3),(len(world["Hips"]),COUNT,1,1))
            * GIVE[None,:,None,None])
    for side in "LR":
        a,b = DELTA[side+'Elbow'],DELTA[side+'Hand']
        for k,axis in [('Knee', SIDE), ('Elbow', unit(np.cross(a,b))), ('Toe',SIDE)]:
            name = side+k
            v = apply(world[name],axis)
            axes[:,NAMES.index(name)] = (v[:,:,None]*v[:,None,:])*GIVE[NAMES.index(name)]
    return axes


def lift(name,t,root,world,pack='Haul'):
    base = local(world)
    scale = compression(world,root,pack)
    _,low = lows(root,world,pack,True,scale)
    contacts = (*NAMES, 'Load','Load','Load','Load')
    links = LINKS[[NAMES.index(k) for k in contacts]]
    foot = np.array([k.endswith(('Boot','Toe')) for k in contacts])
    # Keep the flight interval of the forward step. A clear toe must
    # not feed a false change of floor height back into the pelvis.
    floor = blur(np.min(low[:,foot,1],axis=1),2.)
    tune = np.clip(floor,-.068,.074)*smooth((root[:,1]-.27)/.42)
    if name=='stride':
        tune *= 1.-smooth((t-.345)/.16)
    root = root.copy()
    root[:,1] -= tune
    raw = low[:,:,1]-tune[:,None]
    desired = np.maximum(raw,0.)
    late = smooth((t[:,None]/t[-1]-.65)/.25)
    reach = np.where(foot,.058,.022)
    # Gravity draws a hand, boot or helmet into final support while the
    # pack can still carry the torso high. Never stretch a joint.
    edge = np.array([k.endswith(('Head','Hand','Elbow','Boot','Toe')) for k in contacts])
    lock = np.maximum(1.-smooth((raw-.011)/reach),late*edge*(1.-smooth((raw-.05)/.28)))
    desired = desired*(1.-lock) - .008*lock
    head = NAMES.index('Head')
    lock[:,head] = np.maximum(lock[:,head],late[:,0])
    desired[:,head] *= 1.-late[:,0]
    # The pelvis must share load with each contact, particularly on a
    # backward roll over a rucksack. Use a small angle fit, relinearizing
    # at the changing lowest point of each body part.
    output = root.copy()
    fitted = world
    up = np.array([.0,.074,.0])
    priority = np.array([.0 if k=='Load' else (.07 if k in ['Chest','Belt','Neck'] else (.69 if k.endswith(('Hand','Boot','Head')) else .32)) for k in contacts])
    prior = np.tile(priority, (len(t),1))
    back = smooth((world['Chest'][:,1,2]-.22)/.54)
    prior[:,head] *= 1.-.86*back
    prior[:,0] += .47*back
    for loop in range(25):
        xyz,points = lows(output,fitted,pack,True,scale)
        current = local(fitted)
        y = points[:,:,1]
        distance = np.stack([xyz[k] for k in NAMES],axis=1)
        arm = points[:,:,None,:]-distance[:,None,:,:]
        axes = freedom(fitted)
        deriv = np.cross(arm,UP)*links[None,:,:,None]
        deriv = np.einsum('nfja,njab->nfjb',deriv,axes)
        jac = np.empty((*y.shape,1+3*COUNT))
        jac[:,:,0] = up[1]
        jac[:,:,1:] = deriv.reshape(*y.shape,-1)
        # Pull each joint back to its performance whenever it can move
        # without crossing the ground. Use a stronger normal response for
        # penetration than for a foot merely in the vicinity of a plant.
        # The deepest contact takes precedence. Fixing all lows as
        # equalities lets an oversized pack float the entire body.
        penalty = 1./(1.+prior*(59.*lock+10.*(raw<-.005)))
        regular = np.zeros((len(t),jac.shape[2]))
        regular[:,0] = (root[:,1]-output[:,1])/up[1]
        for i,(k,parent) in enumerate(PARENT.items()):
            q = Rot.from_matrix(base[k] @ inv(current[k])).as_rotvec()
            if parent:
                q = apply(fitted[parent],q)
            regular[:,i*3+1:i*3+4] = q/GIVE[i]
        cost = jac@inv(jac)
        free = y+apply(jac,regular)
        hard = np.zeros_like(y,dtype=bool)
        for _ in range(8):
            system = cost+np.eye(len(contacts))[None,:,:]*np.where(hard,.00092,penalty)[:,:,None]**2
            error = np.where(hard,.0,desired)-free
            force = np.linalg.solve(system,error[...,None])[...,0]
            trial = free+apply(cost,force)
            active = ((trial<-.0003) & ~hard) | (hard & (force>.0))
            if np.array_equal(active,hard):
                break
            hard = active
        correction = regular + apply(inv(jac),force)
        correction = blur(correction, 1.36 if loop<12 else .68, axis=0)
        gain = .4 if loop < 7 else (.197 if loop<16 else .092)
        output[:,1] += gain*np.clip(correction[:,0]*up[1],-.113,.113)
        for i,(k,parent) in enumerate(PARENT.items()):
            dv = apply(axes[:,i],correction[:,i*3+1:i*3+4])
            dv /= np.maximum(1.,np.linalg.norm(dv,axis=-1,keepdims=True)/.27)
            if parent:
                dv = apply(inv(fitted[parent]),dv)
            current[k] = Rot.from_rotvec(dv*gain).as_matrix() @ current[k]
        fitted = global_angles(current)
    # A thick pack can hold the shoulders clear. The helmet cannot
    # always reach the floor without overextending the neck.
    body = local(fitted)
    for k,bound in [('Neck',.63), ('Head',.41)]:
        a = Rot.from_matrix(body[k]).as_rotvec()
        m = np.linalg.norm(a,axis=1,keepdims=True)
        turn = np.minimum(m,bound)+.16*np.tanh(np.maximum(m-bound,0.)/.16)
        body[k] = Rot.from_rotvec(unit(a)*turn).as_matrix()
    fitted = soften(global_angles(body),1.37)
    output = blur(output,.92,axis=0)
    _,floor = lows(output,fitted,pack,scale=scale)
    delta = floor[:,:,1].min(axis=1)
    output[:,1] -= delta
    # A second support can rotate down under gravity after the
    # shoulder and hip come to rest. Rotate the whole leg around its
    # socket, respecting a knee or shin already on the floor.
    relax = smooth((t/t[-1]-.65)/.30)
    for _ in range(4):
        xyz,hits = lows(output,fitted,pack,scale=scale)
        for side in 'LR':
            leg = [side+k for k in ('Hip','Knee','Boot','Toe')]
            points = hits[:,[NAMES.index(k) for k in leg]]
            pivot = xyz[side+'Hip']
            target = points[np.arange(len(t)),2+np.argmin(points[:,2:,1],axis=1)]
            axis = np.cross(UP,target-pivot)
            radius = np.linalg.norm(axis,axis=-1)
            axis = unit(axis)
            speeds = np.cross(axis[:,None,:],points-pivot[:,None,:])[:,:,1]
            max_turn = np.min(np.where(speeds<-.025,(points[:,:,1]+.001)/np.maximum(.025,-speeds),9.),axis=1)
            amount = np.clip(np.minimum(max_turn,target[:,1]/np.maximum(.2,radius)),.0,.10)*relax
            amount *= smooth((radius-.15)/.23)
            tilt = Rot.from_rotvec(axis*blur(amount,1.)[:,None]).as_matrix()
            for k in leg:
                fitted[k] = tilt @ fitted[k]
    # A calf can land before the boot. Ease the foot alone onto an
    # outer edge and complete the arch of the toe. A wrist may also
    # continue down after the pack has taken the weight of the back.
    for _ in range(4):
        xyz,hits = lows(output,fitted,pack,scale=scale)
        for side in 'LR':
            for bones in (('Boot','Toe'),('Arm','Elbow','Hand')):
                keys = [side+k for k in bones]
                ends = hits[:,[NAMES.index(k) for k in keys[-2:]]]
                pivot = xyz[keys[0]]
                bottom = ends[np.arange(len(t)),ends[:,:,1].argmin(axis=1)]
                arm = np.cross(UP,bottom-pivot)
                radius = np.linalg.norm(arm,axis=-1)
                limit = .051 if bones[0]=='Boot' else .078
                turn = np.clip(bottom[:,1]/np.maximum(.045,radius),0.,limit)*relax
                turn *= smooth((radius-.012)/.034)
                tilt = Rot.from_rotvec(blur(unit(arm)*turn[:,None],1.4,axis=0)).as_matrix()
                for k in keys:
                    fitted[k] = tilt @ fitted[k]
    _,floor = lows(output,fitted,pack,scale=scale)
    output[:,1] -= floor[:,:,1].min(axis=1)
    return output,fitted
