# [FICTIONAL] Building dimensions, staging, foliage and lighting are artistic choices.
"""Regenerate uncompressed structure texture-array slices from original Poly Haven materials.
Run with Python, Pillow, numpy & OpenCV; then run pack.gd inside the private work project.
Existing raw files can be staged offline in .work/Hamlet/raw; --fetch obtains missing originals.
"""
import argparse
from pathlib import Path
from urllib.request import Request, urlopen
import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from fabric import OUT as OBJECTS

ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT / '.work/Hamlet'
RAW = WORK / 'raw'
OUT = OBJECTS.parent / 'plates'
KEYS = ('brick_wall_005', 'painted_plaster_wall', 'grey_roof_tiles_02', 'worn_corrugated_iron',
        'concrete_wall_009', 'metal_plate_02', 'weathered_brown_planks', 'farm_soil', 'asphalt_02',
        'clay_roof_tiles_02', 'painted_metal_shutter', 'brick_pavement_04')
PANOS = ('urban_street_01', 'urban_street_02', 'urban_street_03', 'small_empty_house', 'machine_shop_01')
N = 1024


def original(path, fetch):
    file = RAW / path.split('/')[-1]
    if not file.exists():
        if not fetch:
            raise FileNotFoundError(f'{file}; stage the original or run with --fetch')
        url = 'https://dl.polyhaven.org/file/ph-assets/' + path
        with urlopen(Request(url, headers={'User-Agent': 'Rainshadow CC0 surface compiler'}), timeout=90) as response:
            file.write_bytes(response.read())
    return file


def emit(i, rgb, packed):
    for name, a in [('stone', rgb), ('relief', packed)]:
        Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(OUT / f'{name}{i}.png', compress_level=1)


def surfaces(fetch):
    for i, key in enumerate(KEYS):
        ext = 'png' if i < 9 else 'jpg'
        def channel(ch, fmt):
            path = f'Textures/{ext}/1k/{key}/{key}_{ch}_1k.{ext}'
            return np.asarray(Image.open(original(path, fetch)).convert(fmt), dtype=np.float32)
        rgb = channel('diff', 'RGB')
        normal = channel('nor_dx', 'RGB')
        rough = channel('rough', 'L')
        ao = channel('ao', 'L')
        # Near-white plaster doubles as painted metal trim, woodwork and linen.
        target = (132, 213, 121, 154, 164, 144, 140, 114, 130, 137, 175, 122)[i]
        rgb *= target / np.mean(rgb)
        if i == 9:
            rgb = .47 * np.mean(rgb, axis=2, keepdims=True) + .53 * rgb
        rgb *= (.33 + .67 * ao[..., None] / 255)
        normal[:, :, 2] = rough
        emit(i, rgb, normal)
    return rgb


def projection(k, center, dy=350, f=1300, w=1536, h=1200):
    # Equirectangular tonemapped plates -> true vertical elevation at street level.
    src = cv2.imread(str(RAW / (PANOS[k] + '.jpg')))
    y, x = np.mgrid[:h, :w].astype(np.float32)
    x -= .5*w
    y -= .5*h+dy
    u = (np.arctan2(x, f)*(.5/np.pi) + center/720)*src.shape[1]
    v = (.5+np.arctan2(y, np.hypot(f, x))/np.pi)*src.shape[0]
    return cv2.remap(src, u, v, cv2.INTER_CUBIC, borderMode=cv2.BORDER_WRAP)[:, :, ::-1]


def rectify(source, corners, w=256, h=512):
    to = [(0, 0), (w-1, 0), (w-1, h-1), (0, h-1)]
    tr = cv2.getPerspectiveTransform(np.float32(corners), np.float32(to))
    return cv2.warpPerspective(source, tr, (w, h), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)


def relief(rgb, r, amount):
    g = np.mean(rgb, axis=2)
    g = cv2.GaussianBlur(g, (5, 5), 1.2)
    dy, dx = np.gradient(g)
    return np.stack((127-amount*dx, 127-amount*dy, np.full_like(g, r)), axis=2)


def plates(fetch):
    for k in PANOS:
        original('HDRIs/extra/Tonemapped%20JPG/' + k + '.jpg', fetch)
    a, b, c = projection(0, 455), projection(1, 661), projection(2, 532)
    panes = [rectify(v, p) for v, p in [
        (a, [(1411,320), (1492,327), (1490,525), (1410,518)]),
        (c, [(786,59), (888,55), (887,208), (783,212)]),
        (b, [(463,390), (539,377), (539,497), (462,511)]),
        (c, [(845,351), (991,343), (992,544), (846,552)]),
        (a, [(492,382), (622,391), (622,541), (491,536)]),
        (b, [(747,317), (847,296), (848,443), (746,457)]),
        (c, [(346,89), (443,86), (442,227), (347,232)]),
        (b, [(731,742), (846,731), (846,885), (731,891)]),
    ]]
    for i, p in enumerate(panes):
        if i != 7:
            # Retain glass reflections without carrying over London sky brightness.
            panes[i] = np.clip(p * (110 / np.mean(p)), 0, 255).astype(np.uint8)
    panes = np.vstack((np.hstack(panes[:4]), np.hstack(panes[4:])))
    emit(12, panes, relief(panes, 76, .15))
    workshop = projection(4, 100, -140, 905, 1600, 1024)
    home = projection(3, 90, -100, 840, 1600, 850)
    rooms = np.vstack([cv2.resize(room, (1024, 512), interpolation=cv2.INTER_AREA) for room in (workshop, home)])
    emit(13, rooms, relief(rooms, 236, .35))
    # Pair of recessed, arched sashes in a brick spandrel. Suppress the alarm logo.
    c[482:550, 617:657] = c[482:550, 664:704]
    facade = rectify(c, [(265, 265), (670, 245), (670, 653), (265, 663)], N, N)
    emit(15, facade, relief(facade, 205, 1.35))


def labels(wear):
    sign = Image.new('RGB', (N,N))
    d = ImageDraw.Draw(sign)
    labels = ('01  /  COMMAND', '02  /  QUARTERS', '03  /  SERVICE', '04  /  AIRFIELD',
              'WORKS    12', 'BAY   01', '16  /  DAIRY', 'CAFE   27',
              'DEPOT   6', 'CENTRE   >', '<   STATION', 'LOADING', 'SLOW', 'POST', 'LANE   8', 'FIELD   5')
    colors = ('#2d4546', '#445044', '#40413d', '#375365', '#8c4435', '#313230', '#384c4a', '#805338')
    for i, text in enumerate(labels):
        x, y = 512*(i%2), 128*(i//2)
        d.rectangle((x, y, x+511, y+127), fill=colors[i%8])
        d.rounded_rectangle((x+12,y+12,x+499,y+115), 7, outline='#c7c5b5', width=3)
        font = ImageFont.load_default(size=74)
        font = ImageFont.load_default(size=int(74*min(1,425/d.textlength(text, font=font))))
        d.text((x+256,y+60),text,fill='#e7e6d5',stroke_width=2,font=font,anchor='mm')
        for dx in (23,489):
            d.ellipse((x+dx-4,y+60,x+dx+4,y+68),fill='#101010',outline='#aaaaaa',width=2)
    paint = np.asarray(sign.filter(ImageFilter.GaussianBlur(.54))) * (.74+.26*wear/np.mean(wear))
    emit(14, paint, relief(paint, 150, .32))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--fetch', action='store_true')
    opts = parser.parse_args()
    cv2.setNumThreads(2)
    RAW.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    labels(surfaces(opts.fetch))
    plates(opts.fetch)
