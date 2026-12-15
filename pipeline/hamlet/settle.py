"""[FICTIONAL] Author the collapsed piles. No live bodies are used by the player.

1. python -B pipeline/hamlet/settle.py
2. Headless Godot --fixed-fps 60 --script res://pipeline/hamlet/settle.gd
3. python -B pipeline/hamlet/settle.py pack
4. Headless Godot --script res://pipeline/hamlet/settle.gd -- pack
"""
from pathlib import Path
from math import sin,cos,pi
import json,sys
import numpy as np
from scipy.spatial.transform import Rotation

ROOT=Path(__file__).resolve().parents[2]
STAGE=ROOT/'.work/settle'
DIST=ROOT/'assets/structures/loose'
STAGE.mkdir(exist_ok=True)
# [FICTIONAL] Surface families match the intact shells in architecture.py.
# Every shell has its own relaxed front and full pile. The small utility
# structures share one low complete deposit and have no separate front.
BRICK,PLASTER,SLATE,TIN,CEMENT,STEEL,TIMBER,SOIL,TAR,TILE=range(10)
PLACES={
    'chapel':(BRICK,SLATE,2), 'lime':(PLASTER,TILE,2), 'byre':(BRICK,TILE,1),
    'stone':(CEMENT,SLATE,1), 'pine':(TIMBER,TIN,1), 'birch':(TIMBER,SLATE,2),
    'timber':(TIMBER,TIN,1), 'shop':(PLASTER,SLATE,2), 'town':(BRICK,SLATE,3),
    'estate':(CEMENT,TAR,4), 'flats':(PLASTER,TAR,3), 'adobe':(PLASTER,TAR,1),
    'sand':(PLASTER,TAR,2), 'plaza':(CEMENT,TILE,2), 'lodge':(TIMBER,SLATE,2),
    'tin':(TIN,TIN,1), 'works':(TIN,TIN,1),
    'station0':(BRICK,SLATE,2), 'station1':(TIMBER,TIN,1),
    'station2':(TIN,TIN,1), 'station3':(TIN,TIN,1),
}
MODELS={'low':('station4',False)}
for key in PLACES:
    both,part={'station1':('housing','front'),'station2':('workshop','bay')}.get(key,
              ('ruin-'+key,'ruin-'+key+'-front'))
    MODELS[both]=(key,False)
    MODELS[part]=(key,True)


def substrate(partial,low,phase,rng,bulk):
    # Rough high regions under floor slabs, a shallow apron of grit at
    # the pavement. Change the ridge positions for each settlement.
    xs=np.linspace(-5.,5.,51)
    zs=np.linspace(-4.,.008 if partial else 4.,23 if partial else 41)
    x,z=np.meshgrid(xs,zs)
    v=(z+1.57)/2.52 if partial else z/3.98
    r=np.sqrt((x/4.98)**2+v*v)
    q=.298+.051*np.cos(x*1.743+v*1.881+phase)
    for k in range(7):
        a,b=rng.uniform(-3.67,3.67),rng.uniform(-.871,.712)
        radius=rng.uniform(.621,1.941)
        q+=rng.uniform(.187,.442)*np.exp(-((x-a)**2+((v-b)*3.29)**2)/radius**2)
    q+=.054*np.sin(3*x+z*7+phase)+.046*np.cos(x*14+z*9+phase)
    q+=rng.uniform(-.073,.062,q.shape)
    if partial: q+=.473*np.exp(-((z+.15)**2))
    h=np.maximum(0.,1.-r**2.78)*q*(.39 if low else bulk)-.051
    h[[0,-1]]=-.075
    h[:,[0,-1]]=-.075
    points=np.stack([x,h,z],axis=-1)
    ids=np.arange(h.size).reshape(h.shape)
    a,b,c,d=ids[:-1,:-1],ids[1:,:-1],ids[1:,1:],ids[:-1,1:]
    return points.reshape(-1,3),np.stack([a,c,b,a,d,c],axis=-1).reshape(-1,3)


