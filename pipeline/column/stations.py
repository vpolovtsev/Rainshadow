"""[FICTIONAL] External detail for the rotating exhibition models.
Source credits in reference/fleet/SOURCES.txt. All poses, supports, colours
and placements are visual approximations specific to our game meshes.
"""
from math import pi, tau, sin, cos

import numpy as np

from column import Original, groups
from foundry import spin, rgb, DULL, BOOT, DARK, WEB, PIN, COAT, FIXED, CASTING, PRISM, RUBBER
from steelparts import eye, cable, grab, lid


def finish(art, model, p, texture, tint):
    # Use the exported Substance colour where present. Pack it into the
    # existing vertex pass rather than adding a separate draw per material.
    pbr = model.materials[p.material]['pbrMetallicRoughness']
    if 'baseColorTexture' not in pbr:
        art.donor(p, tint, CASTING)
        return
    ident = pbr['baseColorTexture']['index']
    if ident not in texture:
        texture[ident] = np.asarray(model.texture(pbr['baseColorTexture']).convert('RGB').resize((1024, 1024)))
    x, y = np.floor(p.uv.T*1024).astype(int) % 1024
    base = (texture[ident][y, x].astype('f')/255.)**2.2
    steel = np.clip(.73*base+.43*tint, .008, .153)
    art.donor(p, steel, CASTING)


def circle(art, center, radius, width, count, paint, rise=.013):
    for k in range(count):
        a = tau*k/count
        p = np.array(center)+[radius*cos(a), 0., radius*sin(a)]
        art.pin(p, p+[.0, rise*.36, .0], width*1.31, paint*.71, 9)
        art.pin(p, p+[.0, rise, .0], width, paint, 6)


def sight(art, center, width, height, paint, tint, rotation=.0):
    # Square face, paired bullseyes, cover and a loop of harness.
    c = np.array(center)
    m = spin('y', rotation)
    art.box(c, (width, height, width*.728), paint, .018, m)
    lip = c+m@[.0, .0, -width*.36]
    art.box(lip, (width*.91, height*.91, .022), paint*.616, .006, m)
    for sign in (-1, 1):
        origin = lip+m@[width*.204*sign, height*.104*sign, .0]
        a = origin-m@[.0, .0, .027]
        r = width*(.174 if sign>0 else .132)
        art.pin(origin, a, r, BOOT, 18, RUBBER)
        art.pin(a, a-m@[.0, .0, .009], r*.83, tint if sign>0 else rgb('203443'), 18, PRISM)
        b = lip+m@[sign*width*.4, -height*.359, .0]
        art.pin(b, b-m@[.0, .0, .018], .008, PIN, 6)
    art.box(c+m@[.0, height*.51, -width*.18], (width*1.03, .017, width*1.35), paint, .006, m)
    cable(art, c+np.array([[.0,.0,.19], [.0,-.09,.279], [.0,-.17,.268],
                            [.0,-.21,.154], [.0,-.193,.04]])*width*1.777@m.T, .009, BOOT)


def crows(art, paint):
    # Ajay Kumar's study. Omit the floor mount, supports and separate cans.
    model = Original('kumar')
    colors = {}
    center = np.array([.791, 2.467, -.269])
    m = spin('x',.052)@spin('y',-pi/2)
    for i, p in enumerate(model.panels):
        low, top = np.min(p.position[:,1]), np.max(p.position[:,1])
        if low<=.09 or top<=.169 or i in range(187,194):
            continue
        p.position = (p.position-[.547,.256,.0])@m.T*.744+center+[.0,.392,-.079]
        p.normal = p.normal@m.T
        finish(art, model, p, colors, rgb('3f3c37'))
    art.pin(center+[0.,-.06,.0], center+[.0,.166,.0], .165, paint, 26, COAT)
    art.pin(center+[0.,.157,.0], center+[.0,.21,.0], .149, BOOT, 26, RUBBER)
    art.box(center+[.0,.217,.0], (.47,.073,.416),paint,.019)
    # Cast shoulders and dark rotary seals.
    for side in (-1.,1.):
        art.box(center+[side*.185,.338,-.042], (.077,.293,.324),paint,.023)
        d = np.array([side,0.,0.])
        a = center+[side*.215,.387,-.086]
        art.pin(a, a+d*.074, .101, paint*.847, 22, COAT)
        art.pin(a+d*.066, a+d*.084, .069, DULL, 20, CASTING)
        art.pin(a+d*.074, a+d*.091, .043, paint*.816, 16, FIXED)
        for k in range(6):
            p = a+d*.072+[0.,.083*cos(k*tau/6),.083*sin(k*tau/6)]
            art.pin(p, p+d*.01, .009, PIN, 6)
    box = center+[.336,.34,-.15]
    art.box(box, (.226,.298,.401), paint*.742,.025)
    lid(art, box+[.0,.146,.0], (.243,.41), paint)
    sight(art,center+[-.302,.329,-.256],.23,.214,paint,rgb('493227'))
    cable(art, center+np.array([[.113,.213,.172],[.173,.229,.233],[.261,.347,.198],
                               [.283,.392,.098],[.254,.383,.059]]),.014,BOOT)


