"""[FICTIONAL] Rainshadow field kit, work crews, scaffolding and occupied lots.
Build with python -B pipeline/fieldwork.py. No runtime generator or network access.
"""
from math import pi, sin, cos, atan2
import sys
import numpy as np
from scipy.spatial.transform import Rotation
from fieldkit import (Batch, rgb, STEEL, ZINC, BLACK, WOOD, RED, CREAM, CLOTH,
                      METAL, CANVAS, OAK, PAINT, SHALE, GOLD, ROPE, ORANGE)
from drape import cloth_grid, satchel, WEB, KHAKI, MOSS
from workshop import hamper
from carpentry import timber, scaffold, stations
from workwear import ppe


def _soft_corners(profile,variant):
    """Roll tight corners in the silhouette, including inward corners.
    Keep the short edges between reversals to preserve negative space."""
    points=[]
    for j,c in enumerate(profile):
        p=np.array(c)
        a=np.array(profile[j-1])-p
        b=np.array(profile[(j+1)%len(profile)])-p
        u,v=np.linalg.norm(a),np.linalg.norm(b)
        radius=min(.35*min(u,v),.014+.003*sin(1.66*j+.57*variant))
        for f in [0.,.32,.68,1.]:
            points.append(p+radius*(a/u*(1.-f)**2+b/v*f*f))
    return np.stack(points)


def _close_silhouette(shape):
    # The bevel changes the outline enough to invert thin triangles.
    # Triangulate the inset after rolling both sides inwards.
    def signed(a,b,c):
        v,w=b-a,c-a
        return v[0]*w[1]-w[0]*v[1]
    ids=list(reversed(range(len(shape))))
    faces=[]
    while len(ids)>2:
        # Prefer short diagonals so shading follows local changes in depth.
        start=shape[ids]
        span=np.roll(start,1,axis=0)-np.roll(start,-1,axis=0)
        for i in np.argsort(np.sum(span*span,axis=1),kind='stable'):
            tri=[ids[i-1],ids[i],ids[(i+1)%len(ids)]]
            x,y,z=shape[tri]
            if signed(x,y,z)<=0: continue
            if any(min(signed(x,y,shape[k]),signed(y,z,shape[k]),signed(z,x,shape[k]))>=0 for k in ids if k not in tri):
                continue
            faces.append(tri)
            ids.pop(i)
            break
        else: raise ValueError('outline cannot close')
    return faces


def _enamel_curve(a,shape,depth,color):
    """Roll the edge of an existing illustration. The back and face share
    one contour. Vary highlight width along it as on a worn cast prop."""
    v=np.roll(shape,-1,axis=0)-shape
    v/=np.linalg.norm(v,axis=1,keepdims=True)
    edge=v[:,[1,0]]*[1,-1]
    prev=np.roll(edge,1,axis=0)
    inset=(edge+prev)/np.maximum(.35,1+np.sum(edge*prev,axis=1,keepdims=True))
    width=depth*np.interp(shape[:,0],[-.47,-.34,-.30,.07,.235,.315,.4],
        [.145,.18,.394,.46,.252,.438,.42])
    width*=np.interp(shape[:,1],[-.18,-.08,-.04,.022,.068],[.78,.91,.96,1.,.83])
    lengths=np.linalg.norm(np.roll(shape,-1,axis=0)-shape,axis=1)
    bevel=np.minimum(width*.38,np.minimum(.0053,1.04*np.minimum(lengths,np.roll(lengths,1))))
    faces=_close_silhouette(shape+inset*bevel[:,None])
    last=None
    for t,turn,shade in [(-1,1,.96),(-.96,.39,1.24),(-.79,.05,.79),
                         (.79,.05,.73),(.96,.39,1.37),(1,1,.96)]:
        loop=np.c_[shape+inset*bevel[:,None]*turn,width*t]
        if last is not None:
            a.loft(last[::-1],loop[::-1],color*shade)
        if abs(t)==1:
            indices=np.asarray(faces)[:,::int(t)]
            tri=loop[indices]
            normals=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
            if not (normals[:,2]*t>0.).all(): raise ValueError('inverted face')
            surface=np.zeros_like(loop)
            for column in indices.T: np.add.at(surface,column,normals)
            surface/=np.linalg.norm(surface,axis=1,keepdims=True)
            for face in indices:
                a.face(loop[face],color)
                a.parts[-1].normal=surface[face]
        last=loop
    a.mark(5)


