"""[FICTIONAL] Fit the archive models for the flying pass.

The selections refer to the exact published artwork and bind matrices.
They have no connection to unit effects or to shot / penetration rules.
"""
from carrier import *


def falcon(i,j,p,c,d):
    x,y,z=c
    a=abs(x)
    if i==3:return 'pane'
    if i==2 and j==13:return 'rim'
    if a<1.571:
        if (-2.89<z<-1.08 and y< -1.24 and d[2]<2.62) or (
            y< -1.05 and .24<z<3.184 and .368<a<1.574 and d[2]<2.17):
            return 'gear'
        if a<.42 and y< -1.433 and d[2]<4.5:return
    if i==0 and j in (85,87,88,89,90,101,102,133,134):return
    if 4.045<a<4.467 and y<-.594:return 'store' if y<-.757 else 'rack'
    if 2.98<a<4.48 and y<-.594:return
    if a>4.589:return 'store'
    if a>2.585 and y<-.717:return
    if a<.581 and y< -1.243 and z>-.66:return
    return 'paint'


def chengdu(i,j,p,c,d):
    if i==0:
        if j==29:return
        if j in (35,36,89):return
    if i in (1,2):
        # A free-floating sliver below the old intake belongs to the
        # parking cover. Cut only the faces inside that tiny envelope.
        points=p.position[p.faces]
        scrap=(np.abs(points[:,:,2]+3.1974)<.014)&(points[:,:,1]<-.928)
        p.faces=p.faces[~scrap.all(axis=1)]
    if i==1:
        # Circular shipping cap behind the old J-10 fan.
        cap=(abs(p.position[p.faces,2]-7.18229)<.002).all(1)
        p.faces=p.faces[~cap]
    if i in (4,6):return
    if i==5:return 'dark'
    return 'paint'


def flanker(i,j,p,c,d):
    x,y,z=c
    # Remove the ladder, open canopies, duplicate skins, internal pilot,
    # parked trucks, projecting undercarriage and the static seat dressing.
    if i in (838,180,601,850) or 714<=i<=730:return
    if 731<=i<=837 or 839<=i<=845 or 851<=i<=909:
        if y<.0:return 'gear'
    if i in (33,44):return 'pane'
    if 27<=i<=575 and abs(x)<.69 and -6.98<z<-3.27:
        if i in (449,485,31):return 'rim'
        return
    if i in (1,2,3,4,5,581,582,583,584,585):return
    if i in (0,576):return 'pipe'
    if i>=1017 and (y<-.68 or (abs(x)<1.517 and y<-.4)):return
    if i in (1037,1191,1038,1052):return 'store'
    if 1193<=i<=1196:return 'paint'
    if abs(x)>3 and y<-.25:return 'rack'
    if abs(x)>2.96 and y<-.147 and z<5.:return 'rack'
    if abs(x)<.831 and -5.9<z<-3.12 and y>.04 and d[2]<1.81:return
    if y< -1.462 and d[2]<1.1:return 'gear'
    return 'paint'


def phantom(i,j,p,c,d):
    x,y,z=c
    a=abs(x)
    # Old floating panel faces, internal markers and a vestigial plug
    # between the two newly modelled engines.
    if (i,j) in ((6,6),(6,28),(9,16),(10,8),(10,12),(10,19),(11,8),(15,6),(15,8),(15,22),(15,95),(17,11),(17,28)):return
    if i in (12,13) and abs(z+4.184)<.02 and .711<y<.837:return
    if (i==4 and j==4) or (i==5 and j in (22,25,26)) or (i==6 and j in (5,7,26,27)):return
    if (i in (8,9,12,13,14,15,16,17) and 4.14<z<5.24 and .092<a<1.068
            and y<.22 and d.max()<.52):return
    if i==21:return 'pane'
    if i<4 or i in (19,20,22):return
    if (i==4 and j in (14,23,30)) or (i==5 and j in (15,20)) or (i==6 and j==15):return
    if i==11 and 28<=j<=40 and a<.11 and z< -4.6:return
    if (-6.54<z<-5.16 and a<.367 and y<-.735 and d[2]<1.5) or (
        2.42<a<3.176 and y<-.634 and 1.02<z<2.66 and d[2]<1.67):
        return 'gear'
    if y<-.668 and a>2.34:return 'store'
    if i in (14,15,16,17) and a<.352 and -5.82<z<-2.63 and y>.036 and d[2]<1.13:return
    if a<.361 and y>.06 and -5.88<z<-2.47 and d[2]<1.04:return 'dark'
    if d.max()<.016:return
    return 'paint'


def select(name,library=ARCHIVE):
    choose=globals()[name]
    for i,j,p in source(name,library):
        c,d=extent(p)
        label=choose(i,j,p,c,d)
        if not label:continue
        if name=='falcon':p.position[:,1]+=.543
        p=tidy(p)
        if p is None:continue
        yield i,j,p,label


def adapt(name,library=ARCHIVE):
    m=Aircraft(name)
    for i,j,p,label in select(name,library):
        if label=='gear':
            m.wheels.append(p)
        elif label=='pane':
            m.panes.append(p)
        elif label=='paint':
            # Preserve complete separately modelled tailplanes and brake
            # boards. Other hinges are cut from the shared shell.
            marker=None
            c,d=extent(p)
            if (name=='falcon' and i==0 and j in (27,157) or
                name=='phantom' and i==6 and j in (2,29) or
                name=='flanker' and i in (1193,1194,1195,1196)):
                marker='Stab'
            elif (name=='falcon' and .756<abs(c[0])<1.24 and c[2]>6.04
                    and -.68<c[1]<.636):
                marker='Upper' if c[1]>-.038 else 'Lower'
            if marker:p.control=marker+('L' if c[0]<0 else 'R')
            m.skin.donor(p,m.base)
        elif label=='store':m.trim.donor(p,rgb('aeaea4'))
        elif label=='rack':m.trim.donor(p,rgb('777f81'))
        elif label=='dark':m.trim.donor(p,PIT)
        elif label=='rim':m.trim.donor(p,RIM)
        elif label=='pipe':m.alloy.donor(p,PIN)
    return m
