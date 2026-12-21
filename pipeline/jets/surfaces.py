"""[FICTIONAL] Give each moving surface a rigid transform and true triangle picking.

Clip against half planes in the bind pose. The same positions and texture
coordinates feed the articulation, wear and breakaway builds. A moved
section is an ordinary Godot mesh and casts its own moving shadow.
"""
from dataclasses import dataclass
from carrier import *
from metalwork import X, UP, Z, WHITE
sys.path.append(str(ROOT/'pipeline/airloss'))
from saw import clip

@dataclass
class Control:
    name:str
    pivot:np.ndarray
    axis:np.ndarray
    response:tuple   # pitch, roll, yaw, speed brake
    planes:list
    part:object=None


def layout(name):
    controls=[]
    def region(tag,pivot,axis,gains,planes):
        controls.append(Control(tag,np.array(pivot),unit(np.array(axis)),gains,
             [(np.asarray(d,'f'),float(t),.0) for d,t in planes]))
    for s in (-1.,1.):
        key='L' if s<0. else 'R'
        x=X*s
        if name=='falcon':
            region('Stab'+key,x*1.189-UP*.047+Z*5.834,X-.155*s*UP+.064*s*Z,
                    (-.199,-s*.093,.0,.0),[(x,1.178),(Z,4.57),(-UP,-.196)])
            region('Roll'+key,x*1.17+UP*.059+Z*2.886,X-.015*s*UP,
                    (.043,-s*.213,.0,.076),[(x,1.177),(-x,-3.698),(Z,2.878),(-Z,-3.631),
                    (UP,-.022),(-UP,-.24)])
            for j in [-1.,1.]:
                tag=('Upper' if j>0. else 'Lower')+key
                region(tag,x*.991-UP*.038+Z*6.014,X,
                       (.0,.0,.0,-j*.741),[(x,.76),(-x,-1.216),(Z,6.04),
                       (UP*j,-.037*j),(-UP*j,-.513+.037*j)])
        elif name=='chengdu':
            region('Canard'+key,x*.691+UP*.337-Z*2.194,X+s*.102*UP+s*.5*Z,
                   (.201,-s*.046,.0,.043),[(x,.78),(UP,.19),(-Z,.877)])
            region('Inboard'+key,x+Z*4.012-UP*.502,X-.063*s*UP-.036*s*Z,
                   (-.212,-s*.063,.0,.086),[(x,1.227),(-x,-2.894),(Z+x*.036,4.049),
                   (-Z,-5.183),(UP,-.868),(-UP,.265)])
            region('Roll'+key,x*2.9-UP*.621+Z*4.215,X-.026*s*UP+.073*s*Z,
                   (-.115,-s*.194,.0,-.04),[(x,2.894),(-x,-4.716),(Z-x*.073,4.003),
                   (UP,-.937),(-UP,.31)])
        elif name=='flanker':
            region('Stab'+key,x*1.77-UP*.442+Z*7.379,X+s*Z*.12,
                   (-.219,-s*.092,.0,.0),[(x,1.746),(-x,-5.075),(Z,5.528),
                   (-UP,.293),(UP,-.639)])
            region('Roll'+key,x*2.38+UP*.055+Z*4.184,X-.013*s*UP+.346*s*Z,
                   (.067,-s*.203,.0,.037),[(x,2.492),(-x,-6.85),(Z-.346*x,3.36),
                   (UP,-.174),(-UP,-.247)])
            region('Rudder'+key,x*2.153+UP*.198+Z*6.417,UP+.289*Z,
                   (.0,-.043,-.195,-s*.115),[(x,1.919),(-x,-2.341),
                    (Z-UP*.289,6.38),(UP,.224),(-UP,-2.392)])
        else:
            region('Stab'+key,x*.312+UP*.873+Z*7.469,X-.51*s*UP+s*Z*.398,
                   (-.222,-s*.082,.0,.0),[(x,.239),(-x,-2.776),(Z-x*1.012,6.351),
                   (UP+x*.509,.776),(-UP-x*.509,-1.31)])
            region('Inboard'+key,x*1.4-UP*.434+Z*2.722,X+s*Z*.216,
                   (.014,.0,.0,.221),[(x,1.368),(-x,-2.691),(Z-x*.216,2.419),
                   (-Z,-4.306),(UP,-.52),(-UP,.297)])
            region('Roll'+key,x*2.7-UP*.403+Z*3.17,X+s*.231*Z,
                   (.0,-s*.214,.0,.044),[(x,2.691),(-x,-4.203),(Z-x*.231,2.551),
                   (-Z,-4.39),(UP,-.538),(-UP,.283)])
    if name!='flanker':
        y,z,rise,top={'falcon':(.846,5.644,.591,2.923),
                      'chengdu':(1.179,6.979,.391,2.859),
                      'phantom':(1.431,8.117,.347,2.855)}[name]
        region('Rudder',[.0,y,z],UP+Z*rise,(.0,-.039,-.247,.0),
               [(UP,y),(-UP,-top),(Z-UP*rise,z-y*rise),(X,-.159),(-X,-.159)])
    return controls