def _woven_arc(a,shade,points):
    """A double-layer cloth strip with rounded cords on the two edges.
    UV2.x follows arc time for continuous motion between its fixed ends."""
    from scipy.interpolate import CubicSpline
    curve=CubicSpline(np.linspace(0,1,len(points)),points,bc_type='natural')
    t=np.linspace(0.,1.,29)
    points=curve(t)
    tangents=curve(t,1)
    tangents/=np.linalg.norm(tangents,axis=1,keepdims=True)
    edge=np.cross(tangents,[0.,0.,1.])
    edge/=np.linalg.norm(edge,axis=1,keepdims=True)
    normal=np.cross(edge,tangents)
    width=.0117+.0006*np.sin(t*13.)
    strips=[]
    for u,h in [(-1,0),(-.94,.0015),(-.84,.0019),(-.79,.0011),(0,.0002),
                (.79,.0011),(.84,.0019),(.94,.0015),(1,0),(1,-.002),(-1,-.002)]:
        strips.append(points+edge*(width*u)[:,None]+h*normal)
    for i in range(1,len(t)):
        for j,track in enumerate(strips):
            left=strips[j-1]
            factor=[.53,.84,1.3,.77,1.,.91,.78,1.27,.97,.53,.71][j]
            a.face([left[i-1],left[i],track[i],track[i-1]],shade*factor)
            a.tags.append(np.c_[np.full(4,6.),[t[i-1],t[i],t[i],t[i-1]],np.full(4,2.)])
    a.last=len(a.parts)


def carry(variant):
    # A single decorative carry silhouette in chest coordinates. No animation
    # channels, separate functional components or connection to gameplay.
    a=Batch()
    color=[rgb('393b36'),rgb('504f3b'),rgb('31332e'),rgb('483e33')][variant]
    broad=[.073,.079,.069,.076][variant]
    tone=rgb(['827257','696442','555343','795944'][variant])
    profile=[(-.477,.011),(-.477,.044),(-.325,.045),(-.304,.071),(.082,.071),
             (.12,.052),(.263,.042),(.286,.068),(.375,.057),(.377,-.074),
             (.285,-.067),(.24,-.019),(.105,-.027),(.136,-.142),(.091,-.15),
             (.044,-.058),(-.053,-.059),(-.078,-.172),(-.165,-.161),(-.14,-.035),
             (-.302,-.038),(-.342,.007)]
    _enamel_curve(a,_soft_corners(profile,variant),broad,color)
    # [FICTIONAL] Layered graphic relief and chipped lacquer. Raised ribs
    # catch light, the fabric sides wrap around the original solid silhouette.
    warm=rgb(['625545','61594b','393f42','6b5142'][variant])
    matte=rgb(['353b3a','4f5144','373c41','51453a'][variant])
    a.case((-.034,.013,0),(.503,.087,broad*.9),matte,.013)
    a.case((.142,.027,0),(.241,.042,broad*.69),color*.8,.009)
    a.case((.039,.088,0),(.11,.053,broad*.71),BLACK,.015)
    a.case((.029,.116,0),(.102,.008,broad*.76),matte,.003)
    for side in (-1,1):
        z=side*broad*.466
        a.case((-.002,.02,z),(.205,.059,.009),color*1.12,.004)
        a.case((.303,.016,z*.91),(.076,.065,.009),warm*.92,.004)
        for j in range(3):
            a.case((-.051+.033*j,.008,side*(abs(z)+.005)),(.025,.012,.004),matte*.51,.0018)
        for x in [-.084,.086,.296]:
            a.rod((x,.031,z*.8),(x,.031,z+side*.006),.004,STEEL*.69,8)
        for k in range(4):
            x=.1096+.006*k
            a.case((x,-.066-.014*k,side*.026),(.041,.008,.004),matte,.0018)
        a.case((-.105,-.067,side*.027),(.063,.105,.01),matte*.811,.004)
        for k in range(2):
            a.beam((-.125+.035*k,-.147,side*.024),(-.101+.035*k,-.063,side*.031),.006,.006,color*.94)
    a.mark(5)
    for side in [-1,1]:
        z=side*(broad*.46+.005)
        a.case((-.221,.012,z),(.16,.065,.012),tone*.65,.005)
        a.case((-.221,.015,z+side*.007),(.139,.048,.006),tone*.86,.0027)
        for j in range(8):
            x=-.282+j*.018
            a.beam((x,-.014,z+side*.008),(x-.004,.044,z+side*.008),.008,.004,tone*.61)
    a.mark(CANVAS)
    _woven_arc(a,WEB*.65+.41*tone,[(.294,.055,.029),(.257,.101,.075),
        (.205,.197,.141),(.126,.23,.179),(.045,.204,.176),(-.077,.159,.131),
        (-.197,.108,.061),(-.257,.03,.037),(-.267,-.011,.043)])
    a.save('carry%d'%variant,4.)


