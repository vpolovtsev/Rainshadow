"""Directional contact and runoff for the actual eaves, sills, pipes and roof plant.
One 512-square plate per building. RG: four elevations; BA: top-down exposure.
Coordinates are metric and reconstructed on the receiving faces in masonry.gdshader.
"""
# [FICTIONAL] Surface wear and drainage patterns are visual approximations.
import cv2
import numpy as np
from PIL import Image
from fabric import OUT, FACADE, ROOF, TEMP, BANNER


def _raster(stamps, size):
    depth = np.zeros((size,size), np.float32)
    for height, points in sorted(stamps, key=lambda x: x[0]):
        cv2.fillConvexPoly(depth, np.int32(points), height, shift=4)
    return depth


def _sky(depth, metres, vertical):
    # Integrate the horizon looking out from the receiver. Close brackets have
    # short, sharp shadows; a canopy or a high upstand casts a much wider one.
    n = len(depth)
    shade = np.zeros_like(depth)
    pad = np.pad(depth, 32)
    rays = ((0,-1),(-1,-1),(1,-1),(-1,0),(1,0),(0,1),(-1,1),(1,1))
    total = 0
    for x,y in rays:
        block = np.zeros_like(depth)
        for step in (1,2,3,5,8,13,20,30):
            i,j = 32+y*step,32+x*step
            radius = step*metres*(x*x+y*y)**.5
            slope = pad[i:i+n,j:j+n]/radius
            np.maximum(block,slope/(1+slope),out=block)
        weight = (1.-y*.78) if vertical else 1.
        shade += block*weight
        total += weight
    return cv2.GaussianBlur(shade/total, (5,5),.8)


def _trails(depth, rng):
    # Weep lines start where a projecting edge stops, with stronger streaks
    # below its corners. No fixed mural is painted across unrelated buildings.
    wet = np.clip(depth*6,0,1)
    edge = np.maximum(wet-np.roll(wet,-1,axis=0),0.)
    tips = cv2.morphologyEx(wet,cv2.MORPH_GRADIENT,np.ones((1,3),np.uint8))
    rain = edge*(.17+.64*tips+.36*rng.random(edge.shape,dtype=np.float32))
    for y in range(1,len(rain)):
        np.maximum(rain[y],rain[y-1]*.941,out=rain[y])
    return cv2.GaussianBlur(rain,(5,5),.69)


def bake(b, number):
    # X is reversed by Fabric.save(). The shader undoes that reflection before
    # choosing a quadrant. Tags travel with split faces through construction.
    rng = np.random.default_rng(1717+number)
    wall = [[],[],[],[]]
    roof = []
    half = b.d*.5+.35
    rise = getattr(b,'rise',0.)
    z0 = b.top+(-.07 if rise else .115)
    # The flight hall has a segmental crown across its width, not a ridge.
    if b.role==3:
        def level(p):
            ratio = p[0]*.8305/(b.w*.5+.32)
            return b.top-.12+4.4*((1.-ratio*ratio)**.5-.557)
    else:
        def level(p):
            return z0+rise*(1.-abs(p[2])/half)
    for i,(pts,m,stage,fx) in enumerate(b.faces):
        if fx == FACADE or fx == ROOF:
            tag = (32 if fx==FACADE else 64)+number
            b.faces[i] = (pts,m,stage,tag)
            continue
        if fx in (TEMP,BANNER):
            continue
        n = len(pts)
        for axis,halfspan in ((2,b.d*.5),(0,b.w*.5)):
            c = sum(p[axis] for p in pts)/n
            reach = abs(c)-halfspan
            if reach<.012 or reach>1.9:
                continue
            side = int(c>0)+2*int(axis==0)
            path = [((p[2-axis]/18+.5)*4096,(15-p[1])*256) for p in pts]
            wall[side].append((min(.86,reach),path))
        if max(p[1] for p in pts) <= z0+.048:
            continue
        h = sum(p[1]-level(p) for p in pts)/n
        if h>.048:
            path = [((p[0]/18+.5)*8192,(p[2]/18+.5)*8192) for p in pts]
            roof.append((min(1.25,h),path))
    result = np.zeros((512,512,4),np.float32)
    for side,stamps in enumerate(wall):
        x,y = (side%2)*256,(side//2)*256
        depth = _raster(stamps,256)
        tile = result[y:y+256,x:x+256]
        tile[:,:,0] = _sky(depth,17/256,True)
        tile[:,:,1] = _trails(depth,rng)
    depth = _raster(roof,512)
    result[:,:,2] = _sky(depth,18/512,False)
    # Rain runs away from the ridge, not across it. Ponding on a level roof
    # spreads around the edges of mechanical equipment instead.
    if rise:
        result[:256,:,3] = _trails(depth[:256][::-1],rng)[::-1]
        result[256:,:,3] = _trails(depth[256:],rng)
    else:
        result[:,:,3] = cv2.GaussianBlur(np.minimum(1.,depth*6.),(0,0),8.)
    path = OUT.parent/'plates'
    path.mkdir(exist_ok=True,parents=True)
    Image.fromarray(np.clip(result*255,0,255).astype(np.uint8)).save(path/f'exposure{number}.png',compress_level=1)
