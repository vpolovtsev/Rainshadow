"""[FICTIONAL] Finish the spindle assemblies of the rotating game meshes.

The imported heads had mast rake in the coordinates. Remove it at the moving
part, then tilt the whole shaft once per pose in code/flight.gd. Roots, boots,
fastener colours and cable ties are decorative. No operating data is used.
"""
from math import pi
import numpy as np
from airframes import FLEET, spin, unit, axis, rgb, PIN, RIM, FRAME, BRIGHT, BOOT, DARK
from metalwork import X, UP, Z, INK, RED, FLAT, NICKEL, WHITE, tube, sleeves, pod, hose

STRIPE=[rgb(s) for s in ('c8a557','40658b','822821','a7a598','476351')]
PLATED=rgb('7b7869')
SLEEVE=rgb('373733')
BLACK=rgb('252422')
WASHER=rgb('55534d')


def detail(m):
    k=FLEET.index(m.name)
    rake=[.0679,0.,-.06255,0.][k]
    for part in m.hub.parts:
        rot=spin('x',-rake)
        part.position=(part.position-m.crown)@rot.T+m.crown
        part.normal=part.normal@rot.T
    upper(m,k)
    rudder(m,k)


def bolt(t,p,d,r=.017):
    t.pin(p-r*.67*d,p+r*.16*d,r*1.11,WASHER,9)
    t.pin(p,p+r*.64*d,r*.89,PLATED,6)
    t.pin(p+r*.39*d,p+r*.872*d,r*.46,FRAME,7)


def upper(m,k):
    c,t=m.crown,m.hub
    count=[4,5,5,2][k]
    phase=[.0,.0,pi*.2,pi*.5][k]
    extent=[.945,.904,.803,1.118][k]
    steel=[rgb('5f5a52'),RIM,rgb('918c7c'),rgb('51504b')][k]
    alloy=[PLATED,RIM,rgb('999584'),FRAME][k]
    if k in (0,2):
        # The pale, polished column sits below the darker selector ring.
        tube(t,c,axis(np.zeros(3),UP),[(-.539,.14),(-.48,.169),(-.405,.173),
             (-.388,.136),(-.238,.136),(-.198,.177),(-.178,.181)],alloy,28)
        if k==2:
            tube(t,c,axis(np.zeros(3),UP),[(-.51,.152),(-.504,.226),(-.477,.288),
                 (-.46,.376),(-.422,.392),(-.367,.374),(-.366,.304),(-.372,.181)],steel,34)
        else:
            t.pin(c-.452*UP,c-.411*UP,.393,FRAME,24)
        t.pin(c-.344*UP,c-.299*UP,.141,NICKEL,24)
    if k==3:
        tube(t,c,axis(np.zeros(3),UP),[(-.591,.057),(-.534,.076),(-.481,.082),
             (-.457,.067),(-.131,.065),(-.115,.119),(.039,.122)],PLATED,22)
    for i in range(count):
        rot=spin('y',-phase-i*2.*pi/count)
        x,y,z=rot.T
        base=c+x*extent
        marker=STRIPE[(i+k)%len(STRIPE)]
        lead=.189 if k==3 else .118
        if k!=1:
            # A forged shoe bridges the physical handoff to the flexing blade.
            t.box(base+x*.015,(.214,.083,lead*2.21),steel,.017,rot)
            for s in (-1.,1.):
                p=base+z*s*.79*lead
                t.pin(p-y*.072,p+y*.067,.031,FRAME,12)
                bolt(t,p+y*.061,y,.031)
                t.pin(p-y*.079,p-y*.069,.033,PLATED,9)
            t.box(base-x*.016+UP*.042,(.033,.003,lead*1.47),marker,.002,rot)
        if k==2:
            p=c+.282*x
            q=base-x*.11
            sleeves(t,p,q,.068,steel,16)
            for j in range(4):
                r=p+.159*x+.021*j*x
                t.pin(r,r+.011*x,.097,BLACK,16)
            route=[c+x*.137-y*.144+z*.089,c+x*.252+z*.162+y*.089,
                   c+x*.405+z*.163+y*.124,c+x*.582+z*.083+y*.113,
                   base-.011*x+.079*z+.09*y,base+.048*x+.067*z+.037*y]
            hose(t,route,.014,BLACK,8)
            hose(t,np.asarray(route)+z*.019,.011,SLEEVE,7)
            for tie in (1,3):
                a=route[tie]
                t.pin(a,a+x*.037,.019,PLATED,8)
        if k in (0,2):
            p=c+.322*x+z*.108-.426*UP
            q=c+.43*x+z*.174-.093*UP
            t.pin(c-y*.414+x*.278,p,.046,FRAME,9)
            sleeves(t,p,q,.017,alloy,10)
            t.pin(p+.057*y,p+.184*y,.029,RED if k==2 and i==2 else steel,9)
            t.pin(q,c+.397*x,.038,RIM,8)
            for r in [p,q]:
                t.pin(r-z*.041,r+z*.027,.049,steel,10)
                bolt(t,r+z*.026,z,.022)
        if k==3:
            p=c+x*.206+z*.188
            q=c+x*.346+z*.24
            t.pin(q,p,.052,steel)
            t.pin(p,c+x*.173,.061,FRAME)
            sleeves(t,q,c+x*.173+z*.121-.497*y,.013,PLATED,10)
            t.pin(q-.042*y,q+.036*y,.042,BOOT,12)
            bolt(t,q+y*.036,y,.026)
            for u in (0.,.21,.4):
                b=c+(.354+u)*x
                t.box(b+[0.,.069,0.],(.034,.021,.227),WASHER,.005,rot)
                for d in (-1.,1.):
                    bolt(t,b+[0.,.078,0.]+.078*z*d,y,.016)
        # Straps, sensor cable and the ferrule on the outer joint.
        if k in (0,1):
            r=c+y*.076+.597*x
            hose(t,[c+y*.097+.187*x,c+.286*x+y*.127+z*.107,r+z*.126,
                    base+.052*y+.147*z,base+x*.049+z*.086],.009,BLACK)
            for h in (0.,.184):
                t.pin(r+x*h+z*.129,r+x*(h+.037)+z*.129,.012,NICKEL,8)
            t.box(c+x*.477+.065*y,[.061,.027,.123],marker,.005,rot)
    if k==1:
        for i in range(8):
            a=spin("y",pi*i*.25)
            bolt(t,c+.123*UP+a@X*.15,UP,.016)