def scout():
    # [FICTIONAL] Printed paper faces the reader (+Z). The outside is a
    # fabric wrap with reinforced corners, a spine and a small closing loop.
    a=Batch()
    for s in [-1,1]:
        tilt=Rotation.from_euler('y',-s*.116).as_matrix()
        center=np.array([.11*s,0.,0.])
        def at(x,y,z): return center+tilt@np.array([x,y,z])
        a.case(center,(.221,.282,.013),WEB,.005,tilt)
        a.case(at(0.,0.,-.007),(.199,.26,.006),KHAKI*.71,.003,tilt)
        for y in [-.127,.127]:
            a.case(at(0.,y,-.012),(.204,.006,.004),WEB*.6,.001,tilt)
        for x in [-.102,.102]:
            a.case(at(x,0.,-.012),(.007,.25,.004),WEB*.52,.001,tilt)
        for y in [-.11,.11]:
            a.case(at(s*.086,y,-.012),(.037,.042,.005),CLOTH,.002,tilt)
        if s>0:
            a.case(at(-.04,-.023,-.013),(.014,.212,.005),MOSS*.68,.001,tilt)
            a.case(at(-.04,.065,-.017),(.021,.012,.005),ZINC*.41,.001,tilt)
        a.case(at(0.,0.,.008),(.211,.267,.004),CREAM*.9,.0015,tilt)
        # Small irregular folds, shaded fields and a winding strip of blue.
        x,y=np.meshgrid(np.linspace(-.104,.104,34),np.linspace(-.132,.132,39),indexing='ij')
        z=.012+.0018*np.sin(40*x+7*y)**2+.0013*np.abs(np.sin(29*y))+.002*np.cos(34*y)*(x/.104)**6
        xyz=np.stack([x,y,z],-1)@tilt.T+center
        cloth_grid(a,xyz,CREAM,1.)
        u=x+.11*s
        colour=np.where((np.cos(49*u+np.sin(y*16))+np.sin(29*y+11*u)>.52)[...,None],
                        rgb('a6b191'),rgb('dfd7b8'))
        water=np.abs(y+.067*np.sin(u*22)+.009*np.sin(88*u))<.005
        colour[water]=rgb('709697')
        colour[(np.arange(x.shape[0])[:,None]%8==1)|(np.arange(x.shape[1])%10==1)]*=.69
        colour[(np.abs(x)>.096)|(np.abs(y)>.122)]=CREAM
        a.colours[-1]=colour.reshape(-1,3)
    a.rod((0.,-.141,-.013),(0.,.141,-.013),.011,rgb('524b37'),8)
    a.mark(CANVAS)
    a.save('folio',4.)


