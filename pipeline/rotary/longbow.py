"""[FICTIONAL] Visual detailing of the Apache, informed by the MSPO walkaround."""
import numpy as np
from math import pi, cos, sin
from airframes import Frame, spin, rgb, RIM, FRAME, BOOT, DARK, PIN, BRIGHT, unit
from metalwork import (X, UP, Z, tube, pod, axis, lamp, sleeves, hose, GLASS,
                      WHITE, FLAT, INK, NICKEL, ENAMEL, YELLOW, RED, BLUE)
from stamp import Project


def dish(m):
    t=m.trim
    # The dome is fixed to a mast, independent of the visible rotating hub.
    c=m.crown
    base=spin('z',pi/2.)
    tube(t,c,base,[(.026,.103),(.216,.11),(.245,.181),(.281,.191),
         (.309,.152),(.476,.146),(.511,.207),(.582,.207)],FRAME,32)
    tube(t,c,base,[(.475,.168),(.504,.287),(.563,.328),(.59,.291)],BOOT,32)
    t.pin(c+.349*UP,c+.387*UP,.167,PIN,28)
    tone=rgb("47463e")
    tube(t,c,base,[(.538,.001),(.538,.243),(.574,.397),(.626,.518),
         (.713,.597),(.804,.632),(.921,.636),(.994,.616),(1.045,.566),
         (1.087,.445),(1.106,.321),(1.118,.041),(1.118,.001)],tone,48)
    tube(t,c,base,[(.776,.626),(.781,.643),(.798,.646),(.806,.635)],RIM,48)
    tube(t,c,base,[(.722,.6),(.743,.615),(.754,.619)],BOOT,48)
    for i in range(8):
        a=i*pi*.25
        d=np.array([cos(a),0,sin(a)])
        t.pin(c+.606*UP+.455*d,c+.588*UP+.447*d,.011,PIN,8)
        t.pin(c+.809*UP+.622*d,c+.809*UP+.642*d,.009,BOOT,6)


def eyes(m):
    t=m.trim
    # The forward ball has a flat, dark mask and two different glass pupils.
    # Recess and retaining rings keep the lenses legible at a glancing angle.
    for c,r,tone in (([.255,-.394,-6.369],.105,rgb('2f494c')),
                     ([-.207,-.341,-6.37],.047,rgb('352f48')),
                     ([-.207,-.456,-6.37],.037,rgb('282533')),
                     ([.002,.158,-6.263],.092,rgb('3e4251')),
                     ([.026,-.393,-6.375],.054,rgb('44423a'))):
        a=np.array(c)
        lamp(t,a,-Z,r,tone)
        lamp(t,a-Z*r*.318,-Z,.527*r,INK)
        lamp(t,a-Z*r*.514+UP*r*.235-X*r*.174,-Z,.089*r,BLUE*2.14)
        lamp(t,a-Z*r*.482+UP*r*.325-X*r*.124,-Z,.049*r,NICKEL)
    for s in (-1.,1.):
        t.pin([s*.376,-.391,-6.138],[s*.406,-.391,-6.138],.159,FRAME,24)
        for i in range(10):
            q=np.array([s*.4,-.397+.138*cos(i*pi*.2),-6.145+.138*sin(i*pi*.2)])
            t.pin(q,q+s*X*.013,.011,PIN,6)
        lamp(t,[s*.579,-.343,-5.293],[s,0,-.566],.059,BRIGHT)
        lamp(t,[s*.181,.071,-6.026],[s,0,0],.065,BOOT)
    t.box([0.,-.096,-6.024],(.358,.067,.369),BOOT,.021)
    t.pin([0,-.21,-6.035],[0,-.055,-6.035],.138,FRAME,26)
    # Park both wipers against the lower edge of the two sloped windows.
    # Each arm follows the actual plane of the corresponding donor glass.
    for sign,heel,toe in [(1.,(.231,-5.076),(.558,-4.738)),
                          (-1.,(.608,-4.664),(.821,-4.139))]:
        tangent=unit(np.r_[.0,np.array(toe)-heel])
        normal=unit(np.cross(tangent,X))
        p=np.r_[.26*sign,heel]
        foot=p-tangent*.038
        grip=p-sign*X*.294+tangent*.116
        t.pin(foot-normal*.044,foot+normal*.028,.027,FRAME,10)
        t.pin(foot+normal*.008,foot+normal*.05,.017,PIN,10)
        q=grip+normal*.026
        t.pin(foot+normal*.047,q,.011,BOOT,8)
        t.pin(q,grip,.014,FRAME,8)
        for u in (-1.,1.):
            v=u*.212*(X+.178*tangent*sign)
            t.pin(grip+normal*.007,grip+normal*.007+v,.009,INK,7)
            t.pin(q,grip+v*.604+normal*.011,.006,FRAME,6)


