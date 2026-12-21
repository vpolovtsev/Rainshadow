"""[FICTIONAL] Hind hatch relief, inlets, wing details and staggered nose fittings."""
from math import pi, sin, cos
import numpy as np
from airframes import spin, unit, rgb, DARK, RIM, BOOT, PIN, BRIGHT, FRAME
from metalwork import (X, UP, Z, tube, lamp, sleeves, hose, pod, cover, axis,
                       WHITE, FLAT, BLUE, YELLOW, RED, NICKEL, INK, ENAMEL)
from stamp import Project


def passengers(m,library):
    t=m.trim
    door=Project(m,[180,311],library)
    # A moulded step around the clamshell doors and a rail below the glazing.
    for s in (-1.,1.):
        door.outline(s,[(-3.016,-1.21),(-3.016,-.023),(-1.038,-.013),
             (-.548,-.127),(-.569,-1.126),(-.728,-1.286),(-2.867,-1.286)],
             depth=.013,side=.013,step=.084,closed=True,spacing=.148)
        door.outline(s,[(-3.016,-.614),(-.56,-.637)],depth=.014,side=.014,spacing=.185)
        door.outline(s,[(-3.706,-.604),(-3.613,.121),(-3.48,.39),
                        (-3.149,.464),(-3.064,-.607)],depth=.009,closed=True)
        for z in (-2.807,-2.203,-1.417,-.879):
            for y in (-.063,-.607,-1.238):
                door.outline(s,[(z-.072,y),(z+.072,y)],depth=.021,side=.019,shade=FRAME)
        for z,y,w in ((-3.401,-.11,.204),(-2.103,-.549,.178),(-1.121,-.547,.211),
                      (-4.108,-.719,.336),(-5.481,-1.049,.212)):
            door.grip(s,z,y,w,.052)
        for z,y,w,h in ((-2.473,-.883,.618,.311),(-1.371,-.892,.527,.261),
                 (-3.401,-.948,.472,.455),(-4.358,-1.009,.756,.304),
                 (-5.05,-.936,.469,.376),(-5.527,-.841,.288,.315),
                 (1.684,-.191,.719,.634),(2.619,.154,.736,.573),
                 (2.631,-.331,.597,.258),(3.424,.117,.543,.445)):
            door.hatch(s,z,y,w,h,.049)
        for z,y,w,h in ((-3.145,.499,.33,.218),(-2.703,.458,.391,.23),
                     (-.914,.431,.467,.184),(.181,.558,.427,.211),(1.756,.366,.399,.186)):
            door.scoop(s,z,y,w,h)
        door.light(s,-5.812,-1.081,.047,BLUE)
        door.light(s,-3.891,-.711,.094,FRAME)
        door.light(s,-2.412,-.864,.069,RIM)
        door.light(s,-1.371,-.883,.057,RIM)
        door.light(s,.966,-.823,.117,FLAT)
        door.light(s,2.349,.154,.072,PIN)
        # Foot rails. The braces return to a recessed strip in the belly.
        for z in (-2.696,-1.009):
            p=np.array([s*.727,-1.233,z])
            q=p+[s*.201,-.296,.126]
            r=q+Z*.282
            sleeves(t,p,q,.022,RIM,8)
            t.pin(q,r,.026,FRAME,10)
            t.pin(r,r+[-s*.201,.291,.048],.021,FRAME,10)


def exhaust(m):
    t=m.trim
    for s in (-1.,1.):
        c=np.array([s*.307,.639,-4.143])
        mat=spin('y',.5*pi)
        tube(t,c,mat,[(-.102,.272),(.017,.287),(.064,.298),(.097,.284),
                      (.102,.245),(.067,.232)],FRAME,32)
        tube(t,c,mat,[(.067,.248),(.131,.253),(.193,.242),(.246,.208),
                      (.291,.133),(.327,.073),(.335,.012)],rgb('706c51'),32)
        t.pin(c-Z*.098,c-Z*.122,.266,RIM,32)
        tube(t,c,mat,[(.15,.25),(.174,.267),(.192,.25)],PIN,32)
        t.pin(c-Z*.291,c-Z*.349,.074,BOOT,16)
        for i in range(16):
            a=i*pi*.125
            p=c+np.array([.274*cos(a),.274*sin(a),-.087])
            t.pin(p,p-Z*.035,.009,BRIGHT,6)
        shoulder=np.array([s*.769,.711,-2.154])
        out=spin('y',-s*.396)@spin('x',s*.16)
        if s<0:
            out=out@spin("y",pi)
        tube(t,shoulder,out,[(-.161,.328),(.041,.325),(.152,.313),(.169,.31),
                             (.179,.281),(.091,.254)],RIM,34)
        tube(t,shoulder,out,[(.184,.288),(.166,.267),(-.095,.231),(-.097,.018)],INK,34)
        for h in (-.048,.121):
            tube(t,shoulder,out,[(h,.328),(h+.014,.337),(h+.036,.328)],PIN,32)
        # Heat baffle, pale inner skin and external reinforcing ribs.
        ridge=np.array([s*.862,.903,-1.887])
        t.box(ridge,(.268,.062,.591),m.base,.026,spin('x',-.148))
        for j in range(5):
            a=ridge+[s*.104,-.021,j*.089-.193]
            b=a+[s*.069,.054,.032]
            t.pin(a,b,.012,RIM,7)
        t.pin([s*.639,.872,-1.446],[s*.706,1.161,-1.217],.014,RIM,8)
        t.pin([s*.706,1.161,-1.217],[s*.79,1.582,-.891],.005,PIN,6)


