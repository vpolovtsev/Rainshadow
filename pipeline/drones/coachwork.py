# [FICTIONAL] Rendered vehicle fittings, shape and finish are game art.
"""Painted skirts, nose inlays and padded covers, fitted in the same space as the lofts."""
import numpy as np

from studio import WHITE, RIGHT, fair_sections
from details import CAST, TRIM, PAINT, INK, RUBBER, STEEL, CERAMIC, SIDES, fastener, seam


# Accent on the rolled edge, colour of the dark polished insert and shoulder cut.
FINISH = (('e9bb63', '293b43', .75), ('e6d9c3', '4a2823', .63),
          ('c7c897', '26372f', .92), ('354e45', '49361f', .81))


def hood(b, f, sections, power, steps, end=None):
    """An uninterrupted convex cowl. Derive the surrounding bead, brow and cast
    catches from its cross sections, so even the very small shells get real reveals.
    """
    rows = fair_sections(sections)
    b.loft((0, 0, 0), rows, WHITE, f, power, steps, cap=end)
    z, width, height, level = rows.T
    t = (z-z[0])/(z[-1]-z[0])
    accent, shade, extent = FINISH[f]
    scale = max(width)*.033

    def on_skin(distance, angle, proud):
        station = np.interp(distance, t, z)
        c, s = np.cos(angle), np.sin(angle)
        x = (np.interp(distance, t, width)+proud)*np.sign(s)*abs(s)**power
        y = (np.interp(distance, t, height)+proud)*np.sign(c)*abs(c)**power
        return np.stack([x, y+np.interp(distance, t, level), station], axis=-1)

    # Tapered, black-backed brow. Roll the lip into the lower shell rather than
    # ending a flat transfer in the middle of a continuous reflection.
    x = np.linspace(-1., 1., 19)
    band = np.array([0., .035, .13, .31, .7, .88, .97, 1.])[:, None]
    sweep = (.092, .155, .041, .121)[f]
    start = .023+sweep*x*x
    span = (.152, .109, .169, .136)[f]*(1.-.6*x*x)
    along = start+span*band
    theta = x[None, :]*(extent+.101*band)
    raised = scale*np.array([.28, .78, 1.36, 1.9, 1.91, 1.31, .85, .31])[:, None]
    panel = on_skin(along, theta, raised)
    across = np.gradient(panel, axis=1)
    normal = np.cross(np.gradient(panel, axis=0), across)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    uv = np.stack(np.meshgrid((x+1.)*.5, band.ravel()), axis=-1)
    a = (np.arange(len(x)-1)+len(x)*np.arange(len(band)-1)[:, None]).ravel()
    ix = np.vstack([np.stack([a, a+len(x), a+1], 1), np.stack([a+1, a+len(x), a+len(x)+1], 1)])
    b.add(panel, normal, uv, (shade, 11), ix)
    border = np.vstack([panel[-1, ::-1], panel[-2:0:-1, 0], panel[0], panel[1:-1, -1], panel[-1, -1]])
    b.tube(border, scale*.87, RUBBER, 10, 6)
    b.tube(panel[-1]+(0, scale*.48, 0), scale*.72, accent, 8, 6)
    b.tube(panel[1, 2:-2], scale*.37, STEEL, 11, 6)

    for s in SIDES:
        follow = np.linspace(.054, .945, 22)
        arc = s*(1.49-.23*np.sin(np.pi*follow)+.043*f)
        edge = on_skin(follow, arc, scale*.29)
        b.tube(edge, scale, INK, 10, 6)
        b.tube(on_skin(follow[2:-3], arc[2:-3]-.091*s, scale*.54), scale*.84, accent, 8, 6)
        lug = on_skin((.42, .49, .37, .55)[f], 1.22*s, scale*.29)
        b.pad(lug, (scale*12., scale*6., scale*1.95), CAST, 11, RIGHT, (INK, 8), steps=12)
        fastener(b, lug+(s*scale, 0, 0), scale*2.1, (s, 0, 0))
        # The dark slashes are narrow slots with an exposed lighter rolled edge.
        for i in range(3+f%2):
            v = .67+i*.039
            curve = on_skin(np.linspace(v, v+.038, 5), np.linspace(.53*s, .94*s, 5), scale*.19)
            b.tube(curve, scale*1.08, INK, 10, 6)
            b.tube(curve+[0, scale*.76, scale], scale*.47, TRIM[f], 8, 6)


def wrap(b, f, center, width, height, length):
    """Lighter end binding, laced reverse and offset stitched label on the soft carriers."""
    x, y, z = center
    scale = width/78.
    for s in SIDES:
        edge = z+s*length*.487
        b.pad((x, y, edge), (width*.89, height*.87, scale*6.2), PAINT[f], 15, power=.47)
        b.pad((x, y, edge+s*scale*2.7), (width*.75, height*.7, scale*3.7), CAST, 10,
              cap=(WHITE, 14), power=.57)
    tag = (x-width*.103, y+height*.5+scale*.52, z-length*.031)
    b.pad(tag, (width*.49, 2.*scale, length*.22), CERAMIC, 15, steps=12)
    for i in range(3):
        origin = np.array(tag)+(-width*.161, scale*1.25, (i-1)*length*.047)
        seam(b, origin, origin+(width*(.315-.053*i), 0, 0), scale*1.23, TRIM[f] if i == 0 else INK)
    for s in SIDES:
        at = x+s*width*.486
        cord = [(at, y+.23*height, z+length*t) for t in (-.437, -.341, -.151, .159, .378, .445)]
        b.tube(cord, scale*1.65, FINISH[f][0], 15)
        b.pad((at, y, z), (scale*4., height*.39, length*.155), RUBBER, 10, steps=12)
        seam(b, (at+s*scale*2., y, z-length*.051), (at+s*scale*2., y, z+length*.051),
             scale*1.73, STEEL, 11)


def cuffs(b, f, s, rows):
    """Two-tone repair films rolled over the actual taper of each wing."""
    profile = np.array(rows, float)
    hue = FINISH[f][0]
    for fraction, width, color in ((.262, 15, hue), (.295, 6., INK),
                                   ((.78, .658, .69, .758)[f], 19., PAINT[f])):
        x = fraction*profile[-1, 0]
        samples = np.array([x, x+2., x+width-2., x+width])
        lip = np.column_stack([np.interp(samples, profile[:, 0], values) for values in profile.T])
        lip[:, 1:3] += np.array([.53, 1.53, 1.53, .53])[:, None]
        b.loft((0, 0, 0), lip, color, 8, .98, 32, RIGHT, wing=True, mirror=s < 0, open_ends=True)
