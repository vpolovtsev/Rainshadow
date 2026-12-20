"""[FICTIONAL] Four art layouts for the tracked company. Visual dimensions only."""
from math import pi, tau, cos, sin

import numpy as np

from source import Original
import stations
import deck as fittings
from drape import roll, satchel
from workshop import tie
from foundry import (spin, unit, Body,
                     rgb, DULL, DARK, WEB, BOOT, LENS, AMBER, RED,
                     COAT, FIXED, CASTING, PRISM, RUBBER)
from steelparts import cable, grab, grille, lid, eye, skirt, ring


def abrams():
    # Calvin Parsons' posed mesh. Restore a straight exhibition pose, separate
    # the three movements and leave room for the moving track and suspension.
    from column import groups
    body = Body('20', 'bdac87')
    deck, upper, tube = body.hull, body.upper, body.tube
    c, art, cloth = body.coat, body.trim, body.cloth
    v = Original('parsons')
    names = [x.get('name', '').split('_')[0] for x in v.data['nodes'] if 'mesh' in x]
    assert len(names) == len(v.panels) == 245 and names[129] == 'maingun'
    for i, (p, name) in enumerate(zip(v.panels, names)):
        if (name.startswith(('trlink', 'track', 'rowheel')) or name == 's'
                or i in (1, 41, 90, 107, 161, 182, 201, 223, 235)):
            continue
        base = i in (75, 83, 91, 110, 122, 154, 202)
        artpiece = deck if base else upper
        pivot = np.array([.005, .244, .0214])
        if not base:
            r = spin('y', np.deg2rad(44.45))
            p.position = (p.position-pivot)@r.T+pivot
            p.normal = p.normal@r.T
        p.position = (p.position-[.005, .008, .060])*[6.15, 6.04, 6.08]
        if not base:
            p.position += [-.026, .092, .0]
        if i == 129:
            g, lo, hi = groups(p)
            # Preserve the shaped casting at the root and the original end.
            elevating = lo[:, 2] < -3.
            upper.donor(p.crop(~elevating[g]), c*.82)
            part = p.crop(elevating[g])
            x, y, z = part.position.T
            forward = np.maximum(0., -z-2.43)
            z -= .412*forward
            y += .033*forward
            tube.donor(part, c*.91)
            continue
        if i in (153, 156, 204):
            artpiece.donor(p, DULL*(.89+.31*sin(i)), CASTING)
        elif i in (8, 110):
            artpiece.donor(p, rgb('726b5c'), CASTING)
        elif i in (11, 45, 99, 237):
            artpiece.donor(p, c*.72, FIXED)
        else:
            artpiece.donor(p, c*(.956+.069*sin(3*i)))
    support = np.array([0., 1.456, -.243])
    ring(deck, support, 1.06, BOOT, .077)
    ring(upper, support+[0., .065, 0.], 1.17, c*.53, .062)

    # The empty strip along both flanks in this particular donor needs real
    # separation between the hung panels. The thin top loops cast their own shadows.
    for s in (-1, 1):
        skirt(body.panels, s, (1.843, .993), .682, -2.55, 2.99, 7, c, wide=.125)
        x = s*1.437
        deck.box((x, .992, -3.565), (.649, .437, .048), BOOT*.93, .011,
                 spin('x', -.314), RUBBER)
        deck.box((x, 1.208, -3.63), (.653, .042, .058), c, .009)
        for offset in (-.25, -.125, 0., .125, .25):
            deck.pin((x+offset, 1.205, -3.65), (x+offset, 1.205, -3.678), .013, DULL, 6)
        # Hooks, rubber, and brackets break the continuous bottom edge.
        pts = np.array([(x1, y, z) for x1, y, z in [
            (.90, 1.09, -3.64), (.90, .96, -3.77), (.88, .876, -3.79),
            (.824, .851, -3.79), (.764, .88, -3.79), (.744, .972, -3.764),
            (.744, 1.074, -3.622)]])
        cable(deck, pts*[s, 1, 1], .024, c*.62)
        deck.pin((s*.631, 1.088, -3.67), (s*.97, 1.088, -3.67), .033, DULL)
        for u in (-1, 1):
            pos = np.array([s*.864+.043*u, 1.188, -3.643])
            deck.pin(pos, pos-[0., 0., .014], .036, LENS if u < 0 else AMBER, 14, PRISM)
        # Recessed rear lamps, air inlets, cross bars and toolbox doors.
        pos = np.array([s*1.569, 1.516, 3.806])
        deck.pin(pos, pos+[.0, .0, .026], .076, RED, 18, PRISM)
        grille(deck, (s*.57, 1.664, 3.098), (.99, .696), c, 18)
        grille(deck, (s*.57, 1.664, 2.538), (.99, .301), c, 8)
        lid(deck, np.array([s*1.342, 1.663, 3.031]), (.409, .911), c*.873)
        for z in (2.64, 3.346):
            grab(deck, (s*1.017, 1.699, z), (.172, .0, .0), (.0, .051, .0), DULL)
        for i in range(4):
            grab(upper, (s*1.312, 2.211, .057+.328*i),
                 (.0, .0, .146), (.0, .083, .0), c*.7)
        # Two small, separately glazed sights and a row of lenses around the hatch.
        eye(upper, (.697+.216*(s > 0), 2.366, -.954), .151, .089, c)
        for i in range(4):
            a = s*(.416+.746*i)
            d = spin('y', a)
            pt = np.array([.45, 2.476, .347])+d@[0., 0., -.423]
            eye(upper, pt, .109, .06, c*.922, a, rgb('493337') if s*i == 1 else LENS)
    # Tall faceted viewing head to the left of the roof, separate from the
    # forward hatch. Colour the lens rather than baking a bright sky into it.
    base = np.array([-.738, 2.209, -1.006])
    for h0, h1, diameter, paint in ((-.005, .13, .255, c*.71), (.13, .166, .207, BOOT),
                                    (.166, .439, .21, c), (.439, .477, .22, c*.81)):
        upper.pin(base+[0., h0, 0.], base+[0., h1, 0.], diameter, paint, 22, COAT)
    eye(upper, base+[0., .307, -.217], .218, .139, c, pane=rgb('482f35'))
    for a in np.arange(10)*tau/10:
        p = base+[.228*cos(a), .126, .228*sin(a)]
        upper.pin(p, p+[0., .019, 0.], .015, DULL, 6)
    stations.crows(upper, c)
    # Stowed kit lies inside the open basket and hangs over the side rails.
    roll(art, cloth, (.0, 2.118, 2.354), 2.727, .174, rgb('766c50'))
    satchel(art, cloth, (.419, 2.358, 2.344), (.786, .322, .381), WEB, -.1, .067)
    satchel(art, cloth, (-.429, 2.373, 2.322), (.706, .327, .409), rgb('908059'), .064, -.084)
    art.luggage((1.085, 2.339, 2.319), (.428, .288, .346), rgb('6a664b'))
    for s, x in ((1, 1.748), (-1, -1.67)):
        for i, z in enumerate([.314, .967]):
            satchel(art, cloth, (x, 1.997+.032*i, z), (.572, .512-.043*i, .257),
                    rgb(('71694e', '807454', '625f4d')[(i+(s > 0)) % 3]), pi*.5, .044*s)
            grab(art, (x-s*.086, 2.158, z), (0., 0., .22), (s*.104, .083, 0.), WEB, .016)
    tie(art, cloth, -1.547, 2.234, 1.556, .163, .341, WEB)
    fittings.abrams(body)
    return body


