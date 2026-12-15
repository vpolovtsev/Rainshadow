# [FICTIONAL] Rendered vehicle fittings, shape and finish are game art.
"""Rolled exterior skins, cast window reveals and seated relief on the flight models."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from shapes import Surface
from storm_detail import grid


# Sight lines of the painted cabin rails, in the same side view as plates.PROFILES.
# First set: bright sill under the glass. Second set: inset joins on the cheeks.
CREASES = {
    'falcon': ([(-4.05,.47),(-3.4,.541),(-2.35,.56),(-1.62,.61),(-.97,.62)],
               [(-4.74,.05),(-3.71,.089),(-2.86,.117),(-2.19,.16),(-1.61,.149)]),
    'chengdu': ([(-5.69,.511),(-4.87,.584),(-3.88,.68),(-3.13,.746),(-2.39,.852)],
                [(-6.53,.24),(-5.38,.27),(-4.39,.256),(-3.48,.18)]),
    'flanker': ([(-6.73,.574),(-6.11,.637),(-4.82,.671),(-3.96,.728),(-3.16,.788)],
                [(-7.94,.051),(-6.97,.19),(-5.74,.21),(-4.87,.253),(-3.99,.289)]),
    'phantom': ([(-6.3,.597),(-5.43,.674),(-4.28,.825),(-3.36,.998),(-2.32,1.19)],
                [(-5.11,.54),(-4.77,.643),(-3.18,.694),(-1.4,.675),(.28,.62)]),
    'apache': ([(-4.81,-.38),(-4.34,-.323),(-3.87,-.12),(-3.17,.047),(-2.61,.163),(-2.15,.69)],
               [(-5.37,-.75),(-4.65,-.678),(-3.61,-.689),(-2.34,-.716),(-1.19,-.667)]),
    'storm': ([(-5.38,-.338),(-5.15,-.41),(-4.53,-.382),(-3.71,.224),(-2.52,.211),(-2.11,.581)],
              [(-6.29,-.796),(-5.36,-.86),(-4.21,-.837),(-3.57,-.698),(-2.06,-.603)]),
    'hind': ([(-6.98,-.674),(-6.18,-.543),(-5.49,-.466),(-4.76,-.095),(-4.05,.452)],
             [(-4.15,-.619),(-3.48,-.62),(-2.,-.604),(-1.18,-.604),(-.78,-.542)]),
    'cobra': ([(-6.,-.177),(-5.28,-.081),(-4.55,.062),(-3.52,.219),(-3.21,.36)],
              [(-5.96,-.523),(-5.14,-.506),(-4.36,-.397),(-3.38,-.326),(-2.88,-.328)])
}
DARK = (42, 45, 43)
EDGE = (164, 159, 138)


def spanwise(name, parts):
    # Long almost straight lines used to meet the horizon like ruler edges.
    # Bend both surfaces together; the centreline and cabin stay fixed.
    if name not in ('falcon','chengdu','flanker','phantom'):
        return
    base, tip, lift, rake = {
        'falcon': (1.62,5.19,.147,.076), 'chengdu': (1.63,4.91,.232,-.106),
        'flanker': (1.97,7.21,.176,-.118), 'phantom': (3.68,5.8,.294,.086)
    }[name]
    for part in parts:
        if part.finish != 'skin':
            continue
        x,y,z=np.moveaxis(part.xyz,-1,0)
        t=np.clip((abs(x)-base)/(tip-base),0.,1.)
        y += t*t*(lift+rake*t)


def shoulders(name, parts, trim):
    # New tapered, soft-cornered outer jackets, over the donors' rectangular
    # shoulders. Each run is a continuous loft from the cheek to its aft hem.
    if name == 'apache':
        rows = [(-1.11,.91,.619,.037,.036),(-.98,.92,.637,.231,.221),
                (-.801,.948,.653,.389,.352),(-.582,.96,.67,.458,.409),
                (-.09,.97,.686,.478,.433),(.93,.952,.68,.45,.412),
                (1.474,.924,.622,.412,.372),(1.667,.91,.605,.37,.334),
                (1.75,.897,.596,.304,.287),(1.783,.879,.593,.04,.037)]
        power, bands = .67, (-.735,-.562,.524,1.374,1.552)
    else:
        rows = [(-2.65,1.216,.647,.041,.026),(-2.575,1.218,.65,.244,.211),
                (-2.385,1.187,.653,.402,.316),(-2.126,1.14,.65,.542,.484),
                (-1.765,1.105,.625,.64,.55),(-1.286,1.091,.609,.695,.576),
                (-.371,1.053,.596,.724,.562),(.539,1.058,.58,.666,.5),
                (.91,1.084,.568,.581,.446),(1.07,1.063,.553,.473,.374),
                (1.155,1.05,.553,.359,.292),(1.184,1.05,.548,.038,.032)]
        power, bands = .81, (-2.338,-1.825,-.652,.704,1.042)
    a=np.asarray(rows)
    profile=PchipInterpolator(a[:,0],a[:,1:])
    for part in parts:
        if part.finish != 'skin':
            continue
        x,y,z=np.moveaxis(part.xyz,-1,0)
        w=np.clip((abs(x)-.61)/.36,0.,1.)*np.clip((y-.018)/.14,0.,1.)
        w*=np.interp(z,[a[0,0]-.12,a[0,0]+.21,a[-1,0]-.1,a[-1,0]+.15],[0.,1.,1.,0.])
        x *= 1.-.112*w
        y += (.63-y)*w*.214
    def jacket(z,theta):
        centre,y,r,h=np.moveaxis(profile(z),-1,0)
        def bend(x):
            return np.sign(x)*np.abs(x)**power
        return np.stack(np.broadcast_arrays(centre+r*bend(np.cos(theta)),y+h*bend(np.sin(theta)),z),axis=-1)
    stations=np.unique(np.r_[a[:,0],bands,np.linspace(a[1,0],a[-2,0],13)])
    angle=np.arange(24)*np.pi/12
    rings=jacket(stations[:,None],angle[None,:])
    panels=grid(rings)
    # Lit edge at the outside of each cuff with a recessed, dark rolled return.
    for sign in (-1,1):
        side=np.array([sign,1,1])
        p=(panels[:,::-1] if sign<0 else panels)*side
        parts.append(Surface(p,'skin',np.full(p.shape[:2],1.045,'f')))
        for edge in (rings[0],rings[-1]):
            cap=edge*side
            trim.add(np.stack((cap,np.roll(cap,-1,0),np.broadcast_to(cap.mean(0),cap.shape)),axis=1),DARK)
        for n,z in enumerate(bands):
            arc=jacket(z,np.linspace(-1.74,1.81,18))*side
            trim.tube(arc,.019 if n in (0,4) else .012,DARK)
            trim.tube(arc+[0,.005,.021],.008,EDGE)
        for angle in (-.43,.49):
            rail=jacket(stations[2:-2],angle)*side
            trim.tube(rail,.013,DARK)
            trim.tube(rail+[.005*sign,.015,0],.007,EDGE)
        # Shallow oval appliqué with an inset border on the convex paint.
        z=.095 if name=='apache' else -.233
        theta=np.linspace(0,2*np.pi,21)
        ring=jacket(z+.22*np.cos(theta),.326*np.sin(theta))*side
        trim.tube(ring,.016,(59,62,53))
        trim.tube(ring+[.009*sign,.012,0],.008,(168,157,127))
        for pt in ring[:-1:5]:
            trim.form(pt+[.016*sign,0,0],[.014,.022,.022],EDGE,.86,6)


def emboss(name, parts, trim):
    """Project the two reveals onto real donor surfaces. Break at occlusions
    instead of stretching a glowing rail across a gap or an open window.
    """
    triangles=np.vstack([q.xyz for q in parts if q.finish=='skin'])
    profiles=CREASES[name]
    lo,hi=triangles[:,:,2].min(1),triangles[:,:,2].max(1)
    triangles=triangles[(hi>min(line[0][0] for line in profiles))&(lo<max(line[-1][0] for line in profiles))]
    origin=triangles[:,0]
    b,c=triangles[:,1]-origin,triangles[:,2]-origin
    det=b[:,2]*c[:,1]-b[:,1]*c[:,2]
    inverse=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1.e-8)
    def outer(z,y,s):
        dz,dy=z-origin[:,2],y-origin[:,1]
        u=(dz*c[:,1]-dy*c[:,2])*inverse
        v=(dy*b[:,2]-dz*b[:,1])*inverse
        hit=(inverse!=0)&(u>=0)&(v>=0)&(u+v<=1.)
        x=s*(origin[:,0]+u*b[:,0]+v*c[:,0])
        if not hit.any():
            return np.nan
        return np.max(x[hit])

    for index,profile in enumerate(profiles):
        z,y=np.asarray(profile).T
        steps=np.linspace(z[0],z[-1],int((z[-1]-z[0])/.084)+1)
        curve=PchipInterpolator(z,y)(steps)
        for s in (-1.,1.):
            depth=np.array([outer(z,y,s) for z,y in zip(steps,curve)])
            valid=(depth>.14)&(depth<1.6)
            points=np.stack((s*depth,curve,steps),axis=1)
            cuts=(abs(np.diff(depth))>.132)|~valid[:-1]|~valid[1:]
            for line in np.split(points,np.flatnonzero(cuts)+1):
                if len(line)<4:
                    continue
                base=line+[.004*s,0.,0.]
                trim.tube(base,.023 if index==0 else .014,DARK)
                trim.tube(base+[.009*s,.014,0.],.012 if index==0 else .007,EDGE)
                if index==0:
                    for p in base[4::7]:
                        trim.form(p+[.022*s,0,0],[.009,.017,.023],(111,105,86),.82,6)
                elif len(base)>=20:
                    # Cast pull with a visible gap to the recessed shadow line.
                    for n in range(6,len(base)-4,17):
                        grip=base[n:n+4]+s*np.array([[0,0,0],[.056,0,0],[.056,0,0],[0,0,0]])
                        trim.tube(grip,.021,(57,56,50))
                        trim.tube(grip[1:3]+[0,.014,0],.012,EDGE)