def cheeks(m,library):
    t=m.trim
    nose=Project(m,[22,51,52,152,26,27],library)
    head=Project(m,[0,1,25,147],library)
    for s in (-1.,1.):
        # Two bays and a raised service plate under the side windows.
        for z,y,w,h in ((-4.258,-.555,.751,.284),(-3.451,-.542,.768,.381),
                        (-2.834,-.433,.364,.139),(-2.359,-.469,.408,.178),
                        (-1.945,.357,.414,.572),(-2.234,.051,.104,.125),
                        (-5.409,-.319,.154,.278)):
            nose.hatch(s,z,y,w,h)
        nose.grip(s,-3.677,-.191,.194)
        nose.grip(s,-2.855,-.131,.147)
        nose.grip(s,-1.834,.809,.207)
        nose.light(s,-1.838,.29,.054,INK)
        nose.scoop(s,-1.532,.345,.149,.368,11)
        nose.outline(s,[(-4.863,-.611),(-4.738,-.422),(-4.663,-.416),
                       (-4.654,-.65),(-4.831,-.669)],closed=True)
        nose.outline(s,[(-5.141,-.603),(-4.709,-.355),(-3.758,-.301),
                        (-2.141,-.305),(-1.743,-.374)],spacing=.082)
        for z in (-4.121,-3.714,-3.131,-2.584):
            nose.outline(s,[(z,-.337),(z,-.784)],depth=.008,side=.0038)
        # Extended forward box. Use the existing shoulder under the wing.
        t.box([s*.905,-.548,-3.643],(.167,.168,1.146),m.base*.818,.018)
        t.box([s*.977,-.558,-3.654],(.049,.148,1.08),m.base,.011)
        for j in range(16):
            u=[s*1.,-.61,-4.123+j*.063]
            t.pin(u,np.array(u)+s*.012*X,.0069,BRIGHT,6)
        head.scoop(s,-.644,.721,.314,.217,9)
        head.hatch(s,-.184,.626,.446,.57)
        head.hatch(s,.381,.616,.487,.584)
        head.hatch(s,.883,.458,.432,.249)
        head.hatch(s,.91,.75,.372,.209)
        head.light(s,.083,.327,.052,RIM)
        for x in (-.82,-.158,.32,.81):
            head.outline(s,[(x,.329),(x,.92)],side=.007)
        # Inlet mesh and metallic exhaust returns.
        c=np.array([s*.966,.627,-1.024])
        base=spin('y',pi/2.)
        tube(t,c,base,[(-.046,(.286,.344)),(.112,(.284,.348)),(.146,(.272,.331)),
                       (.166,(.263,.316)),(.115,(.243,.303))],RIM,32)
        for i in range(-7,8):
            h=.032*i
            width=.298*np.sqrt(1-(h/.255)**2)
            t.pin(c+[width,h,-.11],c+[-width,h,-.11],.0081,INK,6)
        for x in (-.211,0,.211):
            p=np.array([s*(1.037+x),.663,1.32-.374*x])
            t.box(p-Z*.022,(.186,.473,.095),BOOT,.012,spin('y',s*.347))
            t.box(p,(.157,.448,.026),INK,.009,spin('y',s*.347))
            for i in range(10):
                y=i*.044-.195
                t.pin(p+[-.067,y,.031+.024*s],p+[.067,y,.031-.024*s],.0091,FRAME,6)
        # Paired fasteners, steps and antenna on the upper fairing.
        lamp(t,[s*1.337,.837,-.916],[s,.484,0],.037,RED if s<0 else BLUE)
        for h in (.182,.742):
            c=np.array([s*1.095,1.022,h])
            t.pin(c-.148*UP,c+.038*UP,.019,FRAME,8)
            t.pin(c+.038*UP,c+.038*UP+Z*.114,.011,PIN,8)
            t.pin(c+.038*UP+Z*.114,c-.148*UP+Z*.114,.019,FRAME,8)
        c=np.array([s*1.298,-1.501,-2.518])
        t.pin(c+X*s*.044,c+X*s*.07,.174,RIM,24)
        t.pin(c+X*s*.066,c+X*s*.079,.141,BOOT,24)
        t.pin(c+X*s*.075,c+X*s*.112,.077,m.base,18)
        for j in range(8):
            pt=c+s*X*.072+[0.,.115*np.cos(j*pi*.25),.115*np.sin(j*pi*.25)]
            t.pin(pt,pt+s*X*.015,.013,PIN,7)
        hose(t,[(s*.831,-.602,-2.595),(s*1.168,-1.133,-2.439),
             (s*1.213,-1.359,-2.641),(s*1.203,-1.488,-2.519)],.013,BOOT,8)


def fit(m,library):
    dish(m)
    eyes(m)
    cheeks(m,library)
    t=m.trim
    t.pin([0.,.833,.121],[0.,2.187,.414],.0081,BOOT,7)
    t.pin([0.,.242,3.387],[0.,1.608,4.14],.0052,FRAME,6)
    lamp(t,[0.,2.397,8.116],UP,.069,RED)
