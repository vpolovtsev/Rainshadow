"""[FICTIONAL] Cover empty mechanical bays with curved, hinged door skins."""
from carrier import *
from metalwork import X,UP,Z,hose,curved,WHITE,INK,pod,cover
from scipy.interpolate import PchipInterpolator

def panel(m,shape,ratio,sign):
    # At each station find the rolled edge rather than bridging with a
    # flat board. The seam down the centre meets the matching door.
    z,x,bottom,lip=np.array(shape).T
    stations=np.linspace(z[0],z[-1],18)
    f=PchipInterpolator(z,np.stack([x,bottom,lip],axis=1),axis=0)
    x,lo,hi=f(stations).T
    rings=[]
    for u in np.linspace(.0,1.,13):
        h=lo+(hi-lo)*u**ratio
        rings.append(np.stack([x*u*sign,h,stations],axis=1))
    curved(m.skin,rings,WHITE,invert=sign>0,loop=False)
    hose(m.trim,rings[0],.009,INK,6)
    e=rings[-1]
    curved(m.skin,[e,e+UP*.116-X*.034*sign],WHITE,invert=sign>0,loop=False)
    hose(m.trim,e,.008,rgb('353736'),6)
    for i in (0,-1):
        a=np.array(rings)[:,i]
        curved(m.skin,[a,a+UP*.128],WHITE,loop=False)
        hose(m.trim,a,.008,FRAME,6)
    for i in (3,12):
        q=rings[-2][i]
        m.trim.pin(q-Z*.067,q+Z*.067,.014,RIM,7)


def fair(m):
    t=m.trim
    if m.name=='falcon':
        for s in (-1.,1.):
            panel(m,[(-2.424,.337,-.806,-.768),(-1.84,.347,-.871,-.807),
                     (-.89,.351,-.921,-.851),(-.362,.356,-.929,-.868)],2.12,s)
            panel(m,[(.195,.298,-.927,-.883),(.373,.414,-.936,-.84),(.923,.477,-.921,-.8),
                     (1.832,.663,-.904,-.631),(2.686,.718,-.873,-.518),
                     (3.162,.693,-.837,-.49)],2.45,s)
            # Outboard edge of the main bay and the centre line spine.
            c=np.array([s*.769,-.377,2.489])
            t.box(c,[.158,.166,1.176],rgb('686f70'),.052,spin('z',s*.41))
            q=np.array([.007*s,-.929,.61])
            t.pin(q,q+Z*1.017+UP*.023,.011,FRAME)
        # Cover the centre socket exposed by removing the parked display.
        pod(t,[0.,-.876,1.5],[.157,.066,.645],rgb('747c80'),n=18,steps=8)
    if m.name=='flanker':
        for s in (-1.,1.):
            panel(m,[(-5.227,.338,-.661,-.565),(-4.798,.348,-.602,-.507),
                     (-3.966,.352,-.492,-.399),(-3.005,.348,-.376,-.297),
                     (-2.52,.311,-.314,-.245)],1.77,s)
            # Flat underwing edge fairing at the main gear aperture.
            a=np.array([2.25*s,-.215,2.419])
            p=np.array([[-.293,-.277,-1.621],[.026,-.019,-1.739],[.35,.249,-1.214],
                        [.353,.259,1.624],[.217,.19,1.661],[-.29,-.278,1.543]])
            p=p*[s,1.,1.]+a
            cover(m.skin,p,[s*.473,-.69,.0],.102,WHITE)
            hose(t,p[[0,1,2,3,4,5,0]],.009,rgb('414847'))
