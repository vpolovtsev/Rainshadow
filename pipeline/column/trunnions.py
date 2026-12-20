"""[FICTIONAL] Moving exhibit meshes. These are artistic profiles in local
space, adjusted for legibility, hull clearance and camera framing.
"""
from math import pi, sin, cos

from manifold3d import Manifold, CrossSection
import numpy as np

from foundry import (DULL, BOOT, DARK, PIN, WEB, CASTING, COAT, FIXED, RUBBER,
                     spin, unit, rgb)
from source import Panel
from steelparts import cable, grab

# Ring, hinge position, length in the painted pose, slope, rest foot.
# Kept in one place to reproduce the pivot check in tests/traverse.gd.
POSES = {
    '30': (1.08, 2.298, -.682, 5.594, .025, 1.426, -2.733),
    '31': (.991, 2.184, -.793, 7.259, .033, 1.419, -2.854),
    '32': (.526, 2.106, -1.149, 6.736, .015, 1.228, -2.842),
    '33': (1.308, 2.189, -.592, 5.506, .029, 1.409, -2.834),
}


def solid(art, form, origin, pose, paint, mode=COAT, inside=False):
    # A true hole still shows the sky in a glancing view or a shadow.
    assert form.volume() > 1.e-9 and form.num_tri() > 4
    mesh = form.calculate_normals(38.).to_mesh()
    v = mesh.vert_properties
    xyz = v[:, :3]
    normals = v[:, 3:6]
    ok = np.linalg.norm(normals, axis=1) > .87
    if not ok.all():
        keep = np.vstack((np.zeros((1, 3)), normals[ok]))
        assert len(keep)>1
        from scipy.spatial import cKDTree
        normals = normals.copy()
        normals[~ok] = keep[1+cKDTree(xyz[ok]).query(xyz[~ok])[1]]
    if inside:
        wall = np.sum(normals[:, :2]*xyz[:, :2], axis=1)
        shade = np.where(wall < -.025, .241, .921)
        shade *= .914+.086*np.cos(xyz[:, 2]*43.5)
        paint = np.outer(shade, paint)
    n = unit(normals@pose.T)
    coords = xyz@pose.T+origin
    tri = np.asarray(mesh.tri_verts, dtype='i')
    art.donor(Panel(coords, n, xyz[:, :2].copy(), tri, 0), paint, mode)


def eyelet(art, pt, direction, r, paint):
    orientation = spin('y', direction)
    boss = Manifold.cylinder(.036, r, quality=20, center=True)
    bore = Manifold.cylinder(.086, r*.544, quality=20, center=True)
    solid(art, boss-bore, pt, orientation, paint, CASTING)
    art.box(pt+orientation@[.0, -r*.857, .0], (1.8*r, .772*r, .042), paint, .005, orientation)


def hood(art, tag, p, angles, c):
    # The photographs show an open silhouette through the flared tip.
    # The western and Iranian vehicles have a two-window casting, the
    # remaining pair have a longer stack of shorter shaded openings.
    length = {'30': .643, '31': .676, '32': .664, '33': .637}[tag]
    western = tag in ('30', '33')
    outline = ([(0., .086), (.093, .099), (.151, .128), (.312, .161),
                (.504, .171), (.591, .163), (.634, .154), (.643, .141)] if western else
               [(0., .101), (.03, .126), (.092, .135), (.171, .163), (.574, .163),
                (.612, .158), (.638, .151), (.664, .139)])
    contour = np.array([(r, d*length/outline[-1][0]) for d, r in outline]
                       +[(.079, length), (.071, length-.013), (.071, .0)])
    shell = CrossSection([contour]).revolve(40)
    if western:
        opening = np.array([[-.064,.136], [-.045,.098], [.045,.098], [.064,.136],
                            [.109,.286], [.098,.317], [-.098,.317], [-.109,.286]])
        if tag=='30':
            opening[2:4,1] += .017
            opening[4:6,1] -= .013
        first = CrossSection([opening]).offset(.009, quality=16).extrude(.63)
        shell -= first.rotate((90.,0.,90.)).translate((-.315,.0,.0))
        width = .178 if tag=='30' else .202
        slot = CrossSection.square((width,.18),center=True).offset(.018,quality=16)
        shell -= slot.extrude(.63).rotate((90.,0.,90.)).translate((-.315,.0,.465))
    else:
        for j in range(3):
            a = .068 if tag=='31' else .091
            cut = CrossSection.square((.103 if tag=='31' else .132, a), center=True).offset(.038 if tag=='31' else .027, quality=20)
            shell -= cut.extrude(.61).rotate((90., 0., 90.)).translate((-.305, .0, .184+j*.177))
    # Manifold revolves along +Z. Our local camera looks down -Z.
    basis = angles@spin('y',pi)
    solid(art, shell, p-basis@[0.,0.,length], basis, c, CASTING, True)
    art.pin(p-basis@[0.,0.,length+.129], p-basis@[0.,0.,length-.007], .073, DARK, 28)
    return length


