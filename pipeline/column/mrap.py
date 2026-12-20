"""[FICTIONAL] Adapt macadaneo's M-ATV study to the Rainshadow patrol.

Keep the original nose, chassis, rear cover and doors. Open the shell
beneath all panes, including the two small rear lights. Omit the antenna,
plinth hardware, rigid wipers, four static wheels and repeated perforations.
"""
import numpy as np
from PIL import Image
from patrolwheel import wheel
from source import Original
from foundry import (rgb, spin, merged, unit, COAT, CASTING, FIXED, RUBBER,
                     PRISM, AMBER, RED, DULL, PIN, BOOT)
from motor import aperture, IVORY, PITCH, PEAT, CHROME
from coach import Patrol, window, gasket, pin_line
from steelparts import grab, cable
from transfer import sheet, simplify
from roadstudies import blades
from drape import satchel, MOSS, WEB
from workshop import plate as reg


def glazing(m):
    for s in [-1,1]:
        def front(x,h):
            return (s*x,1.966+.352*h,-1.118+.431*h)
        pane=[front(x,h) for x,h in [(.729,.0),(.263,.0),(.107,1.),(.729,1.)]]
        gasket(m,pane,(.0,.78,-.633),True,.017,.029)
        def edge(z,h):
            return (s*((.998 if z>.5 else .963)-.192*(h-1.971)),h,z)
        side=[edge(-.522,1.974),edge(.044,2.119),edge(.034,2.251),edge(-.346,2.234)]
        gasket(m,side,(s,.189,.0),seal=.017,back=.022)
        back=[edge(.579,2.035),edge(.918,2.091),edge(.918,2.241),edge(.579,2.194)]
        gasket(m,back,(s,.189,.0),seal=.014,back=.023)
        m.base.pin(front(.263,.0),front(.107,.53),.036,m.c,8,COAT)
    blades(m.trim,1.966,-1.118,1.224,.734,.0,.519)


