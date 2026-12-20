"""[FICTIONAL] Refitted Mengshi and Tigr exteriors.
See the authors, sources and photographic comparisons in reference/patrol.
"""
import numpy as np

from source import Original
from column import groups
from foundry import (rgb, spin, merged, COAT, CASTING, FIXED, RUBBER,
                     PRISM, AMBER, RED, DULL, DARK, PIN, BOOT)
from motor import aperture, IVORY, PITCH, PEAT, CHROME
from coach import (Patrol, window, plate, gasket, pin_line, service, catch,
                   underfloor)
from steelparts import grab, cable
from transfer import sheet
from roadstudies import blades
from drape import roll, satchel, WEB, KHAKI, MOSS
from workshop import plate as reg


def part_without(p,remove):
    ids,a,b=groups(p)
    keep=~remove(a,b)
    return p.crop(keep[ids])


def mengshi():
    # 博格博士. Keep the creased doors, louvres, hood, latches, eyelets
    # and distinctive running boards. Retire the four static wheels,
    # solid lights, the old mount silhouette and the opaque cabin lights.
    m=Patrol(131)
    a,c=m.base,m.c
    v=Original('cdd61bf53')
    v.transform(spin('y',np.pi),[-800.,500.,-1850.],.001)
    p=v.panels[0]
    panels=[p,v.panels[1]]
    dark=part_without(v.panels[2],lambda l,h: ((l[:,1]<.005)&(h[:,1]>.85)) |
                      ((l[:,1]>1.151)&(h[:,1]<1.234)&(np.abs(l[:,0])>1.05)) |
                      ((l[:,1]>.487)&(h[:,1]<.591)&(np.abs(l[:,0])>1.016)) |
                      (l[:,1]>1.849) | ((l[:,1]>1.473)&(l[:,2]<-.76)&
                      (h[:,2]<-.701)&(h[:,0]<.922)&(l[:,0]>-.918)))
    panels.extend([dark,v.panels[3]])
    underfloor(m,.601,1.058)
    for s in [-1.,1.]:
        def front(x,y):
            return (x*s,1.48+.297*y,-1.103+.247*y)
        gasket(m,[front(x,y) for x,y in [(.955,0.),(.096,0.),(.096,1.),(.907,1.)]],
               (0,.629,-.763),True,.014,.024)
        for z0,z1,end,y0,h in [(-.861,-.675,-.293,1.425,.277),(.399,.399,1.003,1.451,.251)]:
            q=[(s*1.128,y0,z0),(s*1.127,y0,end),(s*1.063,y0+h,end),(s*1.063,y0+h,z1)]
            gasket(m,q,(s,.239,.0),seal=.014,back=.028)
        a.box((s*.525,1.899,-.802),(.873,.043,.157),c,.009,spin('x',-.214))
        # Folding mirrors, blinkers and a small light on the wing.
        for p,w,h in [([1.188*s,1.631,-.61],.136,.213),([1.169*s,1.467,-2.047],.116,.17)]:
            a.box(p,(w,h,.033),DARK,.014)
            a.box(np.array(p)+[.0,.0,.021],(w-.021,h-.019,.012),rgb('83929a'),style=PRISM)
        # Bolt both mirror arms to the skins. The donor's front
        # mirror bottom was buried inside its removed static wheel.
        a.pin((s*.952,1.167,-2.091),(s*.952,1.309,-2.091),.032,DULL,10)
        a.pin((s*.957,1.116,-2.091),(s*.957,1.215,-2.091),.041,c,10,COAT)
        a.pin((s*1.071,1.438,-.584),(s*1.188,1.528,-.618),.016,BOOT,8)
        a.box((s*1.03,1.409,-.978),(.109,.048,.031),AMBER*1.27,.008,style=PRISM)
        a.box((s*1.102,1.117,-.364),(.047,.617,.037),c*.89,.012)
        for z in [-.873,-.286,.23,1.023]:
            a.box((s*1.077,1.091,z),(.067,.412,.043),c*.837)
            pin_line(a,(s*1.105,.919,z),(s*1.105,1.292,z),4,(s*.017,.0,.0),.009,c*.772)
        for z in [-.911,.253]:
            for y in [1.051,1.256]:
                service(a,s,1.123,y,z,c)
        for z in [-.41,.823]:
            catch(a,s,1.126,1.296,z,c*.832)
        for z in [-.439,.526]:
            m.bolted.box((s*1.168,.471,z),(.251,.034,.63),PEAT,.007)
            m.bolted.box((s*1.273,.493,z),(.039,.046,.657),c,.007)
            for j in range(9):
                m.bolted.box((s*1.18,.497,z+.066*j-.264),(.147,.016,.031),DULL,.002)
            for t in [-1.,1.]:
                m.bolted.pin((s*.904,.796,z+.244*t),(s*1.096,.633,z+.244*t),.031,DULL,8)
                m.bolted.pin((s*1.091,.643,z+.244*t),(s*1.221,.488,z+.244*t),.021,BOOT,9)
        for z in [-1.851,1.848]:
            # Stepped wheel opening, independent tread and an inner liner.
            path=[(-.586,.709),(-.391,1.061),(.352,1.061),(.599,.743)]
            if z<0: path=[(-.558,.803),(-.357,1.079),(.367,1.079),(.586,.701)]
            for (u,y),(u2,y2) in zip(path,path[1:]):
                rim=[(s*x,h,z+v0) for x,h,v0 in [(.787,y,u),(1.179,y,u),
                    (1.179,y2,u2),(.787,y2,u2)]]
                plate(a,rim,(.0,.045,.0),BOOT,RUBBER)
                a.pin(rim[1],rim[2],.029,c*.91,7,COAT)
                a.pin(np.array(rim[1])+[0,.052,.0],np.array(rim[2])+[0,.052,.0],.038,c,7,COAT)
            a.box((s*.957,.519,z+.623),(.361,.509,.038),PEAT,.011,spin('x',-.1),RUBBER)
        # A pair of inset headlamps lives inside the stamped fins.
        for j in [0,1]:
            p=np.array([s*(.788+.18*j),1.116,-2.458+.053*j])
            rot=spin('y',-.221*s)
            axis=rot@[.0,.0,-1.]
            aperture(a,p,.079,[(0.,1.,DULL),(.091,1.,BOOT),(.097,.804,PIN),
                                 (.092,.702,CHROME)],axis,16)
            a.pin(p+axis*.092,p+axis*.102,.059,IVORY*.853 if not j else AMBER,18,PRISM)
        for h in [1.028,1.09,1.151,1.202]:
            a.pin((.664*s,h,-2.607),(1.079*s,h,-2.481),.013,c*.769,6,COAT)
        a.box((.792*s,.848,-2.454),(.65,.131,.201),c*.758,.025)
        grab(a,(s*.531,.791,-2.481),(.119,0.,0.),(.0,-.077,-.127),DULL,.023)
        a.box((s*.977,1.372,2.777),(.21,.41,.11),c,.016)
        for i,dye in enumerate([RED,RED,AMBER]):
            a.box((s*.977,1.251+i*.117,2.843),(.137,.079,.046),dye*1.56,.012,style=PRISM)
        grab(a,(.764*s,1.321,2.79),(.0,.413,.0),(.0,.0,.104),BOOT,.017)
        grab(a,(s*.811,1.404,2.345),(.0,.0,.533),(.324*s,.0,.0),DULL,.016)
        a.box((s*1.073,1.017,1.909),(.063,.047,1.246),c*.791)
        pin_line(a,(s*1.1,1.017,1.321),(s*1.1,1.017,2.491),9,(s*.019,.0,.0),.013)
    a.box((0.,1.161,-2.553),(1.305,.239,.051),PITCH,.011)
    for j in range(8):
        a.box((.0,1.056+j*.033,-2.58),(1.276,.021,.041),c*.88,.002,spin('x',-.423))
    a.box((0.,.83,-2.528),(.974,.177,.14),c,.015)
    pin_line(a,(-.431,.861,-2.601),(.431,.861,-2.601),8,(0.,0.,-.018))
    a.box((.0,.777,2.803),(2.071,.118,.218),DULL,.019)
    a.box((.0,.678,2.939),(.739,.051,.231),PEAT,.012)
    for p,shade,mode in zip(panels,[c,c*.754,PEAT,c*.752],[COAT,COAT,CASTING,COAT]):
        for pane in m.panes:
            p=window(p,pane.position,.219,.058)
        a.donor(p,shade,mode)
    reg(m.trim,'91',(-.251,.944,2.789),(0,0,1),.806)
    grab(a,(.33,1.327,2.816),(.0,.382,.0),(.0,.0,.061),PEAT,.021)
    a.box((.0,1.06,2.833),(.79,.053,.093),c,.008)
    for s in [-1,1]:
        a.box((s*.48,1.277,2.791),(.057,.65,.083),c*.76,.009)
        pin_line(a,(s*.48,.989,2.826),(s*.48,1.57,2.826),6,(0.,0.,.021),.014)
        grab(a,(s*.523,1.655,2.684),(.0,.0,.174),(.0,.069,.0),PEAT,.011)
    for x in [-.308,.457]:
        a.box((x,1.916,1.239),(.094,.088,.392),c*.746,.011)
        grab(a,(x,1.963,1.239),(.0,.0,.316),(.0,.056,.0),DULL,.012)
    roll(m.trim,m.cloth,(.079,2.071,1.243),1.101,.139,MOSS)
    a.box((-.457,1.919,.812),(.521,.094,.377),c*.731,.018)
    satchel(m.trim,m.cloth,(-.461,2.078,.793),(.466,.25,.317),WEB,.093)
    blades(m.trim,1.48,-1.103,.831,.859,.0,.442)
    return m