def hatch(art, centre, radius, paint, turned=0., guard=0):
    p = np.array(centre)
    for a, b, r, tone, mode in ((-.037, .019, 1.037, BOOT, RUBBER),
                                 (.012, .062, 1., paint*.83, COAT),
                                 (.061, .085, .887, paint, COAT)):
        art.pin(p+[0., a, 0.], p+[0., b, 0.], r*radius, tone, 28, mode)
    rot = spin('y', turned)
    for side in (-1, 1):
        pt = p+rot@[side*.44*radius, .059, .755*radius]
        art.pin(pt, pt+rot@[side*.105, 0., 0.], .031, DULL)
    grab(art, p+rot@[0., .081, -.493*radius], rot@[.167, 0., 0.], (0., .066, 0.), DULL, .013)
    if guard:
        for a in np.linspace(-1.31, 1.31, guard):
            eye(art, p+spin('y', turned+a)@[0., .081, -radius-.037],
                .081, .042, paint, turned+a)


def whip(art, centre, h, paint, drift=.105):
    p = np.array(centre)
    art.pin(p-[0., .063, 0.], p+[0., .122, 0.], .055, paint)
    art.pin(p+[0., .122, 0.], p+[0., .236, 0.], .034, BOOT)
    cable(art, p+np.array([[.0, l*h, drift*l*l] for l in np.linspace(.088, 1., 9)]), .007, BOOT, 5)
    art.pin(p+[0., h-.061, drift], p+[0., h, drift], .011, paint, 8)