def slide(layout):
    tag = layout.key
    _, y, z, size, angle, _, _ = POSES[tag]
    art, c = layout.tube, layout.coat
    p = np.array([.0, y, z])
    r = spin('x', angle)
    ink = rgb('454137')
    tip = p+r@[.0,.0,-size]
    western = tag in ('30','33')
    hood_len = hood(art, tag, tip, r, c*.583 if western else ink)
    stop = size-hood_len
    # Distinct interrupted bands of paint and raised lips catch the sun.
    at = {'30': .534, '31': .418, '32': .581, '33': .506}[tag]*stop
    tint = c*.94
    metal = c*.69 if western else rgb('54524a')
    rings = [
        (-.125, .0, BOOT), (-.124,.127, BOOT), (.886,.127, PIN),
        (.926,.136,metal), (1.131,.136,c*.577), (1.139,.143,metal),
        (1.183,.143,tint), (1.219,.131,c*.731),
        (at-.019,.113,c), (at-.018,.124,BOOT), (at+.021,.143,c*.616),
        (at+.04,.157,tint), (at+.13,.157,tint), (at+.142,.161,metal),
        (at+.166,.161,c), (at+.171,.156,metal),
        (at+.895,.152,c), (at+.918,.159,metal), (at+.961,.159,c*.836),
        (at+.973,.139,c*.757), (at+1.014,.113,tint), (at+1.049,.098,metal),
        (stop-.468,.089,c), (stop-.46,.096,c*.72), (stop-.423,.096,tint),
        (stop-.401,.089,c*.71), (stop-.153,.089,c*.934),
        (stop-.124,.107,metal), (stop-.088,.107,metal),
        (stop-.087,.099,ink), (stop-.026,.099,metal), (stop+.008,.107,metal)]
    assert all(b[0] >= a[0] for a,b in zip(rings, rings[1:]))
    art.turned(p, rings, 32, r@spin('y',pi*.5))
    if not western:
        # Narrow raised clips release moving glints on the dark collar.
        for j in range(8):
            u = r@spin('z', pi*.25*j)
            a = p+u@[0., .129, -1.062]
            art.box(a, (.041,.035,.12), metal, .006, u, CASTING)
            art.pin(a, a+u@[0.,.031,.0], .012, PIN, 6)

def cradle(layout):
    """Pitch with the gun. Hold the cast housing steady through recoil."""
    tag = layout.key
    _, y, z, _, angle, _, _ = POSES[tag]
    c, carrier, turret = layout.coat, layout.carrier, layout.upper
    pt = np.array([.0, y, z])
    basis = spin('x', angle)
    western = tag in ('30','33')
    # The hinge is visible from either side of the scalloped cheek.
    for s in (-1,1):
        a = pt+[s*.287,.0,.043]
        b = np.array([s,.0,.0])
        turret.box(a+[s*.038,.0,.14], (.197,.631,.537), c*.831, .064)
        turret.pin(a, a+b*.128, .265, c*.977, 28, COAT)
        turret.pin(a+b*.127, a+b*.147, .174, BOOT, 24)
        turret.pin(a+b*.138, a+b*.157, .151, c*.82, 24, COAT)
        for t in np.linspace(0., 2.*pi, 11)[:-1]:
            origin = a+b*.152+[0., .108*cos(t), .108*sin(t)]
            turret.pin(origin,origin+b*.023,.017,DULL,6)
        # Thin strips of rubber around the outer edges.
        carrier.pin(pt,pt+[s*.274,.0,.0],.324,BOOT,36,RUBBER)
        carrier.pin(pt+[s*.17,.0,.0],pt+[s*.232,.0,.0],.336,c*.87,32,COAT)

    plate = c*.885 if western else c*.597
    cap = .678 if western else .891
    carrier.turned(pt, [
        (-.093,.253,BOOT), (.247,.281,plate), (.304,.244,c),
        (.314,.253,DULL), (.365,.252,c*.843), (.367,.211,plate),
        (cap-.139,.184,c), (cap-.13,.195,plate), (cap-.116,.193,plate),
        (cap-.102,.171,DULL), (cap-.051,.177,plate), (cap-.033,.183,c*.714),
        (cap,.181,plate), (cap+.014,.157,BOOT), (cap+.011,.129,DARK)
    ], 32, basis@spin('y',pi*.5))
    for j in range(12):
        m = basis@spin('z', j*pi/6)
        v = pt+m@[.0,.226,-.361]
        carrier.pin(v,v+m@[0.,.0,-.021],.016,DULL,6)
    if western:
        for j in range(7):
            t = j/7.
            # Strained folds around the moving collar.
            d = .376+t*.149
            carrier.turned(pt, [(d,.21-t*.013,BOOT), (d+.011, .221-t*.013,WEB),
                                (d+.021,.209-t*.013,BOOT)],
                           24, basis@spin('y', pi*.5))
        grab(carrier, pt+basis@[.0,.21,-.148], (.192,.0,.0), (.0,.105,.0), c*.846)
    else:
        # Two heavy side braces with separate end caps and foot bolts.
        for s in (-1.,1.):
            b = pt+basis@[s*.215,.079,.0]
            carrier.pin(b, b+basis@[0.,.0,-.954], .076, plate, 18, COAT)
            carrier.pin(b+basis@[0.,.0,-.895],b+basis@[0.,.0,-.971], .089, DULL, 16)
            carrier.pin(b+basis@[0.,.0,-.951],b+basis@[0.,.0,-.982], .064, plate, 18)
            for d in (.421,.763):
                carrier.box(pt+basis@[s*.181,.0,-d],(.102,.343,.067),plate,.018,basis)
                a = pt+basis@[s*.238,-.038,-d]
                carrier.pin(a,a+[s*.021,.0,.0],.014,PIN,6)