def rollpack():
    a=Batch()
    from drape import roll
    roll(a,a,(.0,.02,.0),.612,.118,rgb('4e5944'),0.)
    a.mark(CANVAS)
    for s in (-1.,1.):
        a.case((s*.167,.00,.083),(.042,.105,.046),KHAKI,.008)
        a.case((s*.167,-.039,.1),(.033,.027,.019),STEEL,.004)
    a.save('roll',3.)
    a=Batch()
    a.case((0,-.041,0),(.503,.284,.261),rgb('706b46'),.022)
    a.case((0,.056,0),(.511,.098,.271),rgb('82784e'),.017)
    for sign in (-1,1):
        a.case((.17*sign,-.052,0),(.038,.296,.278),WEB,.005)
        a.case((.17*sign,.016,-.143),(.046,.052,.016),STEEL,.004)
        a.case((.17*sign,.01,-.154),(.02,.032,.012),SHALE,.003)
    a.case((.0,-.076,-.133),(.172,.057,.01),rgb("bfb181"),.003)
    for j in range(7):
        a.case((.016*(j-3),-.077,-.141),(.011,.025,.007),WEB,.003)
    a.mark(PAINT)
    a.save("case",3.)


def baggage(medic):
    a=Batch()
    if medic:
        satchel(a,a,(0,-.163,.0),(.395,.235,.219),rgb('7e4330'),0.,0.)
        a.mark(CANVAS)
        for x in (-.114,.114):
            a.case((x,-.163,-.115),(.03,.209,.012),CREAM,.003)
        for s in (-1,1):
            a.beam((0,-.106,-.124),(.059*s,-.178,-.124),.021,.012,CREAM)
    else:
        a.case((0,-.151,0),(.403,.217,.229),WEB,.023)
        a.case((0,-.096,0),(.418,.082,.238),rgb('bd8126'),.014)
        for sign in (-1,1):
            a.case((.143*sign,-.159,0),(.036,.226,.245),SHALE,.006)
            a.case((.143*sign,-.114,-.132),(.03,.063,.016),ZINC,.004)
        a.case((0,-.159,-.117),(.116,.045,.011),CREAM,.003)
        a.case((0,-.159,-.124),(.089,.026,.008),WEB,.002)
    a.mark(PAINT)
    for x in [-.087,.087]:
        a.rod((x,-.083,0),(x,0,0),.011,BLACK,7)
    a.rod((-.087,0,0),(.087,0,0),.016,BLACK,9)
    a.save('aid' if medic else 'toolbox',4.)


def supplies():
    a=Batch()
    for y in [.023,.138]:
        for i in range(5):
            a.case((0.,y,(i-2)*.195),(1.39,.038,.174),WOOD*(.82+i*.044),.004)
    for x in (-.528,0.,.528):
        a.case((x,.079,.0),(.136,.088,1.),WOOD*.71,.008)
    a.mark(OAK,.001,.974)
    rng=np.random.default_rng(438)
    for row in range(4):
        for i in range(4):
            p=(rng.uniform(-.026,.026),.195+.063*row,(i-1.5)*.209)
            a.case(p,(1.91,.059,.2),WOOD*rng.uniform(.77,1.12),.004)
        a.mark(OAK,.004,.873-row*.151)
    for j in range(3):
        x=.167+.386*j
        a.rod((x,.023,1.024),(x,.615,1.024),.176,RED if j==2 else ZINC,11)
        for y in [.133,.46,.605]:
            a.rod((x,y,1.024),(x,y+.019,1.024),.182,SHALE,12)
    a.mark(PAINT,.015,.941)
    for j in range(2):
        hamper(a,(-.571,.195+j*.374,1.024),(.752,.347,.557),KHAKI*.86)
        a.mark(OAK,.012,.728-j*.247)
    a.save('pallet')


