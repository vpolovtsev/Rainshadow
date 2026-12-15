"""[FICTIONAL] Author the collapsed piles. No live bodies are used by the player.

1. python -B pipeline/hamlet/settle.py
2. Headless Godot --fixed-fps 60 --script res://pipeline/hamlet/settle.gd
3. python -B pipeline/hamlet/settle.py pack
4. Headless Godot --script res://pipeline/hamlet/settle.gd -- pack
"""
from pathlib import Path
from math import sin,cos,pi
import json,sys
from struct import pack
import numpy as np
from scipy.spatial import ConvexHull
from scipy.spatial.transform import Rotation
from scipy.ndimage import gaussian_filter

ROOT=Path(__file__).resolve().parents[2]
STAGE=ROOT/'.work/settle'
DIST=ROOT/'assets/structures/loose'
STAGE.mkdir(exist_ok=True)
# One 10 by 8 yard, scaled and rotated into the original building footprint.
MODELS=['housing','front','workshop','bay','low']
BRICK,PLASTER,SLATE,TIN,CEMENT,STEEL,TIMBER,SOIL,TAR,TILE=range(10)


def substrate(partial,low,phase):
    # Narrow outer apron of chips and dust, with deeper fill by a broken wall.
    xs=np.linspace(-5.,5.,39)
    zs=np.linspace(-4.,.01 if partial else 4.,17 if partial else 31)
    x,z=np.meshgrid(xs,zs)
    v=(z+1.57)/2.52 if partial else z/3.98
    r=np.sqrt((x/4.98)**2+v*v)
    q=(.52+.183*np.sin(phase+x*1.4-z*.77)+.19*np.cos(x*.6+1.8*z)
       +.079*np.sin(3*x+z*7)+.054*np.cos(x*14+z*9+phase))
    if partial: q+=.57*np.exp(-((z+.15)**2))
    h=np.maximum(0.,1.-r**2.39)*q*(.38 if low else .85)-.058
    h[[0,-1]]=-.075
    h[:,[0,-1]]=-.075
    points=np.stack([x,h,z],axis=-1)
    ids=np.arange(h.size).reshape(h.shape)
    a,b,c,d=ids[:-1,:-1],ids[1:,:-1],ids[1:,1:],ids[:-1,1:]
    return points.reshape(-1,3),np.stack([a,c,b,a,d,c],axis=-1).reshape(-1,3)


def make(name):
    partial=name in ('front','bay')
    steel=name in ('workshop','bay')
    low=name=='low'
    rng=np.random.default_rng(926+MODELS.index(name))
    bed,tri=substrate(partial,low,float(rng.random()*pi))
    objects=[]
    def body(kind,layer,width,height,depth,col,cluster=.9):
        size=np.array([width,height,depth])
        # A chipped slab has a top ring offset from its irregular underside.
        if kind=='block':
            n=int(rng.integers(4,8))
            angles=np.linspace(0.,2.*pi,n,endpoint=False)+rng.uniform(-.23,.23,n)
            lower=np.stack([np.cos(angles),-rng.uniform(.66,1.,n),np.sin(angles)],axis=-1)
            upper=lower*rng.uniform(.51,.884,(n,3))
            upper[:,1]=rng.uniform(.48,1.16,n)
            points=np.vstack([lower,upper])*size*.5
        else:
            points=np.array([[i,j,k] for i in (-.5,.5) for j in (-.5,.5) for k in (-.5,.5)])*size
            if kind=='beam':
                points[:,0]+=rng.uniform(-.115,.115,len(points))
            if kind in ('slab','panel'):
                points[:,0]+=rng.uniform(-.13,.136,len(points))
                points[:,1]+=rng.uniform(-.039,.039,len(points))
                points[:,2]+=rng.uniform(-.086,.078,len(points))
        points-=points.mean(axis=0)
        yaw=rng.uniform(-pi,pi)
        roll=.174 if kind in ('beam','panel') else .57
        q=Rotation.from_euler('yxz',[yaw,rng.uniform(-roll,roll),rng.uniform(-roll,roll)]).as_quat()
        angle=rng.uniform(-pi,pi)
        r=rng.random()**.485*cluster
        x=4.41*r*cos(angle)
        z=(-1.72+1.54*r*sin(angle)) if partial else 3.41*r*sin(angle)
        # Staggered deliveries reduce initial interpenetration without requiring
        # a large simulation volume. Only the final settled transforms are kept.
        y=rng.uniform(1.47,2.97)+min(1.,len(objects)*.004)
        objects.append(dict(kind=kind,layer=int(layer),tint=list(np.clip(np.array(col)*rng.uniform(.76,1.06),.13,1.)),
                            pos=[x,y,z],q=q.tolist(),mass=float(np.clip(np.prod(size)*24.,.16,4.)),
                            shape=points.tolist()))
    count=.55 if partial else (.64 if low else 1.)
    for i in range(int(23*count)):
        body('slab',rng.choice([CEMENT,CEMENT,BRICK,PLASTER]),rng.uniform(.53,1.74),rng.uniform(.12,.28),
             rng.uniform(.38,.812),[.682,.65,.60],.84)
    for i in range(int(118*count)):
        h=rng.uniform(.216,.764)
        body('block',rng.choice([CEMENT,CEMENT,SOIL,PLASTER,BRICK]),h,rng.uniform(.15,.45),h*rng.uniform(.63,1.23),[.763,.709,.62],1.0)
    for i in range(int((17 if steel else 26)*count)):
        body('beam',STEEL if steel or i%5==0 else TIMBER,rng.uniform(.78,2.83),rng.uniform(.087,.172),
             rng.uniform(.132,.198),[.38,.368,.329] if steel else [.621,.55,.467],.87)
    for i in range(int((16 if steel else 9)*count)):
        body('panel',TIN if steel or i%3==0 else SLATE,rng.uniform(.71,1.56),.073,rng.uniform(.481,.993),[.684,.681,.645],.89)
    for i in range(int(135*count)):
        body('brick',rng.choice([CEMENT,PLASTER,TIMBER,BRICK,SLATE]),rng.uniform(.19,.51),rng.uniform(.065,.138),
             rng.uniform(.118,.192),[.704,.575,.475] if i%3==1 else [.747,.731,.673],1.106)
    for i in range(int(205*count)):
        r=rng.uniform(.108,.289)
        body('block',rng.choice([CEMENT,SLATE,SOIL,PLASTER,BRICK,CEMENT]),r,r*rng.uniform(.53,1.),r*rng.uniform(.64,1.),[.765,.712,.64],1.147)
    state=dict(bed=bed.tolist(),faces=tri.tolist(),partial=partial,objects=objects)
    (STAGE/(name+'.json')).write_text(json.dumps(state,separators=(',',':')))
    print(name,len(objects),'pieces')


if __name__=='__main__':
    if 'pack' in sys.argv:
        from scree import assemble
        for key in MODELS: assemble(key)
    else:
        for key in MODELS: make(key)