def rudder(m,k):
    f,t=m.axis,m.tail
    out=X*(1. if k%2 else -1.)
    tint=[RIM,FRAME,rgb('898775'),rgb('68645c')][k]
    if k==0:
        t.pin(f-X*.161,f+.138*X,.095,FRAME,20)
        for s in (-1.,1.):
            q=f+X*s*.097
            t.pin(q-X*.014,q+X*.014,.129,tint,20)
        t.pin(f-X*.149,f-.137*X,.096,PLATED,18)
    axis_angles=[[.18,1.23,pi+.18,pi+1.23],[i*pi*.5 for i in range(4)],
                 [.704+i*2*pi/3. for i in range(3)],[pi*.5,-pi*.5]]
    for i,a in enumerate(axis_angles[k]):
        r=spin("x",a)
        d,z=r@UP,r@Z
        direction=-1. if k==0 and i%2 else 1.
        q=f+([.097*direction,.0,-.008,.0][k])*X
        base=q+d*[.321,.249,.388,.303][k]
        if k==0:
            p=q+.126*d
            t.pin(q,base,.049,tint,13)
            t.pin(base-.081*d,base+.03*d,.06,SLEEVE,12)
            t.pin(q+d*.072,q+d*.109,.073,PLATED,16)
            t.pin(p,p+.105*z,.022,PLATED,10)
            sleeves(t,p+.09*z,f+.118*X,.011,RIM,8)
            bolt(t,p+.095*z,-X,.019)
        if k in (0,1):
            t.box(base,[.076,.103,.126],tint,.014,r)
        for s in (-1,1):
            a=base+s*z*.046
            t.pin(a-X*.049,a+X*.05,.021,BLACK,9)
            bolt(t,a+.051*out,out,.018)
        t.box(base-d*.018-.051*out,[.019,.046,.067],tint,.004,r)
