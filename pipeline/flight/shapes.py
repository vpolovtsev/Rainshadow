"""Hand-fitted cuts of the credited shells; metres, Y up, forward -Z.

Part indices refer ONLY to the immutable raw archives beside their publisher
metadata. No rig, animation or material from another game is involved.
"""
# [FICTIONAL] The game silhouettes and moving surfaces are visual approximations.
from dataclasses import dataclass
import numpy as np
from source import Source, islands


@dataclass
class Surface:
    xyz: np.ndarray       # face, corner, axis
    finish: str
    tint: np.ndarray      # face, corner (relative sRGB lightness or RGB trim)
    joint: str = ''


def piece(source, primitive, skin='skin', *, keep=None, omit=(), value=1., tex=None, fit=None, joint=''):
    _, _, verts, faces, uv = primitive
    if keep is not None or omit:
        mask = np.zeros(len(faces), bool)
        for j, subset in enumerate(islands(verts, faces)):
            if j not in omit and (keep is None or j in keep):
                mask |= subset
        faces = faces[mask]
    xyz = verts[faces]
    if fit:
        xyz = fit(xyz)
    tint = np.full(faces.shape, value, np.float32)
    if tex is not None:
        img, gain, offset = tex
        y,x = np.moveaxis(np.array(img.size) * (uv[faces] % 1), 2, 0)[::-1].astype(int)
        tint *= np.clip(np.asarray(img)[y,x] * gain + offset, .24, 1.42)
    return Surface(xyz, skin, tint, joint)


def sample(src, index):
    return src.image(index).convert('L')


def pose(parts, origin, scale, order=(0,1,2)):
    # Rotate in the horizontal plane without mirroring surface winding.
    for part in parts:
        part.xyz = ((part.xyz - origin) * scale)[..., order]
    return parts


def falcon(s, objects):
    # Rescale the donor's very wide planform without crushing the canopy.
    def fit(p):
        p[...,2] *= np.interp(abs(p[...,2]), [0, 40, 110, 390], [1.07, 1.07, .91, .82])
        # Shorten the extended tip and move the paint break forward.
        x,y,z = np.moveaxis(p, -1, 0)
        y += np.interp(x, [220,344,434,512], [0,3,4,5])
        x[x>300] = np.interp(x[x>300], [300,344,434,513], [300,359,489,513])
        return p
    parts = [piece(s, objects[0], keep=(0,1,2,13,14), fit=fit, value=.91),
             piece(s, objects[0], keep=(43,), fit=fit, value=.81),
             piece(s, objects[1], keep=(*range(8),10,11,12,13,38,40), fit=fit),
             piece(s, objects[2], 'metal'), piece(s, objects[3], 'metal'),
             piece(s, objects[4], keep=(0,), value=.7)]
    return pose(parts, (50, 241, 0), (-.0166, .016, .0166), (2,1,0))


def chengdu(s, objects):
    parts = []
    for obj in objects:
        i,m,p,f,u = obj
        if i == 0:
            parts.append(piece(s, obj, 'metal', keep=(29,)))
            parts.append(piece(s, obj, keep=(32,35,36,88,89), value=.72))
        elif i in (1,2):
            # Remove extended gear. Keep the small paired swept tail fins.
            mask = p[f]
            remove = (mask[:,:,1].min(1) < 1.155) & (mask[:,:,2].max(1) > -4.9)
            parts.append(piece(s, (i,m,p,f[~remove],u), value=.91 if m==1 else 1.))
        elif i == 3:
            # Closed underside used to put a second glass sheet across the
            # cabin. A fitted open-bottomed arch replaces this whole island.
            continue
        elif i == 5:
            parts.append(piece(s, obj, 'metal'))
        else:
            parts.append(piece(s, obj))
    return pose(parts, (0,2.1,0), (-1.,1.,-1.))


def flanker(s, objects):
    # The raw file is a display of five differently transformed copies. Use
    # the single level one at the centre, not the four formation extras.
    parts = []
    for i in (57,58,59,60,61,62,63,64):
        finish = 'glass' if i==58 else 'metal' if i in (60,61,62) else 'skin'
        parts.append(piece(s, objects[i], finish))
    return pose(parts, (4.554,4.22,.3), (-1.39,1.34,-1.32))


def phantom(s, objects):
    parts = []
    for i, obj in enumerate(objects[:13]):
        if i == 7:
            _,m,p,f,u = obj
            panes = p[f][:,:,1].min(1) > .0242
            # An independent arch and metal skirt replace the upper tube.
            obj = (i,m,p,f[~panes],u)
        parts.append(piece(s, obj, 'metal' if i in (0,4,6) else 'skin', value=.57 if i==0 else 1.))
    return pose(parts, (.002,.016,0), (-75.,78.,76.), (2,1,0))


def apache(s, o):
    paint = sample(s, 0), .012, .48
    parts = [piece(s, o[0], 'glass'),
             piece(s, o[1], keep=(1,4,*range(7,23),25,26,29,30,31,33,35,37,39,*range(41,53),*range(54,70)), tex=paint),
             piece(s, o[3], 'metal', keep=range(2,8), joint='CrownHub'),
             piece(s, o[4], 'metal', keep=(0,1,2,5,6,9,10), joint='FinHub')]
    return pose(parts, (0,2.09,-1.), (-1.,1.,-1.))