def chin(m):
    t=m.trim
    # Twin curved windscreens. Rain wipers sit on the centre windscreen.
    for c,v,w in (([-.196,-.261,-5.487],[.337,.371,.277],.252),
                  ([-.174,-.912,-6.768],[.332,.316,.062],.201)):
        p=np.asarray(c)
        q=p+np.asarray(v)*.611+UP*.025-Z*.063
        t.pin(p+Z*.157,p,.034,FRAME,10)
        t.pin(p,q,.014,RIM,7)
        t.pin(q-X*w*.48,q+X*w*.52,.0125,INK,7)
    for s in (-1.,1.):
        # Aerial blister, housing, landing light and optical windows.
        if s>0:
            lamp(t,[s*.446,-1.806,-6.281],-Z,.064,BLUE)
        p=np.array([s*.544,-1.125,-6.293])
        t.pin(p-X*s*.149,p,.057,m.base,10)
        pod(t,p,(.07,.066,.115),RIM,n=12,steps=6)
        t.pin(p-Z*.059,p-Z*.381,.0093,PIN,8)
        t.pin(p-Z*.418,p-Z*.391,.0135,BOOT,8)
        t.pin(p-Z*.371,p-Z*.418,.0056,RIM,6)
        # Access hatches and steps on the cockpit floor.
        for z in (-5.747,-4.723):
            q=np.array([s*(.574 if z<-5 else .735),-1.283,z])
            hose(t,[q-X*s*.063,q+X*s*.12-UP*.058,
                    q+X*s*.122-UP*.058+Z*.301,q+Z*.331-X*s*.054],.015,RIM,8)
        t.pin([s*.196,-1.563,-6.667],[s*.281,-1.563,-6.667],.091,FRAME,16)
        t.pin([s*.271,-1.563,-6.667],[s*.293,-1.563,-6.667],.047,PIN,12)
    c=np.array([-.205,-1.513,-6.523])
    t.box(c,(.39,.279,.242),FLAT,.047)
    lamp(t,c-.099*Z,-Z,.124,rgb('3b4a51'))
    lamp(t,c-.133*Z,-Z,.064,DARK)
    lamp(t,c-.151*Z+UP*.029,-Z,.012,BRIGHT)
    t.pin([0.,-1.55,-7.619],[0.,-1.55,-7.734],.049,FRAME,16)


def kit(m):
    t=m.trim
    for s in (-1.,1.):
        # Each front wheel has a recessed brake drum, hub and ten lugs.
        d=s*X
        hub=np.array([.003,-1.963,-4.371])+s*.244*X
        tube(t,hub,axis(np.zeros(3),d),[(-.009,.139),(.008,.141),(.013,.132),
             (.014,.117),(.008,.109),(.002,.087)],rgb('606541'),24)
        t.pin(hub+d*.004,hub+d*.014,.107,FRAME,26)
        t.pin(hub+d*.013,hub+d*.024,.077,rgb('515639'),24)
        t.pin(hub+d*.023,hub+d*.044,.046,RIM,18)
        t.pin(hub+d*.041,hub+d*.048,.033,PIN,8)
        for i in range(10):
            a=i*pi*.2
            p=hub+d*.012+np.array([0.,cos(a),sin(a)])*.089
            t.pin(p,p+d*.013,.009,PIN,6)
        c=np.array([s*1.523,-1.727,-.099])
        t.pin([s*.624,-1.11,-.241],[s*.866,-1.11,-.241],.089,FRAME,14)
        sleeves(t,[s*.813,-1.114,-.241],[s*1.123,-1.463,-.166],.048,RIM,12)
        t.pin(c+X*s*.141,c+X*s*.176,.191,rgb('626646'),24)
        t.pin(c+X*s*.167,c+X*s*.181,.153,RIM,24)
        t.pin(c+X*s*.18,c+X*s*.192,.136,FRAME,18)
        t.pin(c+X*s*.18,c+X*s*.226,.069,ENAMEL,16)
        for i in range(10):
            a=i*pi*.2
            p=c+s*.184*X+np.array([0.,cos(a),sin(a)])*.112
            t.pin(p,p+s*X*.021,.012,PIN,6)
        hose(t,[c+s*.174*X+.106*Z,c+s*.131*X+.138*Z+.251*UP,
                c-X*s*.051+.293*UP+.159*Z,c-X*s*.274+UP*.137],.015,DARK,8)
        fin=np.array([s*3.017,-.806,.394])
        lamp(t,fin,[s,.1,.14],.041,RED if s<0 else BLUE)
        # Wing-mounted cylinders are separate from the wing skins. Add
        # strap lugs, worn edges and asymmetric access stencils in the paint.
        for x,y,z in [(1.67,-.873,-.035),(2.191,-1.062,-.105)]:
            c=np.array([s*x,y,z])
            for q in (-.371,.401):
                tube(t,c,spin('y',-pi/2.),[(q-.033,.221),(q-.022,.241),
                    (q+.022,.241),(q+.033,.221)],RIM,24)
                t.box(c+[0,.218,q],(.096,.079,.103),BOOT)
                t.pin(c+[0,.227,q],c+[0,.438,q],.022,FRAME,8)
    lamp(t,[0.,1.418,.718],UP,.062,RED)


def fit(m,library):
    passengers(m,library)
    exhaust(m)
    chin(m)
    kit(m)