def jacket(art, pivot, length, stain, rise=.042, muzzle=False):
    # A continuous turned silhouette with sagging shroud rings and a dark
    # closed return at the end. Dimensionless offsets along the visible mesh.
    p = np.asarray(pivot)
    r = spin('x', rise) @ spin('y', pi*.5)
    style = [
        (-.04, .0, BOOT), (.0, .178, BOOT), (.065, .169, stain*.71), (.071, .126, stain),
        (.109, .121, stain), (.112, .126, stain*.62), (.12, .126, stain), (.125, .10, stain*.79),
        (.282, .096, stain), (.286, .102, stain*.78), (.299, .102, stain), (.3, .096, stain*.72),
        (.463, .091, stain), (.465, .123, stain*.58), (.484, .142, stain*.92), (.57, .142, stain),
        (.581, .094, stain*.77), (.596, .094, stain), (.599, .084, stain*.79),
        (.768, .083, stain), (.77, .089, stain*.69), (.775, .089, stain), (.779, .08, stain*.73),
        (.949, .078, stain*.93), (.951, .085, stain*.73), (.973, .085, stain), (.976, .078, stain*.58),
        (.994, .078, stain*.73), (1., .075, DULL), (1., .054, BOOT), (.962, .054, DARK),
        (.962, .0, DARK)]
    art.turned(p, [(length*u, rad, colour) for u, rad, colour in style], 28, r)
    if muzzle:
        for a in (.924, .962, 1.):
            art.box(p+r@[a*length, 0., 0.], (.082, .266, .29), stain*.76, .03, r)
        for sign in (-1, 1):
            art.box(p+r@[.962*length, sign*.104, 0.], (.076*length, .068, .27), stain, .014, r)
        art.pin(p+r@[.98*length, 0., 0.], p+r@[1.008*length, 0., 0.], .071, DARK, 20)
    else:
        art.box(p+r@[.967*length, .095, .0], (.159, .058, .079), stain*.77, .008, r)
        art.pin(p+r@[.949*length, .098, .0], p+r@[.954*length, .098, .0], .021, BOOT)


def tubes(art, point, sign, paint, count=5):
    # Cluster on the outside of the cheek, with visible rubber plugs.
    p = np.array(point)
    for j in range(count):
        t = j/(count-1)
        yaw = -sign*(.55+.97*t)
        r = spin('y', yaw)@spin('x', .63+.104*cos(j*1.53))
        v = p+[sign*(.055+.077*sin(pi*t)), .114*(j % 2), t*.473]
        art.pin(v-[sign*.124, .03, .0], v+r@[.0, .0, -.035], .055, DULL)
        for a, b, rad, shade, mode in ((-.053, .141, .044, paint*.76, COAT),
                                        (.132, .167, .05, paint*.92, COAT),
                                        (.167, .181, .036, BOOT, RUBBER)):
            art.pin(v+r@[.0, .0, -a], v+r@[.0, .0, -b], rad, shade, 12, mode)


