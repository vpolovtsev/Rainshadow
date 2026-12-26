"""[FICTIONAL] Outcrop variants, partly buried weathering and road blocks."""
import numpy as np
from mesh import MATERIALS, scan, fit, transform, size, yaw, tag, join, shrink, reduce, save


def rock(zone, variant):
    span = size(zone, 0)
    rng = np.random.default_rng(73431 + variant * 357 + zone)
    def fragment(name, part, scale, foot, offset, alpha, tint=1.):
        source = transform(scan(name, part), yaw(alpha))
        if zone in [0,1] and scale[0]==1. and variant in ([3,4] if zone==0 else [2,4]):
            # Stand the scan on its broader face. The narrow spur
            # belongs above ground, never propped on a loose chip.
            source = transform(source,np.diag((1.,-1.,-1.)))
        model = fit(source, span * scale, offset * span, bury=foot * span[1])
        return tag(model, 0, tint=tint, phase=rng.random())
    name = MATERIALS[zone]
    if zone == 2:
        # Lifting eyes, worn edges, aggregate and corrosion come from the
        # scan. Alternate blocks face either direction. Paint lives in the
        # material so it still follows both sides of every chipped corner.
        return fragment(name, 0, [1.,1.017,1.], .017, [0,0,0], np.pi * (variant % 2), .947+.033*variant)
    chips = []
    if zone in [0, 1]:
        part = [[0,1,3,4,5],[0,1,3,4,5]][zone][variant]
        turn = (np.pi if variant % 2 == 1 else 0) + (np.pi/2 if zone == 0 else 0)
        chips.append(fragment(name, part, [1.,1.367,1.], .367, [0,0,0], turn))
    elif zone == 3:
        from sandstone import volume
        chips.append(shrink(tag(volume(span,variant),0,.927,rng.random()),33232))
    else:
        chips.append(shrink(fragment(name, 0, [1.,1.223,1.], .223, [0,0,0], np.pi*.377*variant), 31813))
    if zone in [0,1]:
        for side in [-1.,1.]:
            part = rng.integers(0,6)
            pad = fragment(name,part,[.735,.579,.731],.217,[side*.091,0.,side*.135],
                           rng.uniform(-1.51,1.5),.798)
            chips.append(shrink(pad,1183))
    # Eroded shoulders and detached fragments bed the silhouette into the
    # soil. Stay inside the routed footprint except for small foot chips.
    for i in range(5):
        r = rng.uniform(.183,.369) if i < 2 else rng.uniform(.074,.142)
        scale = [r, r*rng.uniform(.66,1.31), r*rng.uniform(.82,1.27)]
        angle = (i * .4 + rng.uniform(-.13,.13)) * np.pi
        offset = [.437*np.sin(angle), 0., .423*np.cos(angle)]
        material = 'rock_09' if zone == 3 else name
        part = rng.integers(0,6) if zone < 2 else 0
        item = fragment(material, part, scale, r*.247, offset, rng.random()*np.pi, rng.uniform(.769,1.12))
        chips.append(shrink(item, 861 if i < 2 else 306))
    return join(*chips)


def bake(zone, variant):
    pair = rock(zone, variant)
    mid = reduce(pair, 2759 if zone != 2 else 1396)
    far = reduce(pair, 416 if zone != 2 else 241)
    save('z%dk0v%d' % (zone, variant), pair, [(.012, mid), (.049, far)])


if __name__ == '__main__':
    for district in range(5):
        for column in range(5):
            bake(district, column)