def support(layout):
    # Fold the rest around a hull attachment, separate from the turntable.
    tag = layout.key
    _, y, z, _, angle, h, foot = POSES[tag]
    rest, art, c = layout.rest, layout.hull, layout.coat
    mid = np.array([.0,h,foot])
    tall = y-h+(z-foot)*sin(angle)
    height = tall-.145
    spread = {'30': .248, '31': .164, '32': .71, '33': .267}[tag]
    msta = tag=='32'
    plate = c if tag!='32' else c*.73
    for s in (-1.,1.):
        x = s*spread
        a = mid+[x,.0,.0]
        end = mid+[s*.132,height,.0]
        # Brackets stay on the front slope as the yoke swings.
        art.box(a+[.0,-.088,.0], (.184,.227,.253), plate, .032, spin('x',-.18))
        for side in (-1,1):
            g = a+[side*.079,.0,.0]
            art.box(g,(.036,.192,.172),plate*.86,.012)
            art.pin(g+[.0,.0,.0],g+[side*.049,.0,.0],.051,BOOT,16)
            art.pin(g+[side*.041,.0,.0],g+[side*.06,.0,.0],.032,plate,12)
        theta = np.arctan2(x-end[0], height)
        r = spin('z',theta)
        length = np.linalg.norm(end-a)
        beam = (a+end)*.5
        if msta:
            rest.box(beam, (.162,length+.052,.078), plate, .014, r)
            for u in (-1.,1.):
                rest.box(beam+r@[u*.068,.0,.0],(.022,length+.047,.131),plate,.007,r)
            for t in (-.36,.35):
                origin = beam+r@[.0,length*t,-.034]
                rest.pin(origin, origin+[.0,.0,-.024],.018,PIN,6)
        else:
            rest.pin(a,end,.054,plate,16,COAT)
            rest.pin(a,a*.357+end*.643,.064,plate*.9,16,COAT)
            for t in (.119,.574):
                b = a*(1.-t)+end*t
                rest.pin(b-r@[0.,.015,.0],b+r@[0.,.015,.0],.072,DULL,16)
        rest.pin(a+[-.091,.0,.0],a+[.091,.0,.0],.063,plate,16)
        rest.box(end+[s*.038,.028,.0],(.069,.189,.129),plate,.021)
        rest.pin(end+[.0,.06,.0],end+[s*.088,.06,.0],.033,DULL)
        if msta:
            art.box(a+[.0,-.096,-.106], (.236,.082,.164), plate, .026)
        else:
            cable(rest, [a+[.0,.051,.0], a+[s*.082,.157,.0],
                    beam+[s*.118,.0,.013], end+[s*.116,-.109,.0], end],.013,BOOT)
    top = mid+[.0,height,.0]
    rest.box(top,(.434,.101,.167),plate,.032)
    rest.box(top+[.0,.041,.0],(.246,.029,.129),BOOT,.009,style=RUBBER)
    if not msta:
        rest.box(mid+[.0,.247,.0],(2.*spread-.034,.073,.068),plate,.013)
        for s in (-1.,1.):
            a = top+[s*.207,.026,.0]
            rest.pin(a+[.0,.0,-.109],a+[.0,.0,.089],.048,plate,16)
            rest.pin(a+[.0,.0,-.133],a+[.0,.0,-.107],.033,BOOT,8)


def assemble(layout):
    slide(layout)
    cradle(layout)
    support(layout)


if __name__ == "__main__":
    for key, (ring, y, z, size, angle, h, foot) in POSES.items():
        print(key, np.round([.0,y+size*sin(angle),z-size*cos(angle)],5), h, foot)