def boxes(art, side, x, y, start, stop, n, h, w, paint, rake=0.):
    step = (stop-start)/n
    r = spin('z', side*rake)
    for i in range(n):
        p = np.array([side*x, y, start+(i+.5)*step])
        art.box(p, (w, h, step-.011), paint*(.912+.119*sin(i*2.36)), .023, r)
        art.box(p+r@[0., h*.481, 0.], (w+.019, .036, step-.008), paint, .017, r)
        for j in (-1, 1):
            q = p+r@[side*w*.5, h*.347, j*step*.308]
            art.box(q, (.042, .069, .046), paint*.7, .004, r)
            art.pin(q, q+r@[side*.032, 0., 0.], .009, DULL, 6)
        grab(art, p+r@[.0, h*.509, .0], (.0, .0, min(.202, step*.55)), (.0, .054, .0), DULL)


def star(art, point, normal, size):
    u, v = np.cross([.0, 1., .0], normal), np.array([.0, 1., .0])
    art.mode = FIXED
    for lift, radius, colour in ((.004, size, rgb('e3b84a')), (.007, size*.739, rgb('b93726'))):
        centre = point+normal*lift
        points = []
        for i in range(10):
            a = i*pi*.2
            points.append(centre+(u*sin(a)+v*cos(a))*radius*(.411 if i % 2 else 1.))
        for i, q in enumerate(points):
            art.face([centre, q, points[i-1]], colour)
    art.mode = COAT