def commander(art, paint):
    # Nth Engine's QJC88A. Retain its offset box and sight silhouette.
    model = Original('nth')
    pivot = np.array([-.561,2.325,-.187])
    mu = spin('x',.073)@spin('y',.066)
    for j, p in enumerate(model.panels):
        p.position = p.position@mu.T+pivot
        p.normal = p.normal@mu.T
        base = [rgb('434540'), paint*.666, WEB][j]
        art.donor(p, base, CASTING if j==0 else FIXED)
    art.pin(pivot-[.0,.146,.0],pivot+[.0,.052,.0],.152,paint,24,COAT)
    art.pin(pivot+[.0,.042,.0],pivot+[.0,.068,.0],.132,BOOT,24,RUBBER)
    circle(art,pivot-[.0,.085,.0],.167,.013,12,DULL)
    for side in (-1.,1.):
        a=pivot+[side*.073,.097,-.007]
        art.box(a,(.027,.151,.17),paint*.76,.012)
        art.pin(a,a+[side*.043,.0,.0],.057,paint*.679,14)
    # Farm of small appurtenances around the rear viewing head.
    head = np.array([.851,2.221,1.293])
    art.pin(head-[.0,.049,.0],head+[.0,.071,.0],.166,paint,24,COAT)
    art.pin(head+[.0,.067,.0],head+[.0,.198,.0],.119,paint*.83,22,COAT)
    sight(art,head+[.0,.292,.0],.281,.184,paint,rgb('462e28'),.183)
    circle(art,head+[.0,.069,.0],.142,.011,9,DULL)
    cable(art, head+np.array([[-.047,.1,-.058],[-.214,.05,-.171],[-.262,.016,-.365],
                          [-.269,.014,-.56],[-.438,.011,-.638]]),.012,BOOT)


def karrar(art, c, center):
    # hensyu_leader's dshk provides the silhouette between two cheeks.
    # No tripod. The hood and offset optics follow the exhibition photo.
    model = Original('hensyu')
    colors = {}
    m = spin('y',pi-.019)@spin('x',-.054)
    for p in model.panels:
        g,low,high = groups(p)
        mask = (low[:,1]>4.92)&(high[:,1]>5.)
        if mask.any():
            part = p.crop(mask[g])
            part.position = (part.position-[.0,6.39,3.08])@m.T*.092+center+[.0,.635,-.128]
            part.normal = part.normal@m.T
            finish(art,model,part,colors,DULL)
    for side in (-1.,1.):
        v = np.array([side,0.,0.])
        pt = center+[side*.185,.536,-.052]
        art.box(pt, (.053,.386,.491), c*.864, .022)
        art.box(pt+[.0,.168,.084], (.075,.159,.311), c, .021)
        art.box(pt+[.0,.057,-.24], (.073,.229,.061), c*.749, .015, spin('x',-.185))
        pt += [.0,.023,-.069]
        art.pin(pt,pt+v*.061,.125,c*.776,20,COAT)
        art.pin(pt+v*.052,pt+v*.072,.093,DULL,20)
        art.pin(pt+v*.061,pt+v*.079,.083,c*.87,20,COAT)
        for j in range(8):
            a = pt+v*.078+[.0,.063*sin(tau*j/8),.063*cos(tau*j/8)]
            art.pin(a,a+v*.009,.009,BOOT,6)
    case = center+[.337,.641,-.098]
    art.box(case, (.204,.236,.304), c*.927,.019)
    lid(art,case+[.0,.124,.0],(.223,.326),c)
    for z in (-.121,.121):
        art.box(case+[.102,.0,z],(.015,.182,.015),c*.583,.006)
    sight(art,center+[.0,.351,-.274],.295,.223,c,rgb('563f31'))
    grab(art,center+[.0,.385,.207],(.239,.0,.0),(.0,.025,.089),BOOT,.011)
    cable(art,center+np.array([[.0,.457,.159],[-.083,.344,.278],[-.173,.251,.271],
                              [-.221,.133,.166],[-.181,.059,.013]]),.014,DARK)
    circle(art,center+[.0,.207,.0],.185,.009,11,DULL)