def sacks():
    # [FICTIONAL] The visual courses fill one bag at a time. Slumped corners,
    # fabric highlights, folds and loose ends follow the flood relief studies.
    a=Batch()
    rng=np.random.default_rng(835)
    for layer in range(4):
        count=5-layer%2
        for i in range(count):
            length=.674
            center=(i-(count-1)*.5)*length+rng.uniform(-.018,.018)
            angle=rng.uniform(-.113,.113)
            flip=1 if rng.integers(2) else -1
            phase=rng.uniform(0.,6.)
            u=np.array([-1.,-.974,-.93,-.831,-.71,-.56,-.32,-.095,.13,.38,.56,.73,.861,.954,1.])[:,None]
            v=np.arange(16)[None,:]*(2*pi/16)
            # One end is gathered, the other is a turned and sewn edge.
            neck=np.clip((u-.64)/.36,0.,1.)
            base=np.clip((-u-.65)/.35,0.,1.)
            radius=np.maximum(.041,1.-u**6)**.305
            pinches=1.-.19*np.sin(v*5+phase+u*4)**4*(base+neck)
            fold=np.sin(u*13.+v*1.89+phase)
            wrinkle=np.sin(22.*u-4*v+phase)
            x=(u*length*.534+(.002+.018*(base+neck))*np.sin(3*v+phase))*flip
            y=np.sin(v)*radius*pinches*.126*(1.-.73*base**2-.35*neck)
            y+=.0063*fold+.006*wrinkle-.034*neck+.017*base+.016*np.sin(u*3.+phase)
            z=np.cos(v)*(.217*radius*pinches*(1.-neck*.592)+.138*base**2)
            z+=.011*fold+.008*np.cos(17*u+4*v+phase)+.016*np.sin(12*u+phase)*(neck+base)
            rotation=Rotation.from_euler('yx',[angle, rng.uniform(-.105,.105)]).as_matrix()
            pos=[center,.078+layer*.204,.031*layer+rng.uniform(-.036,.036)]
            xyz=np.stack([x,y,z*flip],axis=2)@rotation.T+pos
            dye=rng.choice([WEB,KHAKI*.82,MOSS,CLOTH,rgb('777862'),rgb('697064')])
            shading=1.+.17*wrinkle-.066*np.sin(u*32+phase+v*3)**2-.12*(base+neck)
            cloth_grid(a,xyz,dye,shading,True)
            for front in [0,8]:
                edge=xyz[:,front]
                sign=1 if front==0 else -1
                strip=np.stack([edge+[0.,.008,0.],edge+[0.,-.002,.009*flip*sign],edge+[0.,-.009,0.]],1)
                cloth_grid(a,strip,dye*.76,np.array([[.92,1.36,.66]]))
            top=xyz[-1].mean(0)
            a.rod(top,top+[.022*flip,.009,0.],.026,ROPE*.79,6)
            # Stitched lips at both ends, including the bit of slack over the knot.
            for j in [0,-1]:
                rim=xyz[j]
                c=rim.mean(0)
                edge=rim-c
                out=.012 if j==0 else .081
                final=c+edge*[.3,.14,1.11]+np.array([(-1 if j==0 else 1)*flip*out,.001 if j==0 else -.025,.004])
                if j==-1: final[:,2]+=np.sin(v[0])*.048
                cloth_grid(a,np.stack([rim,final]),dye*.9,1.,True)
                a.face([final[0],final[4],final[8],final[12]],dye*.68)
            a.mark(CANVAS,layer*.225+i*.035,1.5)
    a.save('parapet')

if __name__=='__main__':
    if '--joinery' in sys.argv:
        ppe()
        timber()
        scaffold()
        stations()
        raise SystemExit
    for v in range(4): carry(v)
    if '--carried' in sys.argv: raise SystemExit
    ppe()
    scout()
    rollpack()
    baggage(True)
    baggage(False)
    timber()
    scaffold()
    stations()
    supplies()
    sacks()