def type99():
    from column import body as source_body, groups
    layout = Body('21', '787c45')
    deck, turret, barrel = layout.hull, layout.upper, layout.tube
    trim, fabric, c = layout.trim, layout.cloth, layout.coat
    # Retain only the Type 98 lower assembly, seals, deck and headlight shapes.
    ref = source_body('21')
    for i, p in enumerate(ref.panels[:24]):
        if i == 23:
            labels, lo, hi = groups(p)
            keep = (abs(((lo+hi)*.5)[:, 0]) < 1.804) | (lo[:, 1] > 1.)
            p = p.crop(keep[labels])
        deck.donor(p, c*(.683 if i < 6 else .906+.081*sin(i)))
    ring(deck, [.0, 1.307, -.017], 1.211, BOOT, .161)
    ring(turret, [.0, 1.441, -.017], 1.135, c*.641, .093)
    # A compact roof taper, a straight bustle and a sharply angled front.
    outline = np.array([[-.415, -1.407], [.415, -1.407], [1.218, -.972], [1.304, .029],
                        [1.229, 1.6], [.881, 2.075], [-.881, 2.075], [-1.229, 1.6],
                        [-1.304, .029], [-1.218, -.972]])
    turret.shell([(1.499, outline*[.863, .947]), (1.68, outline),
                  (2.114, outline*[.964, .97]), (2.218, outline*[.891, .897])], c*.93)
    for side in (-1, 1):
        # Each strip of the front is a separate stepped casting. Avoid a
        # pile of identical rectangles on the sloped shoulders of the shell.
        wing = np.array([[.312, -1.677], [1.395, -1.274], [1.437, -.59], [1.054, -.144], [.312, -.733]])
        for j in range(4):
            lo, hi = j*.25+.002, (j+1)*.25-.002
            def plate(shift):
                near, back = wing[[0, 4]], wing[[1, 2]]
                a, b = near+(back-near)*lo, near+(back-near)*hi
                return (np.array([a[0], b[0], b[1], a[1]])+[0., shift-.007*j])*[side, 1.]
            turret.shell([(1.591, plate(.156)), (1.739, plate(-.028)),
                          (1.94, plate(-.083)), (2.197, plate(.218))], c*(.967+.026*j))
        plate_side = np.array([[1.338, -1.272], [1.47, -1.212], [1.508, -.627],
                               [1.301, -.177], [1.107, -.519]])*[side, 1.]
        turret.shell([(1.597, plate_side), (2.05, plate_side), (2.2, plate_side*[.96, .88])], c)
        n = unit(np.array([side*.585, .0, -.038]))
        star(turret, np.array([1.494*side, 1.857, -.895]), n, .202)
        tubes(turret, [1.37*side, 1.784, -.528], side, c, 6)
        boxes(turret, side, 1.317, 1.895, .133, 1.783, 3, .633, .329, c)
        for z in (.37, 1.173, 1.56):
            grab(turret, (side*1.433, 1.91, z), (.0, .0, .208), (side*.093, .0, .0), DULL)
        # Long flaps with clipped lower corners, a small inspection slot
        # and a flexible curtain over the top of each run of track.
        for j in range(7):
            z = -2.968+.881*j
            d = .864
            x = side*1.911
            y = (.826 if j == 0 else .637) if j < 6 else .821
            points = np.array([[y+.089, z], [y, z+.151], [y, z+d-.129], [y+.073, z+d],
                               [1.132, z+d], [1.132, z]])
            if j == 0:
                points[0] = [1.111, z]
                points[1] = [y, z+.59]
            a = np.c_[np.full(6, x), points]
            b = a-[side*.053, 0., 0.]
            layout.panels.loft(a, b, c*.82)
            layout.panels.face(a[::-side], c*(.934+.046*sin(4*j)))
            layout.panels.face(b[::side], c*.52)
            if j in (1, 3, 4, 5):
                layout.panels.box((x+side*.002, .843, z+.487), (.015, .072, .089), DARK, .005, style=RUBBER)
            for dz in (.171, .704):
                layout.panels.box((x, 1.083, z+dz), (.04, .122, .059), c*.77)
                layout.panels.pin((x, 1.083, z+dz), (x+side*.041, 1.083, z+dz), .016, DULL, 6)
        boxes(deck, side, 1.582, 1.252, -2.491, 1.5, 6, .216, .61, c)
        x = side*1.539
        # Curved mudguard on the 99A sits above the older narrow nose.
        run = np.array([[.884, -3.196], [1.07, -3.158], [1.16, -3.122],
                        [1.221, -3.048], [1.248, -2.951], [1.266, -2.669],
                        [1.27, -2.447], [1.073, -2.391]])
        outer = np.c_[np.full(len(run), x+side*.364), run]
        inner = outer-[side*.73, 0., 0.]
        deck.loft(outer, inner, c)
        deck.face(outer[::side], c*.86)
        deck.face(inner[::-side], c*.741)
        deck.box((side*.89, 1.136, -2.681), (.266, .217, .267), c, .022)
        deck.box((side*.89, 1.123, -2.818), (.203, .164, .019), BOOT, style=RUBBER)
        deck.box((side*.89, 1.123, -2.834), (.171, .136, .015), LENS*1.62, style=PRISM)
        for j in range(3):
            p = np.array([side*(.119+.242*j), 1.061, -2.683])
            deck.box(p, (.236, .177, .896), c*(.86+.05*j), .012, spin('x', -.34))
        for dz in (-.196, .0, .196):
            cable(deck, np.array([[x+dz, 1.072, -3.159], [x+dz, 1.163, -3.126],
                                  [x+dz, 1.229, -3.053], [x+dz, 1.249, -2.951],
                                  [x+dz, 1.272, -2.644]]), .013, c*1.16)
        for k, colour in enumerate((LENS, AMBER)):
            pt = np.array([x+side*(.122+.093*k), 1.288, -2.735])
            deck.box(pt+[0., 0., .041], (.104, .098, .202), c)
            deck.pin(pt-[.0, .0, .048], pt-[.0, .0, .071], .035, colour, 14, PRISM)
        deck.box((x, .951, -3.163), (.707, .273, .053), c*.738, .018, spin('x', -.25))
        lid(deck, np.array([side*1.328, 1.449, 2.284]), (.381, .72), c)
        grille(deck, (side*.612, 1.466, 2.566), (.803, .887), c, 19)
        eye(turret, (side*.634, 2.303, -.666), .217, .093, c)
        hatch(turret, (side*.566, 2.208, .284), .301, c, side*.25, 4)
    # Roof fittings and thermal hood, with two offset heights and dark optics.
    turret.box((.652, 2.381, -.339), (.326, .39, .317), c, .049)
    turret.pin((.652, 2.51, -.339), (.652, 2.612, -.339), .182, BOOT, 20)
    turret.box((.652, 2.688, -.339), (.292, .234, .265), c, .031)
    eye(turret, (.65, 2.694, -.488), .171, .129, c)
    stations.commander(turret, c)
    whip(turret, (-.875, 2.202, 1.394), 1.179, c)
    grille(turret, (-.483, 2.219, 1.223), (.64, .664), c, 13)
    lid(turret, np.array([.494, 2.219, 1.198]), (.647, .687), c)
    turret.box((0., 1.86, -1.414), (.759, .497, .339), c*.73, .081)
    turret.pin((0., 1.83, -1.434), (0., 1.83, -1.627), .217, BOOT, 32)
    jacket(barrel, (0., 1.831, -1.616), 4.67, c, rise=.062)
    # Tie the folded cover against a real, short rack on the bustle.
    trim.case((.0, 1.791, 2.054), (1.845, .083, .443), c*.716)
    for x in (-.926, -.49, .0, .49, .926):
        trim.rod((x, 1.752, 2.255), (x, 2.163, 2.255), .018, c)
    for y in (1.921, 2.128):
        trim.rod((-.948, y, 2.256), (.948, y, 2.256), .014, c)
    roll(trim, fabric, (.0, 1.993, 2.124), 1.752, .151, rgb('555c3d'))
    satchel(trim, fabric, (.392, 2.236, 1.981), (.697, .276, .406), rgb('61664b'), .183)
    fittings.type99(layout)
    return layout


