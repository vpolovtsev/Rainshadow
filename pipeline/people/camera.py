"""[FICTIONAL] Offline four-shot portrait review. Uses the actual recorded rig transforms."""
import json
import math
import sys
from pathlib import Path

ROOT = Path('.work/people46')
poses = json.loads((ROOT / 'poses.json').read_text())
assert len(poses) == 384
draft = '--draft' in sys.argv


def follow(i, cut):
    # Smooth the camera carrier alone. Leave the original movement of the
    # brow, jaw and head in the exported bone matrices.
    amount = [.26, .54, .91, .19][cut]
    width = [1.7, 2.2, 4.5, 1.9][cut]
    window = [(poses[n]['eye'], math.exp(-.5 * ((n - i) / width) ** 2))
              for n in range(max(96 * cut, i - 12), min(96 * cut + 96, i + 13))]
    mass = sum(w for _, w in window)
    return [amount * sum((v[k] - x) * w for v, w in window) / mass
            for k, x in enumerate(poses[i]['eye'])]


def take(i):
    cut, step = divmod(i, 96)
    t = step / 95.
    arc = t * (.77 + .23 * t * (3. - 2. * t))
    start, turn, slope, span, coast = [
        (-.587, .293, .049, .414, .48),
        (.465, -.459, -.066, .349, .222),
        (-.838, .46, .018, .392, .545),
        (.035, .391, .006, .293, -.104),
    ][cut]
    x, y, z = follow(i, cut)
    float_x = .0011 * math.sin(10.7 * t) + .00075 * math.sin(t * 15.8)
    float_y = .0012 * math.sin(7.73 * t + .4) + .00057 * math.cos(11.84 * t)
    y += [-.024, -.021, -.021, -.022][cut] + .0024 * t
    x += [.018, -.019, .044, -.009][cut] * (1. - arc)
    return dict(
        poses[i], az=start + turn * arc, el=slope - .018 * math.sin(t * math.pi),
        span=span - [.04, .039, .043, .036][cut] * arc, distance=.924 - .049 * t,
        target=[x + float_x, y + float_y, z - .004],
        outdoor=True, pan=coast, horizon=-.006, softness=1.15,
        exposure_gain=[.81, .74, .57, .61][cut],
        light_warmth=[[1, 1, 1], [1.06, 1.02, .94], [1.08, .95, .84], [.91, .98, 1.12]][cut],
        sun=[[-.63, .75, -.41], [.59, .83, -.75], [-.55, .53, .13], [.71, .55, -.32]][cut],
        lightPower=[.92, .8, 1., .64][cut], wetness=[.0, .04, .0, .82][cut],
        name=f'D_{i}' if draft else f'../cards/faces/person{i:03d}',
    )


frames = ([0, 22, 63, 95, 96, 127, 159, 191, 192, 227, 264, 287, 288, 314, 332, 348, 383]
          if draft else range(384))
width = 632 if draft else 1536
(ROOT.parent / 'cards/faces').mkdir(exist_ok=True)
(ROOT / 'look.json').write_text(json.dumps(dict(jobs=[take(i) for i in frames],
                                               options=dict(width=width, height=width*5//8))),
                                 encoding='utf-8')