def tigr():
    # maxwikdahl. Use the original bevelled shell, brush guard, door
    # skins and relief. Cut all ten lights out of the outer and inner
    # panels. Keep the fixed spare and both mirrors.
    m=Patrol(132)
    a,c=m.base,m.c
    v=Original('3822ce58f')
    v.transform(spin('y',np.pi),[-6.119,-.418,11.653],(.00945,.00939,.009744))
    p=merged(v.panels)
    def omit(lo,hi):
        ground=(lo[:,1]<.02)&(hi[:,1]>1.)
        wipers=((lo[:,1]>1.629)&(lo[:,2]>-1.04)&(hi[:,2]<-.804)&
                (hi[:,1]<2.026)&(lo[:,0]>-.842)&(hi[:,0]<.842))
        hatch=(lo[:,1]>2.234)&(hi[:,0]<.7)&(lo[:,0]>-.7)&(lo[:,2]>.029)
        # Use the live cabin and its steering wheel. Retire both
        # unoccupied display seats, footrests and static controls.
        interior=((lo[:,1]>1.091)&(hi[:,1]<1.85)&(lo[:,2]>-.737)&
                  (hi[:,2]<.711)&(lo[:,0]>-.909)&(hi[:,0]<.909))
        return ground|wipers|hatch|interior
    p=part_without(p,omit)
    for s in [-1,1]:
        def light(x,h):
            return (s*x,1.686+h*.413,-.918+.136*h)
        gasket(m,[light(x,h) for x,h in [(.94,0),(.037,0),(.037,1),(.94,1)]],
               [0,.314,-.946],True,.018,.031)
        for i,(z0,z1) in enumerate([(-.765,-.021),(.296,.963),(1.33,2.)]):
            y,h=(1.581,.34) if i==0 else (1.744,.272)
            def edge(z,u):
                return (s*((1.124 if i==0 else 1.11)-.063*u),y+u*h,z)
            gasket(m,[edge(z,h) for z,h in [(z0,0.),(z1,0.),(z1,1.),(z0,1.)]],
                   (s,.186,0.),seal=.019,back=.026)
        gasket(m,[(s*x,h,2.581) for x,h in [(.149,1.747),(.71,1.747),
                       (.71,2.019),(.149,2.019)]],(0.,0.,1.),seal=.018,back=.033)
    for pane in m.panes:
        p=window(p,pane.position,.206,.024)
    # Cut away the back of the cast-in dash behind the live wheel.
    # Preserve the sloping cowl in front of the instrument binnacle.
    p=window(p,[(-.941,.851,-.298),(-.941,1.665,-.298),
                (.941,1.665,-.298),(.941,.851,-.298)],1.351,.503)
    sheet(m.out,v,[p],'paintBody',(1.383,1.364,1.195))
    underfloor(m,.699,1.302)
    blades(m.trim,1.686,-.918,.329,.939,.0,.596)
    # Lamps in the actual headlight wells, mudflap straps, door
    # knuckles, sill bolts and the latches on the armoured roof panels.
    for s in [-1,1]:
        light=np.array([s*.758,1.209,-2.328])
        aperture(a,light,.092,[(.0,.89,PEAT),(.028,1.,c),(.065,1.,c),
                 (.076,.884,PIN),(.055,.748,BOOT)],(.0,.0,-1.),24)
        a.pin(light-[.0,.0,.052],light-[.0,.0,.067],.068,CHROME,24,PRISM)
        for k in [-2,-1,0,1,2]:
            px=light+[k*.023,.0,-.068]
            h=.059-.007*k*k
            a.pin(px-[.0,h,.0],px+[.0,h,.0],.004,IVORY*.717,5,PRISM)
        a.pin([s*.97,1.225,-2.218],[s*.97,1.225,-2.253],.047,AMBER,12,PRISM)
        a.pin((s*.956,1.609,-.971),(s*.956,1.838,-1.002),.021,PEAT,9)
        a.box((s*.956,1.815,-1.002),(.094,.054,.063),c,.014)
        cable(a,[(s*1.013,1.362,-.684),(s*1.179,1.381,-.667),
                 (s*1.247,1.55,-.699),(s*1.327,1.633,-.761)],.015,BOOT,7)
        service(a,s,1.143,1.145,-.847,c)
        service(a,s,1.143,1.423,-.847,c)
        catch(a,s,1.154,1.479,-.076,c)
        pin_line(a,(s*1.139,1.663,.159),(s*1.139,1.663,2.104),13,(s*.017,0,0),.011)
        for z in [1.322,1.593,1.868,2.139]:
            a.box((s*1.147,1.374,z),(.017,.063,.231),c*.352,style=FIXED)
            a.box((s*1.157,1.402,z),(.037,.027,.258),c*.819)
        for z in [-1.756,1.752]:
            a.box((s*1.137,1.221,z),(.134,.058,.965),c,.014)
            a.box((s*1.177,1.208,z),(.049,.062,.971),DULL,.01)
            for t in [-1,1]:
                q=np.array([s*1.183,1.201,z+t*.488])
                r=q+[.0,-.295,.153*t]
                a.pin(q,r,.025,DULL,7)
                a.pin(q+[.0,.026,.0],r+[.0,.034,.0],.026,c*.92,7,COAT)
            flap=m.bolted if z>.0 else a
            flap.box((s*.912,.602,z+.706),(.407,.41,.037),BOOT,.005,spin('x',-.078),RUBBER)
            flap.box((s*.908,.757,z+.724),(.412,.052,.019),DULL)
        for z in [-.526,.477]:
            m.bolted.box((s*1.184,.655,z),(.149,.059,.712),DULL,.01)
            for j in range(7):
                m.bolted.box((s*1.209,.692,z+(j-3)*.088),(.105,.017,.053),PEAT,.006)
            grab(m.bolted,(s*1.03,.691,z),(.0,.0,.562),(.168*s,-.037,.0),DULL,.022)
        for z in [.097,.946,1.969]:
            grab(a,(.801*s,2.19,z),(.0,.0,.167),(.0,.112,.0),DULL,.013)
        a.box((s*.972,1.084,2.583),(.221,.31,.164),BOOT,.018,style=FIXED)
        for j in [-1,1]:
            pos=np.array([.972*s,1.083+.068*j,2.658])
            a.pin(pos,pos+[.0,.0,.038],.056,AMBER if j>0 else RED*1.61,16,PRISM)
    # Behind the low round shield, a canvas bundle and two slotted
    # tie-down rails cast a narrow shadow on the rear roof.
    a.box((0.,2.261,1.527),(1.597,.063,1.223),c*.922,.015)
    for x in [-.762,.762]:
        a.box((x,2.341,1.527),(.052,.112,1.28),DULL,.011)
        for z in [1.084,1.515,1.997]:
            grab(a,(x,2.385,z),(.0,.0,.109),(.0,.066,.0),BOOT,.012)
    satchel(m.trim,m.cloth,(-.344,2.424,1.469),(.496,.269,.376),WEB,-.067)
    satchel(m.trim,m.cloth,(.226,2.461,1.467),(.466,.325,.424),KHAKI*.756,.124)
    roll(m.trim,m.cloth,(.0,2.427,1.914),1.29,.129,MOSS)
    return m