def t90():
    from column import body as source_body, groups
    layout = Body('22', '62684f')
    deck, upper = layout.hull, layout.upper
    c, art, fabric = layout.coat, layout.trim, layout.cloth
    source = source_body('22')
    # Separate complete welded islands. Do not guillotine at the visible ring.
    # Confirm the rear crosspiece before replacing it. Cap tessellation
    # can change without moving the log or either retaining strap.
    timber = [p for p in source.panels if p.material == 3 and
              np.allclose(p.position.min(0), [-1.663, .524, 3.344], atol=.002) and
              np.allclose(p.position.max(0), [1.578, .791, 3.61], atol=.002)]
    assert len(timber) == 1
    for p in source.panels:
        if p is timber[0]:
            continue
        g, lo, hi = groups(p)
        x, y, z = ((lo+hi)*.5).T
        barrel = (abs(x) < .20) & (lo[:, 2] < -1.56) & (hi[:, 1] > 1.39) & (lo[:, 1] < 1.72)
        turn = (hi[:, 1] > 1.37) & (abs(x) < 1.702) & (z < 2.135) & (z > -1.83)
        turn &= ~barrel
        mat = p.material
        tint = c*(.942+.104*cos(mat*1.974))
        mode = COAT
        if mat in (1, 5, 15, 16, 19, 22):
            tint, mode = DULL*.616, CASTING
        elif mat in (6, 8, 18):
            tint, mode = LENS, PRISM
        elif mat in (13, 17, 20):
            tint, mode = RED*.65, FIXED
        elif mat == 14:
            tint, mode = WEB*.746, FIXED
        for test, target in ((barrel, layout.tube), (turn, upper), (~(turn|barrel), deck)):
            if not test.any():
                continue
            piece = p.crop(test[g])
            if target is not deck:
                piece.position[:, 1] += .074
            target.donor(piece, tint, mode)
    ring(deck, [.0, 1.246, .20], 1.082, BOOT, .105)
    # The two circular apertures are dark glass with a pale turned rim.
    for side in (-1, 1):
        centre = np.array([.797*side, 1.717, -1.456])
        upper.pin(centre+[.0, .0, .012], centre-[.0, .0, .017], .109, DULL, 26)
        upper.pin(centre, centre-[.0, .0, .022], .097, rgb('342829'), 26, PRISM)
        upper.pin(centre-[.0, .0, .02], centre-[.0, .0, .024], .089, BOOT, 26, PRISM)
        # Replaceable side overlays live outside the welded skirt. The
        # brackets and the fixed valance remain visible after they tear off.
        skirt(layout.panels, side, (1.808, .882), .419, -.442, 2.84, 4, c, wide=.062, strip=True)
        for z in (.583, .797, 1.014):
            grab(upper, (side*1.214, 1.875, z), (0., .0, .113), (side*.046, .061, 0.), c)
        cable(deck, [(1.486*side, 1.281, z) for z in (-1.88, -.653, .62, 1.243)]
              +[(side*1.486, 1.302, 1.51), (side*1.37, 1.312, 1.719),
                (side*1.217, 1.369, 1.836)], .014, DULL)
        for z in (-1.34, -.545, .785, 1.146):
            deck.box((1.486*side, 1.285, z), (.107, .061, .049), c)
    # Retain the rear cylinders. Lash extra soft baggage to the outer lockers.
    satchel(art, fabric, (-1.281, 1.997, .799), (.823, .329, .324), WEB, pi*.48, -.091)
    satchel(art, fabric, (.93, 2.015, 1.127), (.596, .315, .381), rgb('655d42'), .236, .047)
    roll(art, fabric, (.014, 2.133, 1.712), 1.301, .149, rgb('75684a'))
    for x in (-.416, .421):
        art.case((x, 2.01, 1.688), (.053, .131, .395), DULL, .009)
    tie(art, fabric, -1.469, 1.824, .542, .149, .321, rgb('8c7e5e'))
    fittings.log(deck)
    return layout


