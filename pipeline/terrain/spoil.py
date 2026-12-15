# [FICTIONAL] Procedural world, surface response and animation use authored game values.
"""Build periodic height and slope fields from the credited Poly Haven depth scans."""
from pathlib import Path
import numpy as np
import cv2
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets/terrain'
SRC = ROOT / 'reference/terrain'

def depth(name):
    data = cv2.imread(str(SRC / f'{name}_disp_2k.png'), cv2.IMREAD_UNCHANGED)
    assert data.shape[:2] == (2048, 2048)
    d = data if data.ndim == 2 else data[...,1]
    h = d.astype('f')
    return (h-h.mean())/h.std()

def blur(v, s):
    return gaussian_filter(v,s,mode='wrap')

def encode(v):
    return np.clip(np.rint(127.5+v*127.5),0,255).astype('uint8')

soil = depth('farm_soil')
rock = depth('rocky_terrain_02')
grit = depth('gravel_road')
def standard(values):
    return (values-values.mean())/max(1.e-7,values.std())

def settle(values):
    # [FICTIONAL] Equal and opposite transfers between adjacent cells.
    # Let the highest splinters slump, keeping ledges and broad heaps.
    # Use periodic edges since the close material repeats in the scene.
    h=values*.201
    for _ in range(14):
        flow=np.zeros_like(h)
        for edge in ((0,1),(1,0),(1,1),(1,-1)):
            turn=tuple(-v for v in edge)
            span=np.hypot(*edge)
            d=h-np.roll(h,edge,axis=(0,1))
            send=(.111/span)*np.sign(d)*np.maximum(abs(d)-.0108*span,0.)
            flow+=np.roll(send,turn,axis=(0,1))-send
        h+=flow
    assert abs(h.mean()-values.mean()*.201)<1.e-6
    return h/.201

def mounds(soil, rock, grit):
    # [FICTIONAL] 8 metres per repeat. Preserve the low-frequency heaps,
    # then replace their featureless slopes with the 5–16 cm structures
    # in the original scans. The height and its occlusion share one grid.
    def shrink(v):
        return cv2.resize(v,(512,512),interpolation=cv2.INTER_AREA)
    dust=shrink(soil)
    chips=shrink(grit)
    scree=shrink(rock)
    broad=.46*scree+.54*dust
    heaps=standard(blur(broad,2.58)-.72*blur(broad,15.))
    # Retain the pockets of gravel in the original stone scan. Suppress
    # the highest one-pixel frequencies before sampling at coarser levels.
    grains=.62*dust+.22*chips+.16*scree
    ledges=standard(blur(grains,.89)-blur(grains,2.28))
    ridge=standard(blur(scree,.75)-blur(scree,1.82))
    lift=np.clip(.54+.25*heaps+.36*ridge,.0,1.)
    sculpt=standard(heaps+.292*ledges+lift*.226*ridge)
    red=encode(settle(np.clip(sculpt/2.7,-1.,1.)*.5)*2.)
    # Bake the best occlusion angle in each of sixteen directions. Flatten
    # broad slopes first. Apply only to the small-scale lighting at runtime.
    metres=(red.astype('f')/255.-.5)*.163
    fine=metres-.86*blur(metres,6.)
    blocked=np.zeros_like(metres)
    for i in range(16):
        x,y=np.cos(i*np.pi/8),np.sin(i*np.pi/8)
        horizon=np.zeros_like(fine)
        for span in (1,2,4,7,11,18):
            a,b=int(round(x*span)),int(round(y*span))
            distance=np.hypot(a,b)/64.
            height=np.roll(fine,(a,b),axis=(0,1))-fine-.002
            np.maximum(horizon,height/distance,out=horizon)
        blocked+=horizon**2/(1+horizon**2)
    ao=np.clip(1.-blocked*(1.46/16.),.235,1.)
    return np.dstack((red,np.rint(255.*ao).astype('uint8')))

surface=mounds(soil, rock, grit)
surface.tofile(OUT/'spoil.bin')
# A short separate repeat, in metres. XY stores signed tangent slope, B
# cavity occlusion and A fine height, all from the same sampled surface.
micro = soil*.62+grit*.27+rock*.11
micro = blur(micro,.92)-.69*blur(micro,25.)
micro = micro/micro.std()
dy = np.roll(micro,1,axis=0)-np.roll(micro,-1,axis=0)
dx = np.roll(micro,1,axis=1)-np.roll(micro,-1,axis=1)
cavity = np.minimum(0.,micro-blur(micro,8.))
field = np.dstack([encode(dx*.97),encode(dy*.97),encode(1.+cavity*.61),encode(micro*.365)])
field.tofile(OUT/'loam.bin')
print('Packed soil height and slope fields',field.shape,surface.shape)