def storm(s, o):
    from storm_detail import dress
    # The licensed donor is not the target family. Sculpt a narrower cheek,
    # forward stepped windows, raised spine, canted clipped fin, squarer
    # shoulders and longer running deck against both archive views.
    def profile(p):
        x,y,z = np.moveaxis(p, -1, 0)
        tail = np.clip((-z-440)/235, 0., 1.)
        y += tail * (42 + np.clip(y/240, -.7, .25)*23)
        y -= np.clip((y-218)/12, 0., 1.) * (1.-tail) * 19
        # Lift and round off the end of the chin instead of a sharp point.
        y += np.clip((z-538)/110,0.,1.)*19
        z -= np.clip((y-60)/170, 0., 1.)*tail*34
        x *= np.interp(z, [-900,-350,-140,40,200,650], [.91,.9,1.03,1.1,.91,.77])
        z[:] = np.interp(z, [-980,-730,-300,0,125,430,659], [-989,-770,-285,0,139,530,665])
        y += np.interp(z, [-300,0,138,250,430,600], [0,0,9,16,19,7])
        return p
    def gear(p):
        x,y,z = np.moveaxis(p, -1, 0)
        front = z>0
        x[front] *= .76
        z[front] += 85
        z[~front] -= 90
        y[~front] += 67
        y[front] += 29
        return p
    def shoulders(p):
        x,y,z = np.moveaxis(p, -1, 0)
        x *= 1.09
        y -= 10
        z[:] = z*1.12 + 99
        return p
    # Lift the spinning crown clear of the roof. Recover only the centre of
    # the original rotor for a small collar, not its static blade silhouette.
    i, m, points, faces, tex = o[11]
    radial = np.linalg.norm(points[:,[0,2]],axis=1)
    collar = (i,m,points,faces[radial[faces].max(1)<45],tex)
    def centre(p):
        x,y,z = np.moveaxis(p, -1, 0)
        y[:] = (y-217.)*1.13 + 229.
        x[:] = (x-.7)*.78
        z[:] = (z+2.6)*.78-2.55
        return p
    def crown(p):
        p = profile(p)
        p[...,1] += 28.3
        return p
    def spine(p):
        p = profile(p)
        x,y,z = np.moveaxis(p, -1, 0)
        y -= np.clip((z-20)/116.,0.,1.)*np.clip((y-119.)/85.,0.,1.)*35.
        return p
    parts = [piece(s, o[0], 'metal', fit=profile, joint='FinHub'),
             piece(s, o[5], 'glass', fit=profile),
             piece(s, o[6], 'metal', keep=(3,4,5,6,10,11,12,13,14,15,19), fit=gear),
             piece(s, o[6], keep=(7,8), fit=profile, value=1.17),
             piece(s, collar, 'metal', fit=centre),
             piece(s, o[6], 'metal', keep=(9,), fit=crown, joint='CrownHub'),
             piece(s, o[8], keep=(5,7), fit=profile),
             piece(s, o[8], keep=(9,10), fit=spine),
             piece(s, o[8], keep=(6,), fit=shoulders, value=1.12),
             piece(s, o[8], keep=(2,12), fit=profile)]
    return dress(pose(parts, (0,18,-60), (-.0099,.00955,-.0094)))


def hind(s, o):
    albedo = sample(s, 0), .0036, .48
    obj = o[0]
    parts = [piece(s, obj, keep=(3,7,8,9,11,14,15,16,20,21,22,23,26,27,29,30), tex=albedo)]
    # Keep the upper lobes in the skin. Twin bubbles follow the refitted
    # cheek, rather than a rectangular selection across the donor's roof.
    def lowered(p):
        p[...,1] -= .53*np.clip((1.53 - p[...,1])/.54, 0, 1)
        return p
    parts += [piece(s, o[1], 'metal', omit=(0,1,14,15,22), joint='CrownHub'),
              piece(s, o[5], 'metal', keep=range(14), joint='FinHub')]
    parts += [piece(s, o[i], 'metal', tex=albedo, fit=lowered) for i in (2,3,7)]
    return pose(parts, (0,1.95,.62), (-1.32,1.33,-1.22))


def cobra(s, o):
    parts = [piece(s, o[0], 'glass'),
             piece(s, o[1], tex=(sample(s, 21), .006, .54)),
             piece(s, o[3], keep=(0,1)),
             piece(s, o[4]), piece(s, o[5], 'metal'),
             piece(s, o[6], 'metal', omit=(0,1,18,19), joint='FinHub'),
             piece(s, o[7], 'metal', omit=(0,1,40,43), joint='CrownHub'),
             piece(s, o[8], value=.89)]
    return pose(parts, (2.5,13.,0), (.122,.123,-.116), (2,1,0))


def build(name):
    constructor = dict(falcon=falcon, chengdu=chengdu, flanker=flanker, phantom=phantom,
                       apache=apache, storm=storm, hind=hind, cobra=cobra)[name]
    source = Source(name)
    return constructor(source, list(source.primitives()))