def karrar():
    from column import body as source_body, groups
    layout = Body('23', 'af8a5c')
    deck, upper, tube, c = layout.hull, layout.upper, layout.tube, layout.coat
    trim, cloth = layout.trim, layout.cloth
    for p in source_body('23').panels:
        g, lo, hi = groups(p)
        # Keep the hull and rear grille. Drop the former domed roof and canvas.
        deck.donor(p.crop(hi[g, 1] < 1.485), c*.87)
    ring(deck, [.0, 1.341, .037], 1.126, DULL, .139)
    ring(upper, [.0, 1.472, .037], 1.213, c*.53, .074)
    hull = np.array([[-.35, -1.302], [.35, -1.302], [1.163, -.745], [1.302, .179],
                     [1.224, 1.292], [.821, 1.718], [-.821, 1.718],
                     [-1.224, 1.292], [-1.302, .179], [-1.163, -.745]])
    upper.shell([(1.507, hull*[.91, 1.04]), (1.692, hull), (2.042, hull*[.947, .968]),
                 (2.132, hull*[.886, .91])], c)
    # Close-pitched stepped rectangles across the curved glacis under the lights.
    for i in range(-7, 8):
        for j in range(4):
            if abs(i) > 4 and j in (1, 2):
                continue
            z = -2.929+.272*j
            y = .921+.087*j+.016*sin(i*.541)
            r = spin('x', -.317)
            deck.box((i*.136, y, z), (.132, .172, .277), c*(.951+.061*sin(j+i*2.23)), .009, r)
            if j == 0:
                deck.pin([i*.136, y-.053, z-.137], [i*.136, y-.057, z-.169], .011, DULL, 7)
    for s in (-1, 1):
        # Paired recessed lamp blocks and round reflectors in each housing.
        x = s*.822
        deck.box((x, 1.111, -2.602), (.34, .21, .259), c*.774, .024)
        deck.box((x, 1.111, -2.741), (.298, .159, .031), BOOT, style=RUBBER)
        for j in range(4):
            for h in (-1, 1):
                q = np.array([x+.069*(j-1.5), 1.111+h*.031, -2.746])
                deck.pin(q, q-[0., 0., .021], .026, LENS*1.51, 12, PRISM)
        grab(deck, (x, 1.195, -2.617), (.298, .0, .0), (.0, .091, .0), c*.67, .015)
        skirt(layout.panels, s, (1.817, .996), .713, -2.627, 1.913, 7, c, wide=.126, strip=True)
        for j in range(7):
            z = -2.301+.649*j
            layout.panels.box((s*1.881, .941, z), (.013, .014, .632), DULL, .003)
            for dz in (-.192, .192):
                layout.panels.box((s*1.892, 1.327, z+dz), (.047, .074, .029), DULL)
        # The last two spans are open. The thin bars need actual gaps from above.
        for x in (1.789, 1.901):
            for i in range(9):
                y = .765+i*.081
                deck.box((s*x, y, 2.477), (.046, .023, 1.182), c*.84, .004)
        for z in (1.959, 2.43, 2.996):
            deck.box((s*1.838, 1.089, z), (.141, .698, .045), c*.811, .006)
        for i in range(4):
            lid(deck, np.array([1.348*s, 1.449, 1.9+i*.32]), (.456, .282), c, clips=1)
        # The cheek is a run of short wedge-shaped shells fanning out
        # toward the return. Staggering the lips keeps the joints legible.
        guide = np.array([[.205, -1.682], [.417, -1.626], [.617, -1.566], [.806, -1.494],
                          [.989, -1.39], [1.153, -1.251], [1.298, -1.075], [1.433, -.847],
                          [1.528, -.592], [1.54, -.323]])*[s, 1.]
        for i, (a, b) in enumerate(zip(guide, guide[1:])):
            u = a*.983+b*.017
            v = b*.983+a*.017
            def layer(k):
                return np.array([u*k, v*k, v*.671, u*.671])
            upper.shell([(1.549, layer(.893)), (1.742, layer(1.038)),
                         (1.812, layer(1.022)), (2.092, layer(.813))], c*(.983+.072*cos(i*2.291)))
            loc = (u+v)*.46
            pt = np.array([loc[0], 1.939, loc[1]])
            upper.pin(pt, pt+[.0, .038, .0], .014, c*.51, 6)
        boxes(upper, s, 1.38, 1.792, -.304, 1.398, 4, .461, .373, c)
        tubes(upper, [1.312*s, 2.046, -.189], s, c, 5)
        hatch(upper, (s*.55, 2.125, .316), .315, c, s*.4, 4)
        for dz in (-.012, .395, .852, 1.302):
            grab(upper, (s*1.437, 2.018, dz), (.0, .0, .136), (.0, .057, .0), WEB)
        # Rear rail basket and rods supporting the grating.
        for i in range(7):
            q = np.array([s*1.093, 1.642+i*.073, 1.649])
            trim.case(q, (.036, .021, 1.115), c*.81, .006)
        trim.rod((s*1.094, 1.592, 2.186), (s*1.094, 2.111, 2.186), .021, DULL)
    for y in np.linspace(1.644, 2.084, 7):
        trim.case((.0, y, 2.197), (2.231, .028, .034), c*.84, .007)
    for x in np.linspace(-1.08, 1.08, 7):
        trim.rod((x, 1.617, 2.166), (x, 1.596, 1.249), .023, DULL)
        trim.rod((x, 1.617, 2.166), (x, 2.082, 2.166), .019, DULL)
    roll(trim, cloth, (-.03, 1.911, 1.942), 1.908, .221, rgb('826747'))
    satchel(trim, cloth, (.567, 2.157, 1.594), (.613, .287, .417), WEB, .196, -.137)
    trim.luggage((-.513, 2.13, 1.525), (.688, .269, .389), c*.661)
    # Distinct raised rectangular station and offset optical sockets.
    pt = np.array([.672, 2.106, -.251])
    upper.pin(pt, pt+[.0, .203, .0], .203, c, 24, COAT)
    upper.pin(pt+[.0, .161, .0], pt+[.0, .249, .0], .191, BOOT, 24, RUBBER)
    upper.box(pt+[.0, .349, .0], (.434, .289, .426), c, .041)
    stations.karrar(upper, c, pt)
    eye(upper, (-.506, 2.176, -.752), .142, .139, c)
    whip(upper, (-.952, 2.087, 1.229), 1.883, c)
    upper.box((.0, 1.757, -1.366), (.471, .506, .643), c*.82, .089)
    upper.pin((.0, 1.774, -1.666), (.0, 1.774, -1.749), .216, DULL, 28)
    jacket(tube, (.0, 1.774, -1.741), 4.564, c, .042)
    fittings.karrar(layout)
    return layout


TANKS = {'20': abrams, '21': type99, '22': t90, '23': karrar}