def make(name):
    key,partial=MODELS[name]
    skin,cover,floors=PLACES.get(key,(TIN,TAR,0))
    low=name=='low'
    industrial=skin==TIN
    wood=skin==TIMBER
    earth=key in ('adobe','plaza','sand')
    seed=7117+sum((i+5)*ord(c) for i,c in enumerate(name))
    rng=np.random.default_rng(seed)
    bulk=.52+.079*floors if not wood else .53
    bed,tri=substrate(partial,low,float(rng.random()*pi),rng,bulk)
    objects=[]
    # A location bias joins some fallen boards and sections into local
    # clusters while keeping free edges near the lip of the breach.
    drift=rng.uniform(-1.05,1.02)
    heading=rng.uniform(-pi,pi)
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
        yaw=heading+rng.normal(0.,.473) if kind in ('beam','panel','batten') and rng.random()<.69 else rng.uniform(-pi,pi)
        roll=.174 if kind in ('beam','panel') else .57
        q=Rotation.from_euler('yxz',[yaw,rng.uniform(-roll,roll),rng.uniform(-roll,roll)]).as_quat()
        angle=rng.uniform(-pi,pi)
        r=rng.random()**.485*cluster
        x=4.36*r*cos(angle)+drift*(1.-r)
        z=(-1.72+1.54*r*sin(angle)) if partial else 3.41*r*sin(angle)
        # Staggered deliveries reduce initial interpenetration without requiring
        # a large simulation volume. Only the final settled transforms are kept.
        y=rng.uniform(1.47,2.97)+min(1.,len(objects)*.004)
        objects.append(dict(kind=kind,layer=int(layer),tint=list(np.clip(np.array(col)*rng.uniform(.76,1.06),.13,1.)),
                            pos=[x,y,z],q=q.tolist(),mass=float(np.clip(np.prod(size)*24.,.16,4.)),
                            shape=points.tolist()))
    dust=[.728,.697,.655] if not earth else [.793,.653,.472]
    slate=[.587,.609,.647]
    beam=[.793,.637,.429] if wood else [.657,.512,.391]
    oxide=[.485,.379,.311]
    plaster=[.873,.827,.737] if not earth else [.906,.738,.546]
    iron=[.586,.605,.626]
    clay=[.753,.469,.311] if not earth else [.813,.527,.349]
    ceramic=[.636,.426,.353]
    count=.57 if partial else (.638 if low else 1.)
    # The early batches form the heavier core. Include original finishes
    # on larger wall pieces and reserve clay for courses and real bricks.
    for i in range(int((18 if not wood else 9)*count)):
        material=int(rng.choice([skin,CEMENT,skin]))
        col={TIMBER:beam,TIN:iron,CEMENT:dust,BRICK:plaster,PLASTER:plaster}.get(material,dust)
        body('slab',material,rng.uniform(.648,1.627),rng.uniform(.113,.247),rng.uniform(.394,.896),col,.827)
    for i in range(int((113 if not industrial and not wood else 62)*count)):
        w=rng.uniform(.186,.793)
        material=int(rng.choice([CEMENT,CEMENT,SOIL,PLASTER]))
        body('block',material,w,w*rng.uniform(.368,.711),w*rng.uniform(.54,1.134),
             plaster if material==PLASTER else dust,1.05)
    # A few larger pieces remain high above the loose chips.
    for i in range(int((6+floors*2)*count)):
        material=CEMENT if skin in (PLASTER,CEMENT) and floors>1 else skin
        kind='beam' if wood else 'slab'
        body(kind,material,rng.uniform(.831,1.866),rng.uniform(.127,.256),
             rng.uniform(.129,.217) if wood else rng.uniform(.462,.846),beam if wood else plaster,.912)
    for i in range(int((66 if wood else (31 if industrial else 18))*count)):
        material=STEEL if industrial or (i%4==0 and not wood) else TIMBER
        span=rng.uniform(.82,2.73) if i>2 else rng.uniform(2.56,3.2)
        body('beam',material,span,rng.uniform(.067,.137),rng.uniform(.093,.163),
             rng.choice([oxide,iron]) if material==STEEL else beam,.91)
    for i in range(int((22 if industrial else (14 if wood else 10))*count)):
        size=rng.uniform(.624,1.81)
        body('panel',cover,size,.089,size*rng.uniform(.431,.757),
             {TAR:slate,TIN:iron,SLATE:slate,TILE:ceramic}[cover],.96)
    for i in range(int((127 if wood else 163)*count)):
        if skin==BRICK and i%3!=0:
            body('brick',BRICK,rng.uniform(.136,.29),.078,.121,clay,1.112)
        elif wood and i%3!=0:
            body('batten',TIMBER,rng.uniform(.461,1.383),.052,rng.uniform(.071,.151),beam,1.089)
        else:
            material=int(rng.choice([CEMENT,PLASTER,TIMBER,BRICK,cover]))
            if material==BRICK:
                body('brick',BRICK,rng.uniform(.106,.257),.072,.124,clay,1.12)
            else:
                body('brick',material,rng.uniform(.164,.497),rng.uniform(.047,.116),
                     rng.uniform(.116,.243),beam if material==TIMBER else (ceramic if material==TILE else dust),1.13)
    for i in range(int(291*count)):
        w=rng.uniform(.072,.267)
        material=int(rng.choice([CEMENT,SOIL,PLASTER,CEMENT,cover]))
        body('block',material,w,w*rng.uniform(.378,.811),w*rng.uniform(.516,.996),
             plaster if material==PLASTER else dust,1.134)
    state=dict(_notice='[FICTIONAL] Authored rubble on a local support bed',key=key,
               skin=skin,cover=cover,seed=seed,bed=bed.tolist(),faces=tri.tolist(),partial=partial,objects=objects)
    (STAGE/(name+'.json')).write_text(json.dumps(state,separators=(',',':')))
    print(name,len(objects),'pieces')


if __name__=='__main__':
    wanted=[key for key in sys.argv[1:] if key!='pack'] or MODELS
    assert set(wanted).issubset(MODELS)
    record={'_notice':'[FICTIONAL] Per-model deposit names','profiles':MODELS}
    (STAGE/'models.json').write_text(json.dumps(record,indent=2)+'\n')
    if 'pack' in sys.argv:
        from scree import assemble
        for key in wanted: assemble(key)
    else:
        for key in wanted: make(key)
