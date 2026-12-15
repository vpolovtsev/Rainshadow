# [FICTIONAL] Rendered vehicle fittings, shape and finish are game art.
"""The charcoal example in photos/storm-0.jpg and the backlit airshow view
in storm-1.jpg are colour and wear references, never projected imagery.
"""
import cv2
import numpy as np


def paint(albedo,relief,seams,grain):
    # Broader value separation than on the pale upper surfaces of a jet.
    # Light-catching shoulders turn into a nearly soot-black lower chine.
    rng=np.random.default_rng(48171)
    height,width=seams.shape
    x=np.arange(width,dtype='f')[None,:]
    y=np.arange(height,dtype='f')[:,None]
    base=np.clip((454.-y-.035*(x-520.))/61.,-.95,1.)
    base[736:]=.82
    albedo+=base[:,:,None]*np.array([15.,14.,12.],dtype='f')
    seams*=1.82
    relief*=1.28
    # A scale break around the cabin, rear panels and upper fairing. Each
    # joint has a dark filled centre, chipped lip and irregular paint bloom.
    wash=np.zeros_like(seams)
    def joint(vertices,closed=False,strength=1.):
        pts=np.array(vertices,dtype='i')
        cv2.polylines(wash,[pts],closed,-24.*strength,12)
        cv2.polylines(seams,[pts+np.array([0,3],dtype='i')],closed,28.*strength,2)
        cv2.polylines(seams,[pts],closed,-29.*strength,2)
        cv2.polylines(relief,[pts],closed,-.75*strength,3)
        if closed:
            pts=np.vstack((pts,pts[0]))
        for a,b in zip(pts,pts[1:]):
            length=np.linalg.norm(b-a)
            direction=(b-a)/length
            side=np.array([-direction[1],direction[0]])
            for d in np.arange(8,length-3,11):
                u=tuple(np.rint(a+d*direction+side*6).astype(int))
                cv2.circle(seams,u,2,float(rng.uniform(-23,-9)),-1)
                cv2.circle(relief,u,1,.55,-1)
                if rng.random()<.34:
                    cv2.circle(seams,(u[0],u[1]+2),1,35.,-1)
    joint([(94,449),(212,462),(394,462),(711,403),(1013,411),(1237,401),(1756,349)])
    joint([(197,430),(209,373),(475,290),(551,216),(720,194),(741,361),(650,389),(512,390),(345,441)],True,.82)
    for px,py,w,h in ((227,486,67,54),(386,493,90,48),(525,458,138,94),(724,460,157,69),
                       (921,444,104,94),(1060,423,90,57),(1490,322,72,50),(1207,1339,141,91)):
        joint([(px,py),(px+w-8,py),(px+w,py+9),(px+w,py+h),(px+10,py+h),(px,py+h-10)],True,.78)
        cv2.rectangle(seams,(px+31,py+12),(px+45,py+18),-42.,-1)
        cv2.line(seams,(px+31,py+12),(px+45,py+12),40.,1)
    for px in (1137,1293,1466,1610,1722):
        joint([(px,109),(px-21,361),(px+14,573)],False,.81)
        joint([(px,1240),(px-23,1424),(px,1540)],False,.81)
    for sign in (-1,1):
        band=1392+143*sign
        joint([(157,1392+46*sign),(563,1392+94*sign),(702,band),(1114,band),(1552,1392+63*sign)])
        joint([(804,band-55),(825,band+39),(944,band+36),(944,band-56)],True,.55)
        for k in range(11):
            a=(835+k*8,band-39)
            cv2.line(seams,a,(a[0]+6,a[1]+42),-31.,4)
            cv2.line(relief,a,(a[0]+6,a[1]+42),-.57,3)
    # Stencilled patches, no real-world instructions or unit insignia.
    for px,py in ((172,452),(343,468),(498,443),(664,409),(703,340),(856,457),
                  (1061,489),(1169,398),(1345,367),(1526,395),(724,1443),(762,1289)):
        cv2.fillConvexPoly(albedo,np.array([(px,py),(px+6,py-12),(px+12,py)]),(208,159,76),cv2.LINE_AA)
        for k in range(3):
            cv2.line(albedo,(px+16,py-10+k*4),(px+int(rng.integers(23,40)),py-10+k*4),(172,172,155),2)
    cv2.line(albedo,(1437,386),(1472,386),(156,68,44),8)
    cv2.line(albedo,(1454,376),(1454,397),(185,96,52),5)
    cv2.line(albedo,(1774,285),(1855,268),(171,74,49),7)
    # Photo-sampled wear: isolate grain peaks to break the painted joints;
    # fade trailing streaks rather than covering the whole surface in noise.
    seams+=grain*.47
    seams+=np.clip((abs(grain)-7.)*.21,0.,1.)*np.clip(abs(relief)*80.,0.,70.)
    for k in range(87):
        x0,y0=map(int,rng.integers([178,127],[1743,1892]))
        cv2.line(wash,(x0,y0),(x0+int(rng.integers(35,153)),y0+int(rng.integers(-6,7))),
                 float(rng.uniform(-36.,28.)),int(rng.integers(1,12)))
    seams+=cv2.GaussianBlur(wash,(27,15),6,sigmaY=3.6)*.62


def laminated_glass(x,y):
    # Sampled appearance of green-violet coated glass looking down on a dark
    # cabin. The physical frame and gasket come from the actual pane edges.
    a=x/640.
    v=np.abs((y-128.)/128.)
    glint=a+.39*v
    def band(centre,span):
        return np.exp(-np.square((glint-centre)/span))[:,:,None]
    base=np.array([46.,70.,79.])+np.clip((1.-v[:,:,None])*1.2,0.,1.)*np.array([13.,16.,18.])
    base+=band(.77,.24)*[2.,23.,14.]+band(.29,.17)*[18.,2.,13.]
    base+=band(.55,.075)*[17.,4.,9.]+band(.86,.036)*[6.,11.,10.]
    # Irregular dark bands behind the coating; no baked-in sun or pilot.
    edge=.49+.093*np.sin(12.*a)+.038*np.cos(25.*a)
    base*=1.-.32*np.clip((v-edge)*13.,0.,1.)[:,:,None]
    base+=band(.436,.027)*[4.,9.,13.]+band(.954,.084)*[14.,3.,12.]
    # Lower panes in shade; the directional glint is left to real PBR light.
    base*=np.clip(1.16-v[:,:,None]*.49,.57,1.02)
    glass=np.clip(base,0.,255.).astype('uint8')
    orm=np.full_like(glass,(255,26,62))
    orm[:,:,1]=np.clip(26.+v*9.+4.*np.sin(glint*13.),18.,50.)
    return glass,orm
