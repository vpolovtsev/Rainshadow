# [FICTIONAL] Rendered vehicle fittings, shape and finish are game art.
"""Blender -b -t 4 --factory-startup -P surface.py. No builds, fonts or third-party modules."""
from pathlib import Path

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets/units/drones'
SIZE = 512
y, x = np.mgrid[:SIZE, :SIZE].astype('f')
rng = np.random.default_rng(19073)
# The UV islands have a safety border for minification. Work inside that rectangle.
u, v = (x-22)/467., (y-22)/467.


def load(path):
    im = bpy.data.images.load(str(ROOT / 'reference/drones' / path))
    im.colorspace_settings.name = 'Non-Color'
    pixels = np.empty((im.size[1], im.size[0], 4), 'f')
    im.pixels.foreach_get(pixels.ravel())
    bpy.data.images.remove(im)
    return pixels[::-1, :, :3]*255.


def resize(a):
    for axis in (0, 1):
        t = np.linspace(0, a.shape[axis]-1, SIZE, dtype='f')
        k = np.minimum(t.astype(int), a.shape[axis]-2)
        f = (t-k).astype('f').reshape([SIZE if j == axis else 1 for j in range(a.ndim)])
        a = a.take(k, axis=axis)*(1.-f) + a.take(k+1, axis=axis)*f
    return a


def cloud(n, m=None):
    return resize(rng.standard_normal((n, m or n), dtype='f'))


def bandpass(photo, left, top, right, bottom):
    # Remove the softbox gradient. Reflect small, unmarked facets, not whole photographs.
    patch = photo[top:bottom, left:right].mean(axis=2)
    blur = patch
    for axis in (0, 1):
        blur = np.apply_along_axis(lambda a: np.convolve(np.pad(a, 7, mode='reflect'),
                                   np.ones(15)/15., mode='valid'), axis, blur)
    high = (patch-blur).astype('f')
    return np.pad(high/high.std(), ((0, SIZE), (0, SIZE)), mode='reflect')[:SIZE, :SIZE]


def mix(rgb, paint, coverage):
    rgb += (paint-rgb)*np.clip(coverage, 0., 1.)[..., None]


def feather(t, width=1.):
    return np.clip(.5+t/width, 0., 1.)