def enamel(out,model,pieces):
    # Replace the exhibition markings in the green atlas. Preserve the
    # cast shadows, dark rubber and hue variation in the folded canvas.
    sheet(out,model,pieces,'paintTruck')
    slot=list(out.surfaces.pop())
    rgb0=np.asarray(slot[6]).astype('f')/255.
    r,g,b=rgb0.transpose(2,0,1)
    value=rgb0@[.272,.644,.084]
    mask=(g>b*1.143)&(g>r*.996)&(value>.091)
    # Map the lighter stencils and the red flag to the middle paint band.
    flag=(r>g*1.319)&(r>.46)
    field=mask | (value>.45) | flag
    intensity=np.where(flag | (value>.45),.399,value)
    base=(np.array([.671,.571,.413])*(intensity/.397)[...,None]**.781)
    rgb0=np.where(field[...,None],base,rgb0*[1.041,.984,.88])
    # Replace the dark exhibition crest on both wings with a patch
    # of the same worn door paint. Preserve the diagonal folded edge.
    assert rgb0.shape[:2]==(1024,1024)
    for y in range(78,116):
        end=min(600,591+(y-78)//3)
        rgb0[y,566:end]=rgb0[y,528:end-38]
    slot[6]=Image.fromarray(np.clip(rgb0*255.,0,255).astype('uint8'))
    out.surfaces.append(tuple(slot))


def painted_body(m):
    v=Original('2d8b77e32')
    v.transform(spin('y',-np.pi/2),[.00053,.610,-.003],(2.775,3.04,3.104))
    glazing(m)
    shell=[]
    for i,p in enumerate(v.panels):
        if p.material or i in (16,17,18,19,29,36,40,70,89,94,95):
            continue
        if i in (6,7,8,23,34):
            for pane in m.panes:
                p=window(p,pane.position,.241,.078)
        if len(p.faces):shell.append(p)
    enamel(m.out,v,shell)
    cans=[simplify(v.panels[j],641) for j in [101,102,103,106]]
    sheet(m.out,v,cans,'paintCradle',(.454,.827,.668))
    drives=[simplify(v.panels[j],4217) for j in [99,100]]
    sheet(m.out,v,drives,'paintAxles',(.837,.865,.855))


def spare(m):
    # Re-use the same mesh that rolls down the street, this time on an
    # offset carrier, strapped in front of the folded canvas panel.
    a,c=m.base,m.c
    t=wheel(m.key)
    r=spin('y',-np.pi*.5)
    p=merged(t.parts)
    q=p.position
    radius=np.linalg.norm(q[:,1:3],axis=1)
    metal=radius[p.faces].max(1)<=.571
    p.position=(q*[.407,.563,.563])@r.T+[-.258,2.145,2.876]
    p.normal=unit(p.normal@r.T)
    p.uv=p.uv.copy()
    colour=np.vstack(t.colours)
    for keep,kind in [(metal,FIXED),(~metal,RUBBER)]:
        a.donor(p.crop(keep),colour[np.unique(p.faces[keep].ravel())],kind)
    a.pin((-.258,2.145,3.018),(-.258,2.145,3.092),.083,c*.81,16)
    grab(a,(-.258,2.145,3.088),(.0,.182,.0),(.0,.0,.047),PIN,.021)
    a.box((.366,1.277,2.813),(.471,.057,.286),c*.79,.012)
    for h in [1.349,1.563]:
        grab(a,(.372,h,2.632),(.412,.0,.0),(.0,.0,.311),DULL,.021)
    for x in [.257,.492]:
        a.box((x,1.426,2.916),(.042,.332,.02),rgb('655543'),style=FIXED)
        a.box((x,1.516,2.931),(.069,.055,.025),PIN,style=CASTING)
    satchel(m.trim,m.cloth,(-.863,1.625,2.001),(.327,.466,.396),MOSS,-.038)
    satchel(m.trim,m.cloth,(.873,1.612,1.944),(.351,.396,.474),WEB,.021)


def hardware(m):
    a,c=m.base,m.c
    # A shallow, louvred return inside each of the open bonnet slots.
    # Keep these behind the original guard and dividers.
    a.box((.0,1.323,-2.696),(1.314,.426,.063),PITCH,.013,style=FIXED)
    for j in range(12):
        a.box((0.,1.181+j*.031,-2.747),(1.291,.014,.032),DULL*.893,
              .003,spin('x',.369),CASTING)
    for x in np.linspace(-.626,.626,18):
        a.box((x,1.343,-2.746),(.009,.361,.03),PEAT*.66,style=CASTING)
    a.box((.0,1.473,-2.857),(.237,.084,.032),c*.61,.003)
    a.box((.0,1.472,-2.876),(.197,.059,.011),DULL,.003,style=CASTING)
    for sign in [-1,1]:
        # Tapered headlight well with glints on the flutes in the lens.
        s=float(sign)
        p=np.array([s*.967,1.343,-2.686])
        aperture(a,p,.093,[(.0,.91,DULL),(.037,1.,c),(.047,.971,PIN*.826),
                           (.061,.861,PEAT),(.052,.771,CHROME)],(.0,.0,-1.),24)
        a.pin(p-[.0,.0,.031],p-[.0,.0,.053],.076,CHROME*.69,24,PRISM)
        for j in range(-3,4):
            o=p+[j*.019,.0,-.054]
            h=.069-.00389*j*j
            a.pin(o-[0.,h,0.],o+[0.,h,0.],.0035,IVORY*.92,5,PRISM)
        a.pin([1.093*s,1.415,-2.644],[1.093*s,1.415,-2.709],.034,PEAT,16)
        a.pin([1.093*s,1.415,-2.705],[1.093*s,1.415,-2.724],.028,AMBER*1.54,16,PRISM)
        a.box((1.217*s,1.408,-2.579),(.031,.041,.124),AMBER,style=PRISM)
        # Open the mirror out from the folded exhibition pose. Separate
        # flat and convex faces sit inside a paired tubular bracket.
        u=m.bolted
        eye=np.array([1.319*s,2.043,-.694])
        turn=spin('y',-.271*s)
        for h in [-.201,.201]:
            foot=np.array([.941*s,2.043+h,-.677])
            reach=eye+[.0,h,-.051]
            u.pin(foot,foot+[s*.084,.0,.0],.033,c,12,COAT)
            cable(u,[foot,foot+[.126*s,.0,-.016],reach+[.0,.0,-.029],reach],.019,c,8)
        u.pin(eye+[.0,-.219,-.058],eye+[.0,.219,-.058],.015,DULL,8)
        u.box(eye,(.193,.405,.099),c,.031,turn)
        for y,h in [(.061,.253),(-.133,.118)]:
            u.box(eye+turn@[.0,y,.047],(.181,h,.032),BOOT,.009,turn,RUBBER)
            u.box(eye+turn@[.0,y,.064],(.157,h-.021,.011),rgb('7a9293'),.004,turn,PRISM)
        # Two steps in the existing thin outer carrier. A coarse metal
        # grating replaces the subpixel holes on the source steps.
        for y,x in [(.715,1.041),(1.038,.949)]:
            support=m.bolted if y<.9 else a
            for t in [-1,1]:
                support.box((s*(x+.077*t),y,.134),(.026,.034,1.496),c*.811)
            for z in np.linspace(-.569,.836,22):
                support.box((s*x,y,z),(.168,.026,.034),c*.722,.005,spin('x',-.29))
            support.box((s*x,y-.016,.128),(.014,.039,1.494),DULL)
        for z in [-.573,.823]:
            m.bolted.pin((s*1.094,.728,z),(s*1.013,1.037,z),.022,c,8,COAT)
        for z in [-.28,.569]:
            grab(a,(s*.995,1.701,z),(.0,.0,.139),(.047*s,.0,.0),c*.661,.016)
        pin_line(a,(.997*s,1.179,-.686),(.997*s,1.179,.986),12,(.012*s,.0,.0),.012,c*.67)
        cable(a,[(.781*s,1.361,1.419),(.798*s,1.493,1.574),(.788*s,1.522,2.469),
                 (.792*s,1.348,2.583)],.023,c)
        a.box((s*.853,1.422,1.979),(.338,.051,.822),c*.716)
        for z in [1.676,2.349]:
            a.pin((s*.912,1.439,z),(s*.688,1.282,z),.031,DULL,7)
        # Rear light cluster, rubber flaps, straps, side repeater and bow.
        a.box((s*.888,1.207,2.674),(.491,.188,.074),c*.73,.018)
        for j,col in enumerate([IVORY*.657,RED*1.59,RED,AMBER*1.21]):
            center=np.array([(s*(.74+.097*j)),1.206,2.705])
            a.pin(center,center+[.0,.0,.019],.051,PEAT,14)
            a.pin(center+[.0,.0,.014],center+[.0,.0,.039],.04,col,16,PRISM)
        a.box((s*1.121,1.337,2.506),(.061,.052,.088),RED,style=PRISM)
        m.bolted.box((s*1.003,.783,2.677),(.449,.634,.034),BOOT,.003,spin('x',-.042),RUBBER)
        m.bolted.box((s*1.005,1.041,2.681),(.457,.051,.032),c*.639)
        pin_line(m.bolted,(s*.831,1.041,2.698),(s*1.197,1.041,2.698),4,(0,0,.014),.013)
        grab(a,(s*.535,1.083,2.608),(.0,.172,.0),(.0,.0,.211),DULL,.03)
    a.box((0.,1.006,2.561),(1.406,.193,.149),c,.032)
    reg(m.trim,'20',(.0,1.023,2.664),(.0,.0,1.),.736)


def oshkosh():
    m=Patrol(130)
    painted_body(m)
    spare(m)
    hardware(m)
    return m
