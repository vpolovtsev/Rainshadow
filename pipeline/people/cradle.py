"""[FICTIONAL] An opposed thumb and four supporting fingers on a lifted board.
Fit in the board's local frame, in mm. The finished shape is stored in the rig.
"""
import numpy as np

# Position of the two wrists in board space, paired with Joinery.gd.
WRISTS = [(-213., 58., 127.), (219., 58., 127.)]
TURNS = [(.357366, .422332, .637681, .535992),
         (.359773, -.427654, -.634711, .533682)]


def ease(a, b, x):
    t = np.clip((x - a) / (b - a), 0., 1.)
    return t * t * (3. - 2. * t)


def cradle(rest, cut, wrist, side):
    fan, length, pad = cut.T
    thumb = ease(26., 77., fan + .48 * pad) * (1. - ease(86., 131., length))
    # The hand rolls under the lower, near corner. Distal pads flatten
    # against the underside. The edge of the glove keeps its thickness.
    arc = np.clip((length - 93.) * .046, 0., np.pi * .5)
    run = np.maximum(length - (93. + np.pi * .5 / .046), 0.)
    distal = ease(97., 143., length)
    lining = np.interp(fan, [-78., -64., -47., -35., -12., 0., 28., 47., 60.],
                       [14., 13., 9., 7., 8., 9., 9., 12., 11.])
    palm = np.interp(length, [20., 55., 76., 98., 127.],
                     [32., 26., 20., 15., 11.])
    radius = 1.3 + .85 * ((1. - distal) * palm + distal * lining - pad)
    radius = np.maximum(.9, radius)
    x = side * .829 * fan + wrist[0]
    y = np.maximum(-32.5, 58. - length * .973) - np.sin(arc) * radius
    z = 61. + np.cos(arc) * radius + 42. * (1. - ease(-19., 66., length)) - run * .856
    fingers = np.column_stack([x, y, z])

    # The thumb runs along the upper surface. Keep the web out of the
    # solid corner even where the original thumb joins the index finger.
    a = fan - 91.
    b = length - 94.
    c = pad - 45.
    tx = wrist[0] + side * (49. + .245 * a + .347 * b - .901 * c)
    ty = 48.2 + .795 * a - .685 * b
    tz = 27. - .50 * a - .68 * b - .4 * c
    end = np.column_stack([tx, ty, tz])
    form = fingers + (end - fingers) * thumb[:, None]
    mix = ease(5., 62., length + 15. * thumb)
    posed = rest + (form - rest) * mix[:, None]
    posed[:, 1] += ease(108., 153., length) * (1. - thumb) * .58
    y, z = posed[:, 1], posed[:, 2]
    web = mix * ease(10., 29., y) * ease(37., 56., z)
    y += web * 4.7
    z += web * 7.3
    contact = np.maximum(np.abs(y) - 32.5, z - 61.)
    guard = np.maximum(.0, .32 + 2.6 * web - contact)
    high = (np.abs(y) - 32.5) > (z - 61.)
    y[high] += np.sign(y[high]) * guard[high]
    z[~high] += guard[~high]
    return posed