def as_skin(data):
    a,b,c=data[:,:,:3].transpose(1,0,2)
    keep=np.linalg.norm(np.cross(b-a,c-a),axis=1)>1.e-8
    pts=data[keep].reshape(-1,11)
    values,ids=np.unique(pts,axis=0,return_inverse=True)
    geom=Panel(values[:,:3],unit(values[:,3:6]),values[:,6:8],ids.reshape(-1,3),0)
    result=Skin()
    result.donor(geom,values[:,8:11])
    return result


def divide(m):
    def sheet(group):
        parts,shades=zip(*group)
        p=merged(parts)
        return np.c_[p.position,p.normal,p.uv,np.vstack(shades)].astype('f')[p.faces]
    mapped={}
    for p,c in zip(m.skin.parts,m.skin.colours):
        mapped.setdefault(getattr(p,'control','main'),[]).append((p,c))
    raw=sheet(mapped.pop('main'))
    for hinge in layout(m.name):
        # Only visit triangles touching the bounding prism. Crossing
        # faces are split at the joint, never stretched by animation.
        if hinge.name in mapped:
            portion=sheet(mapped.pop(hinge.name))
        else:
            region=np.ones(len(raw),bool)
            for d,k,_ in hinge.planes:
                region&=(raw[:,:,:3]@d>k).any(1)
            portion=raw[region]
            fixed=[raw[~region]]
            for plane in hinge.planes:
                stay,portion,_=clip(portion,plane)
                fixed.append(stay)
            raw=np.concatenate(fixed)
        assert len(portion)>6,(m.name,hinge.name,len(portion))
        if hinge.name.startswith(('Upper','Lower')):
            # Close the brakes that are open in the imported parking pose.
            sign=1. if hinge.name.startswith('Upper') else -1.
            r=spin('x',sign*.514)
            portion[:,:,:3]=(portion[:,:,:3]-hinge.pivot)@r.T+hinge.pivot
            portion[:,:,3:6]=portion[:,:,3:6]@r.T
        hinge.part=as_skin(portion)
        m.joints[hinge.name]=hinge
    assert not mapped, list(mapped)
    m.skin=as_skin(raw)
    return m


def rigging(folder):
    lines=['[gd_resource type="Resource" format=3]','','[resource]']
    from turbine import PIPES
    for i,n in enumerate(NAMES):
        x,y,start,end,r,_=PIPES[n]
        lines.append(f'metadata/engine{i} = Vector4({x}, {y}, {start}, {end})')
        lines.append(f'metadata/ring{i} = {r}')
        tags=[]
        for h in layout(n):
            tags.append(h.name)
            values=', '.join(f'{s:.7g}' for s in (*h.pivot,*h.axis,*h.response))
            lines.append(f'metadata/p{i}{h.name} = PackedFloat32Array({values})')
        roster=', '.join('"'+a+'"' for a in tags)
        lines.append(f'metadata/group{i} = PackedStringArray({roster})')
    (folder/'linkage.tres').write_text('\n'.join(lines)+'\n',encoding='ascii',newline='\n')
