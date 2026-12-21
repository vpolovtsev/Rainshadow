"""[FICTIONAL] External dress. All shapes are inert visual props only.

The stations are offsets from our art meshes. They aren't used by the sim.
No release, control, internal detail or mass is attached to this geometry.
"""
from carrier import *
from metalwork import X,UP,Z,WHITE,RED,INK,cover,curved,hose,tube,pod,sleeves
METAL=rgb('666865')
PALE=rgb('a6a9a4')
FRAME_Z=axis([0.,0.,0.],Z)


def band(sheet,c,z,w,r,col,n=24):
    tube(sheet,c,FRAME_Z,[(z,r),(z+w,r)],col,n)


def shape(sheet,c,outline,thickness,col):
    pts=c+X*(thickness*.5)+np.c_[np.zeros(len(outline)),outline]
    cover(sheet,pts,X,thickness,col)


def probe(sheet):
    # The refuelling probe is visible against the windscreen and breaks
    # the symmetry of the original display model.
    base=np.array([.54,.296,-4.391])
    point=np.array([.979,.918,-5.18])
    tip=np.array([.991,.942,-5.656])
    col=rgb('898f91')
    pod(sheet,base,[.12,.128,.303],col)
    sheet.pin(base,point,.059,col,24)
    pod(sheet,point,[.062,.061,.059],col)
    sheet.pin(point,tip,.055,col,24)
    for u,v,r,c in ((.31,.427,.057,RED),(.43,.82,.054,PIN),(.74,.807,.059,BOOT),
                    (.816,.974,.054,METAL),(.98,1.05,.049,INK)):
        sheet.pin(point+(tip-point)*u,point+(tip-point)*v,r,c,20)
    sheet.pin(tip,tip-Z*.032,.028,BOOT,16)


def tank(t,s):
    centre=np.array([s*1.782,-1.069,1.697])
    col=rgb('848d93')
    shape(t,centre,[(.297,-.553),(.506,-.238),(.534,1.764),(.211,1.958),(.19,-.459)],.143,col)
    tube(t,centre,FRAME_Z,[(-2.894,.0),(-2.839,.073),(-2.665,.158),(-2.43,.218),
            (-2.18,.253),(-1.875,.274),(-1.04,.289),(.57,.288),(1.14,.272),
            (1.681,.239),(2.336,.179),(2.542,.129),(2.597,.022),(2.601,.0)],col,36)
    for z,r in [(-1.882,.277),(-1.236,.29),(.25,.293),(1.058,.279),(1.688,.243)]:
        band(t,centre,z,.014,r,FRAME,36)
        band(t,centre,z+.017,.008,r,PALE,36)
    for index in (-1,1):
        v=np.array([index*.814,-.58,0.])
        points=[centre+Z*z+v*x for z,x in [(1.321,.238),(1.782,.46),(2.335,.46),(2.389,.161)]]
        cover(t,points,np.cross(v,Z),.022,col)
    shape(t,centre,[(.221,1.472),(.42,2.056),(.42,2.249),(.164,2.289)],.024,col)


def rail(t,s,k):
    # Geometric silhouettes with painted bands, end caps and support
    # shadows. The backing bars key directly into the lower wing skin.
    c=np.array([s*(3.06+1.195*k),-.993,2.76+1.052*k])
    r=.089-.016*k
    scale=1.-.121*k
    shape(t,c,[(.064,-.67),(.149,-.79),(.219,-.424),(.373,-.149+.355*k),
           (.364,.874),(.162,1.072),(.049,.791)],.084,METAL)
    t.box(c+.127*UP,[.104,.089,1.933],PALE,.018)
    tube(t,c,FRAME_Z,[(u*scale,v*r) for u,v in [(-1.861,.02),(-1.807,.231),(-1.664,.584),
              (-1.462,.901),(-1.369,1.),(1.371,1.),(1.426,.872),(1.446,.412),(1.448,.0)]],PALE,24)
    for z,size,tone in [(-1.391,.026,RIM),(-.811,.041,BLUE),(.416,.079,BLUE),(.68,.015,FRAME)]:
        band(t,c,z*scale,size,r+.0021,tone)
    for turn in range(4):
        v=spin('z',turn*np.pi*.5+.785)@UP
        for z,depth,length in ((-.68,.164,.224),(.923,.271,.459)):
            if not k and z<.0:continue
            pts=[c+v*u+Z*(z+w)*scale for u,w in [(r-.003,.0),(depth,length*.588),
                                                  (depth,length),(r-.004,length*.935)]]
            cover(t,pts,np.cross(v,Z),.011,PALE*.81)
    band(t,c,1.37*scale,.051,r+.0008,FRAME)
    pod(t,c-Z*1.799*scale,[.033,.035,.073],PIT,n=12,steps=6)


def fitments(m):
    t=m.trim
    if m.name=='chengdu':
        probe(t)
        for s in (-1,1):
            tank(t,s)
            rail(t,s,0)
            rail(t,s,1)
            # Wingtip light and tinted inspection lens near the radome.
            pt=np.array([s*4.853,-.714,4.41])
            pod(t,pt,[.047,.061,.143],rgb('387055' if s>0 else '863b31'),n=16,steps=8)
    if m.name=='falcon':
        for s in (-1,1):
            c=np.array([s*1.9363-.0041,-.63336,4.3])
            # Replace the missing rear bulkhead on both wing tanks.
            tube(t,c,FRAME_Z,[(-.036,.234),(.0,.236),(.033,.218),(.087,.191),
                              (.122,.122),(.161,.013),(.162,.0)],rgb('878f94'),36)
            band(t,c,.031,.012,.224,FRAME,36)
            pod(t,c+Z*.148,[.057,.057,.037],METAL)
            c=np.array([s*4.245,-.36,2.283])
            for z,size in ((-.874,.027),(.448,.061),(1.383,.012)):
                band(t,c,z,size,.068,rgb('31485a'))
            shape(t,c,[(.13,-.33),(.408,.086),(.412,1.021),(.091,1.187)],.104,rgb('79868c'))
