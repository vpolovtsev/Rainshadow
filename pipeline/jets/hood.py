"""[FICTIONAL] Clear, open-bottom canopies and coamings.

The stations follow the opening in each mesh. The left and right sill share
the same curved lip. Glass bends away from the sightline and meets solid
seals. Frames cast shadows onto the seats and are visible from inside.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from carrier import rgb, spin, unit, axis, BOOT, PIT, LENS, FRAME, PIN
from metalwork import curved, cover, hose, X, UP, Z, WHITE, INK, tube

# Z, height of cockpit sill, half width, height of canopy crown
SHAPES={
    'falcon':[
        (-4.76,.514,.018,.537),(-4.62,.515,.176,.642),(-4.32,.532,.308,.868),
        (-3.93,.557,.386,1.079),(-3.53,.59,.397,1.188),(-3.13,.628,.397,1.231),
        (-2.73,.679,.375,1.219),(-2.41,.713,.355,1.191),(-2.255,.734,.337,1.164)],
    'chengdu':[
        (-5.98,.684,.076,.716),(-5.74,.692,.271,.873),(-5.27,.704,.398,1.175),
        (-4.91,.72,.445,1.327),(-4.44,.763,.464,1.411),(-4.04,.822,.451,1.399),
        (-3.59,.883,.406,1.334),(-3.22,.928,.354,1.243),
        (-2.99,.951,.315,1.168),(-2.63,.981,.249,1.103)],
    'flanker':[
        (-6.92,.578,.064,.606),(-6.64,.559,.327,.771),(-6.13,.586,.435,1.083),
        (-5.74,.61,.479,1.24),(-5.28,.664,.513,1.362),(-4.92,.73,.513,1.375),
        (-4.54,.79,.489,1.341),(-4.15,.856,.463,1.28),(-3.68,.936,.433,1.202),
        (-3.47,.975,.407,1.149)],
    'phantom':[
        (-6.58,.331,.05,.362),(-6.34,.355,.197,.48),(-5.84,.418,.325,.761),
        (-5.458,.496,.373,.976),(-5.19,.561,.389,1.097),(-4.794,.68,.4,1.223),
        (-4.36,.794,.392,1.309),(-4.063,.85,.389,1.35),(-3.815,.91,.385,1.369),
        (-3.44,.991,.38,1.397),(-2.943,1.064,.374,1.409),(-2.43,1.136,.348,1.403)]
}
BOWS={
    'falcon':((-2.381,.047,-.101),),
    'chengdu':((-5.184,.063,.295),(-3.009,.054,-.18)),
    'flanker':((-5.817,.062,.308),(-3.796,.054,-.061)),
    'phantom':((-5.419,.066,.272),(-4.296,.061,-.081),(-3.978,.135,-.048),
               (-3.834,.048,.051),(-2.574,.092,.023))
}

def profile(name):
    stations=np.array(SHAPES[name])
    return PchipInterpolator(stations[:,0],stations[:,1:],axis=0)


def arch(curve,z,angle,drop=.0,scale=1.):
    h,w,peak=np.moveaxis(curve(z),-1,0)
    # Narrow the opening a little below the widest part of the bubble.
    t=np.cos(angle)
    x=np.sin(angle)*(w*scale-drop)*(1.+t*.18)
    y=h+t*(peak-h-drop)
    return np.stack(np.broadcast_arrays(x,y,z),axis=-1)


def canopy(m):
    curve=profile(m.name)
    ends=curve.x[[0,-1]]
    sweep=np.linspace(-np.pi*.5,np.pi*.5,31)
    z=np.linspace(*ends,65)
    points=arch(curve,z[:,None],sweep)
    curved(m.glass,points,LENS,invert=True,loop=False)
    colour=rgb(['383c40','575e62','656d71','555444'][
        ('falcon','chengdu','flanker','phantom').index(m.name)])
    # Each bow has an inner edge visible from the seat. The cut faces
    # return to the felt seal rather than ending on a zero-thickness plane.
    for centre,width,rake in BOWS[m.name]:
        start=np.clip(centre+np.cos(sweep)*rake,*ends)
        ring=[]
        for off,drop in [(-.51,.039),(-.51,-.003),(-.402,-.011),
                         (.398,-.011),(.51,-.003),(.51,.039),(-.51,.039)]:
            ring.append(arch(curve,np.clip(start+off*width,*ends),sweep,drop))
        curved(m.trim,ring[:2],INK,loop=False)
        curved(m.trim,ring[1:5],colour,invert=True,loop=False)
        curved(m.cabin,ring[4:],BOOT,loop=False)
        for v in range(3,30,5):
            a=.5*(ring[2][v]+ring[3][v])
            b=unit(a-ring[0][v])
            m.trim.pin(a-b*.003,a+b*.003,.005,PIN,6)
    # Heavy forged sills follow the actual fuselage opening. Continue
    # downwards into the tub so an oblique view cannot see the ground.
    for s in (-1,1):
        p=points[:,0 if s<0 else -1,:]
        strip=[-.025*UP-.041*s*X,.009*UP-.034*s*X,.013*UP+.002*s*X,
               -.029*UP+.036*s*X,-.066*UP+.043*s*X,-.115*UP+.022*s*X]
        curved(m.trim,[p+k for k in strip],colour,invert=s<0,loop=False)
        curved(m.cabin,[p+strip[0],p+strip[-1]-.068*s*X,
               p*np.array([.908,0.,1.])+UP*(.119 if m.name=='phantom' else -.088)],
               PIT,invert=s<0,loop=False)
        edge=p[::4]-.016*UP+.036*s*X
        for point in edge[2:-1]:
            m.trim.pin(point-s*X*.014,point+s*X*.002,.0056,PIN,6)
    # End dams. The trailing face carries a small equipment shelf.
    for k in (0,-1):
        row=points[k]
        low=row*np.array([1.,0.,1.])+UP*(-.034 if m.name!='phantom' else .184)
        base=row.copy()
        base[:,1]=row[0,1]
        curved(m.cabin,[row,base,low],BOOT,invert=k==0,loop=False)
    # An inner anti-reflection seal gives a readable edge on a sunlit frame.
    for s in (-1.,1.):
        p=arch(curve,z[::3],s*1.54,.019)
        hose(m.cabin,p,.0135,INK,7)