def print_tile(i, grain, bloom, grit, glass):
    # Raking scratches, longitudinal handling smears and grime in seams live on different scales.
    haze = cloud(9) + .45*cloud(36)
    streak = cloud(12, 157)
    pits = rng.standard_normal(x.shape, dtype='f')
    dust = np.maximum(0., .58*cloud(19) + .44*cloud(63) + grain*.35 + pits*.25 - .64)
    wear = np.zeros_like(x)
    recess = np.zeros_like(x)
    shade = grain*2.8 + bloom*1.8 + haze*5.1 + streak*1.8
    height = grain*.105 + bloom*.059 + haze*.47
    rgb = np.full((SIZE, SIZE, 3), 227., dtype='f')
    rough = np.full_like(x, 132.)
    metal = np.zeros_like(x)
    if i < 4:
        # A mould parting line, inset panel with captive screws, scuffed latch and a gasket.
        rgb[:] = [(48, 70, 82), (152, 64, 42), (60, 79, 67), (162, 110, 48)][i]
        # A tucked two-colour edge, interrupted by the insert and turning up
        # towards the aft lip. Leave the top uninterrupted on the broad red dome.
        flash = [(213, 163, 74), (211, 202, 172), (157, 176, 136), (51, 73, 61)][i]
        waist = np.abs(u-.5)
        distance = 467.*(waist-.137-.052*np.sin(v*3.3+.49*i)+.045*v)
        band = feather((distance+4.)/1.6)*feather((19.-distance)/2.5)
        band *= feather((.874-v)*125.)*feather((v-.165)*88.)
        mix(rgb, flash, band*.885)
        mix(rgb, (24, 30, 28), feather(2.-abs(distance-23.))*.75)
        glaze = feather((.115-waist+.022*np.sin(7.*v))*175.)*feather((.44-v)*120.)
        mix(rgb, (193, 195, 182), glaze*(.15, .06, .21, .11)[i])
        shade -= 22.*feather((waist-.29)*95.)
        height += .27*band
        wear += np.exp(-abs(distance)*.12)+band*.22
        w = (.185, .23, .26, .17)[i]
        dx = np.abs(u-.5) - w
        dy = np.abs(v-(.53, .42, .55, .61)[i]) - (.33, .26, .32, .23)[i]
        seam = (np.hypot(np.maximum(dx, 0.), np.maximum(dy, 0.)) + np.minimum(np.maximum(dx, dy), 0.)-.041)*467.
        recess += feather(1.5-np.abs(seam))
        recess += feather(1.7-np.abs((v-(.69, .77, .17, .27)[i])*467.))*.8
        recess += feather(.004-np.abs(np.abs(u-.5)-.28), .002)
        shade += np.exp(-np.abs(seam-3.5)*.72)*31.-np.exp(-np.abs(seam)*.17)*13.
        wear += np.exp(-np.abs(seam)*.11)
        # One folded distance field for the four captive heads.
        r = np.hypot(dx, dy)*467.
        recess += feather(6.-r) - .97*feather(4.7-r) + feather(2.7-r)
        mix(rgb, (153, 151, 136), feather(4.7-r))
        metal += 161.*feather(4.7-r)
        # Small pieces of index tape sit on the flank, not the crown.
        tape = (np.abs(u-.5) > .222) & (np.abs(u-.5) < .30) & (v > .33) & (v < .40)
        mix(rgb, [(195, 168, 80), (209, 204, 182), (165, 190, 179), (58, 69, 57)][i], tape*.87)
        for n in range(6):
            vent = np.hypot(np.maximum(0., np.abs(u-.5)-.084)*467., y-(357+n*9))
            recess += feather(2.5-vent)
        rough[:] = (119, 126, 154, 128)[i]-band*27.+glaze*14.+streak*6.
        metal += 15.+band*12.
    elif i < 8:
        # The spanwise work surfaces are darker than the nose. Each has a different
        # arrangement of leading-edge repair film, cap paint and exposed laminate.
        j = i-4
        rgb[:] = [(37, 46, 52), (54, 51, 48), (54, 64, 60), (45, 56, 51)][j]
        leading = [.09-.038*u, .22-.16*u+.023*np.sin(u*9.), .052+u*.053, .11+.06*np.cos(u*8.)][j]
        edge = (v-leading)*467.
        chip = grain*.54 + grit*.37 + haze*.7
        nose = [(183, 178, 159), (157, 62, 39), (143, 151, 135), (181, 133, 55)][j]
        tip = [.86+.014*v, .77+.14*v, .87-.028*v, .80+.06*np.sin(v*3.)][j]
        mask = feather(1.5-edge+chip, 2.)
        mix(rgb, nose, mask)
        mix(rgb, nose, feather((u-tip)*467.+chip))
        mix(rgb, [(212, 159, 63), (211, 195, 163), (53, 68, 64), (38, 52, 48)][j],
            feather((.012-np.abs(u-tip+.043))*467.+chip))
        seam = np.abs(edge-2.)
        # Spanwise joints and repair tape, with one wider overlap at the root.
        for a in (.073, .276+j*.043, .84-j*.016):
            seam = np.minimum(seam, np.abs(u-a)*467.*2.)
            shade -= ((u >= a) & (u <= a+.015))*11.
            r = np.hypot((u-a-.011)*467.*2.6, np.mod(y+19., 51.)-25.)
            recess += (r < 3.)*.9*(v > .12)*(v < .78)
        trailing = (.78+.067*np.sin(u*3.+j))*467.
        recess += (np.abs(y-22-trailing) < 2.3)*(u > .15)*(u < .84)
        shade -= (y-22 > trailing)*15.*(u > .15)*(u < .84)
        recess += feather(1.3-seam)*.85
        wear += np.exp(-seam*.2)+np.exp(-np.abs(edge+6.)*.072)
        wear += np.maximum(0., 1.-np.abs(v)*9.)*.8
        # Long sun-baked panels with a double broken stripe at the outboard join.
        far = np.abs(u-.641-.07*(v-.5)+.031*j)
        film = feather((.036-far)*467.)-.91*feather((.012-far)*467.)
        mix(rgb, nose, film*.88)
        shade += (grit*3.4 + streak*4.3 - cloud(6, 37)*4.9)*(1.-mask)
        shade -= 16.*(v>.6)*(1.-mask)
        wear += film*.55
        fabric = np.sin(.55*x+.22*y)*np.sin(.5*x-.24*y)
        height += (grit*.21 + fabric*.48 + cloud(17, 86)*.17)*(1.-mask)
        rough += 34. - 34.*mask - 44.*film + 11.*fabric + grit*6.
        metal += 12.+film*12.
    elif i == 8:
        # Rubbing and fine black deposits collect at the rolled ends of the mouldings.
        edge = np.exp(-np.abs(np.abs(v-.5)-.45)*25.)
        shade -= edge*(17. + haze*8.)
        rough += 14. + streak*7. - edge*36.
        height += edge*.57
        wear += edge*.83
    elif i == 9:
        # Two-over-two diagonal tow. Highlights swap at every binder.
        a, b = (x+y)/18., (x-y)/19.
        tow = np.where((np.floor(a)+np.floor(b))%4 < 2, np.sin(a*np.pi)**2, .54*np.sin(b*np.pi)**2)
        height += tow*.39
        shade += (tow-.45)*62.
        rough[:] = 126. - tow*21.
        metal[:] = 22.
        rgb[:] = (186, 193, 198)
    elif i == 10:
        rgb[:] = 214
        rough[:] = 181
        height += bloom*.25
    elif i == 11:
        metal[:] = 207
        rough[:] = 99.+15.*haze
        brush = cloud(512, 16)
        height += brush*.17
        shade += brush*8.
    elif i == 12:
        # Lens centre from the CC0 front view; concentric coating reflections and pupil.
        r = np.hypot(u-.5, v-.5)*2.
        rgb = glass*.76 + np.array((4, 7, 11), 'f')
        rgb += np.exp(-((r-.69)*13.)**2)[..., None]*(10., 31., 34.)
        rgb += np.exp(-((r-.87)*42.)**2)[..., None]*(16., 12., 28.)
        rgb += np.exp(-((u-.32)/.21)**2-((v-.76)/.093)**2)[..., None]*(24., 45., 63.)
        rgb += np.exp(-((u-.37)/.052)**2-((v-.74)/.058)**2)[..., None]*(103., 121., 144.)
        mix(rgb, (2, 5, 9), feather(.4-r, .04)*.86)
        angle = np.arctan2(v-.5, u-.5)
        rim = np.exp(-((r-.467-.025*np.cos(angle*8.))*50.)**2)
        rgb += rim[..., None]*(16., 40., 39.)
        rgb += np.exp(-((r-.94)*78.)**2)[..., None]*(46., 51., 43.)
        rough[:] = 22.+14.*r
        metal[:] = 74.
        dust *= .02
        height *= .008
        shade *= .04
    elif i == 13:
        metal[:] = 149
        rough[:] = 104
        milled = np.sin(x*.485)
        shade += milled*23.
        height += milled*1.8
    elif i == 14:
        # Injection grille with a lip and depth behind the slats.
        a = np.abs(x-256.)-175.
        b = np.mod(y-43., 42.)-21.
        cut = np.hypot(np.maximum(a, 0.), b)
        rgb[:] = (64, 69, 72)
        recess += feather(13.-cut)
        shade += feather(15.-cut)*feather(b)*29.
    elif i == 15:
        # Heavy webbing: longitudinal yarn, short cross weave and double top stitch.
        yarn = np.cos(x*1.12+.4*bloom)+np.sin(y*.83+.35*grain)*np.cos(x*.66)
        selvedge = np.abs(np.abs(v-.5)-.4)*467.
        thread = (np.mod(x, 20.) < 14.)*(selvedge < 3.)
        rgb[:] = (181, 176, 165)
        height += yarn*.28 + thread*1.8 + cloud(9, 43)*.7
        shade += yarn*7. + thread*63. - (selvedge < 8.)*18. + streak*5.
        rough[:] = 188.
    if i != 12:
        # Edge rub-through and thin intersecting score marks across the harder substrates.
        attrition = feather(pits*.42+grain*.46+haze*.31+wear*1.24-1.93, .53)
        for _ in range(32):
            cx, cy = rng.uniform(24., 488., 2)
            length = rng.uniform(4., 33.)
            slope = rng.uniform(-1.7, .5)
            radial = np.abs(y-cy-(x-cx)*slope)
            attrition += feather(1.2-radial)*feather(length-np.abs(x-cx))*.55
        # Chipped paint grows at the exposed corners; unpainted plastic and
        # webbing acquire chalky scuffs rather than a field of metal flakes.
        mix(rgb, (178, 167, 146), attrition*(.68 if i < 8 else .29))
        height -= attrition*.73
        rough -= attrition*36.
        if i < 8:
            metal += np.minimum(1., attrition)*92.
            residue = feather(cloud(17, 146)+.7*haze-.9, 1.8)*np.exp(-np.abs(v-.834)*4.)
            shade -= residue*32.
            rough += residue*47.
    recess = np.clip(recess, 0., 1.)
    rgb += shade[..., None]+dust[..., None]*(18., 11., 5.)
    mix(rgb, (14, 16, 18), recess*.86)
    height -= recess*2.6
    dy, dx = np.gradient(height)
    normals = np.stack((-dx*.35, dy*.35, np.ones_like(x)), 2)
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)
    response = np.stack((255.-dust*13.-recess*111., rough+dust*33.+shade*.58+recess*32., metal), 2)
    return rgb, normals*127.+128., response


def main():
    photo = load('compact.png')
    grain = bandpass(photo, 1210, 303, 1410, 357)
    bloom = bandpass(photo, 1220, 230, 1380, 269)
    grit = bandpass(load('wing.jpg'), 583, 187, 657, 202)
    glass = resize(photo[452:517, 1301:1367])
    sheets = [np.empty((4*SIZE, 4*SIZE, 4), 'f') for _ in range(3)]
    for i in range(16):
        fields = [np.roll(a, (i*87, i*131), (0, 1)) for a in (grain, bloom, grit)]
        for channel, sheet in zip(print_tile(i, *fields, glass), sheets):
            row, col = divmod(i, 4)
            sheet[row*SIZE:(row+1)*SIZE, col*SIZE:(col+1)*SIZE, :3] = channel/255.
    im = bpy.data.images.new('Print', width=4*SIZE, height=4*SIZE)
    im.colorspace_settings.name = 'Non-Color'
    im.file_format = 'PNG'
    for name, sheet in zip(('finish', 'nap', 'orm'), sheets):
        sheet[:, :, 3] = 1.
        im.pixels.foreach_set(sheet[::-1].ravel())
        im.filepath_raw = str(OUT / (name+'.png'))
        im.save()


if __name__ == '__main__':
    main()
