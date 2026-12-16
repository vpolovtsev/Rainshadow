"""[FICTIONAL] Rainshadow field kit, work crews, scaffolding and occupied lots.
Build with python -B pipeline/fieldwork.py. No runtime generator or network access.
"""
from math import pi, sin, cos
import sys
import numpy as np
from scipy.spatial.transform import Rotation
from fieldkit import (OUT, Batch, rgb, STEEL, ZINC, BLACK, WOOD, RED, CREAM, CLOTH,
                      METAL, CANVAS, OAK, PAINT, SHALE, GOLD, ROPE, ORANGE)
from drape import cloth_grid, satchel, WEB, KHAKI, MOSS
from workshop import hamper
from carpentry import timber, scaffold, stations
from workwear import ppe


def scout():
    # [FICTIONAL] Printed paper faces the reader (+Z). The outside is a
    # fabric wrap with reinforced corners, a spine and a small closing loop.
    a=Batch()
    for s in [-1,1]:
        tilt=Rotation.from_euler('y',-s*.116).as_matrix()
        center=np.array([.11*s,0.,0.])
        def at(x,y,z): return center+tilt@np.array([x,y,z])
        a.case(center,(.221,.282,.013),WEB,.005,tilt)
        a.case(at(0.,0.,-.007),(.199,.26,.006),KHAKI*.71,.003,tilt)
        for y in [-.127,.127]:
            a.case(at(0.,y,-.012),(.204,.006,.004),WEB*.6,.001,tilt)
        for x in [-.102,.102]:
            a.case(at(x,0.,-.012),(.007,.25,.004),WEB*.52,.001,tilt)
        for y in [-.11,.11]:
            a.case(at(s*.086,y,-.012),(.037,.042,.005),CLOTH,.002,tilt)
        if s>0:
            a.case(at(-.04,-.023,-.013),(.014,.212,.005),MOSS*.68,.001,tilt)
            a.case(at(-.04,.065,-.017),(.021,.012,.005),ZINC*.41,.001,tilt)
        a.case(at(0.,0.,.008),(.211,.267,.004),CREAM*.9,.0015,tilt)
        # Small irregular folds, shaded fields and a winding strip of blue.
        x,y=np.meshgrid(np.linspace(-.104,.104,34),np.linspace(-.132,.132,39),indexing='ij')
        z=.012+.0018*np.sin(40*x+7*y)**2+.0013*np.abs(np.sin(29*y))+.002*np.cos(34*y)*(x/.104)**6
        xyz=np.stack([x,y,z],-1)@tilt.T+center
        cloth_grid(a,xyz,CREAM,1.)
        u=x+.11*s
        colour=np.where((np.cos(49*u+np.sin(y*16))+np.sin(29*y+11*u)>.52)[...,None],
                        rgb('a6b191'),rgb('dfd7b8'))
        water=np.abs(y+.067*np.sin(u*22)+.009*np.sin(88*u))<.005
        colour[water]=rgb('709697')
        colour[(np.arange(x.shape[0])[:,None]%8==1)|(np.arange(x.shape[1])%10==1)]*=.69
        colour[(np.abs(x)>.096)|(np.abs(y)>.122)]=CREAM
        a.colours[-1]=colour.reshape(-1,3)
    a.rod((0.,-.141,-.013),(0.,.141,-.013),.011,rgb('524b37'),8)
    a.mark(CANVAS)
    a.save('folio',4.)


def rollpack():
    a=Batch()
    from drape import roll
    roll(a,a,(.0,.02,.0),.612,.118,rgb('4e5944'),0.)
    a.mark(CANVAS)
    for s in (-1.,1.):
        a.case((s*.167,.00,.083),(.042,.105,.046),KHAKI,.008)
        a.case((s*.167,-.039,.1),(.033,.027,.019),STEEL,.004)
    a.save('roll',3.)
    a=Batch()
    a.case((0,-.041,0),(.503,.284,.261),rgb('706b46'),.022)
    a.case((0,.056,0),(.511,.098,.271),rgb('82784e'),.017)
    for sign in (-1,1):
        a.case((.17*sign,-.052,0),(.038,.296,.278),WEB,.005)
        a.case((.17*sign,.016,-.143),(.046,.052,.016),STEEL,.004)
        a.case((.17*sign,.01,-.154),(.02,.032,.012),SHALE,.003)
    a.case((.0,-.076,-.133),(.172,.057,.01),rgb("bfb181"),.003)
    for j in range(7):
        a.case((.016*(j-3),-.077,-.141),(.011,.025,.007),WEB,.003)
    a.mark(PAINT)
    a.save("case",3.)


def baggage(medic):
    a=Batch()
    if medic:
        satchel(a,a,(0,-.163,.0),(.395,.235,.219),rgb('7e4330'),0.,0.)
        a.mark(CANVAS)
        for x in (-.114,.114):
            a.case((x,-.163,-.115),(.03,.209,.012),CREAM,.003)
        for s in (-1,1):
            a.beam((0,-.106,-.124),(.059*s,-.178,-.124),.021,.012,CREAM)
    else:
        a.case((0,-.151,0),(.403,.217,.229),WEB,.023)
        a.case((0,-.096,0),(.418,.082,.238),rgb('bd8126'),.014)
        for sign in (-1,1):
            a.case((.143*sign,-.159,0),(.036,.226,.245),SHALE,.006)
            a.case((.143*sign,-.114,-.132),(.03,.063,.016),ZINC,.004)
        a.case((0,-.159,-.117),(.116,.045,.011),CREAM,.003)
        a.case((0,-.159,-.124),(.089,.026,.008),WEB,.002)
    a.mark(PAINT)
    for x in [-.087,.087]:
        a.rod((x,-.083,0),(x,0,0),.011,BLACK,7)
    a.rod((-.087,0,0),(.087,0,0),.016,BLACK,9)
    a.save('aid' if medic else 'toolbox',4.)


def supplies():
    a=Batch()
    for y in [.023,.138]:
        for i in range(5):
            a.case((0.,y,(i-2)*.195),(1.39,.038,.174),WOOD*(.82+i*.044),.004)
    for x in (-.528,0.,.528):
        a.case((x,.079,.0),(.136,.088,1.),WOOD*.71,.008)
    a.mark(OAK,.001,.974)
    rng=np.random.default_rng(438)
    for row in range(4):
        for i in range(4):
            p=(rng.uniform(-.026,.026),.195+.063*row,(i-1.5)*.209)
            a.case(p,(1.91,.059,.2),WOOD*rng.uniform(.77,1.12),.004)
        a.mark(OAK,.004,.873-row*.151)
    for j in range(3):
        x=.167+.386*j
        a.rod((x,.023,1.024),(x,.615,1.024),.176,RED if j==2 else ZINC,11)
        for y in [.133,.46,.605]:
            a.rod((x,y,1.024),(x,y+.019,1.024),.182,SHALE,12)
    a.mark(PAINT,.015,.941)
    for j in range(2):
        hamper(a,(-.571,.195+j*.374,1.024),(.752,.347,.557),KHAKI*.86)
        a.mark(OAK,.012,.728-j*.247)
    a.save('pallet')


def sacks():
    # [FICTIONAL] The visual courses fill one bag at a time. Slumped corners,
    # fabric highlights, folds and loose ends follow the flood relief studies.
    a=Batch()
    rng=np.random.default_rng(835)
    for layer in range(4):
        count=5-layer%2
        for i in range(count):
            length=.674
            center=(i-(count-1)*.5)*length+rng.uniform(-.018,.018)
            angle=rng.uniform(-.113,.113)
            flip=1 if rng.integers(2) else -1
            phase=rng.uniform(0.,6.)
            u=np.array([-1.,-.974,-.93,-.831,-.71,-.56,-.32,-.095,.13,.38,.56,.73,.861,.954,1.])[:,None]
            v=np.arange(16)[None,:]*(2*pi/16)
            # One end is gathered, the other is a turned and sewn edge.
            neck=np.clip((u-.64)/.36,0.,1.)
            base=np.clip((-u-.65)/.35,0.,1.)
            radius=np.maximum(.041,1.-u**6)**.305
            pinches=1.-.19*np.sin(v*5+phase+u*4)**4*(base+neck)
            fold=np.sin(u*13.+v*1.89+phase)
            wrinkle=np.sin(22.*u-4*v+phase)
            x=(u*length*.534+(.002+.018*(base+neck))*np.sin(3*v+phase))*flip
            y=np.sin(v)*radius*pinches*.126*(1.-.73*base**2-.35*neck)
            y+=.0063*fold+.006*wrinkle-.034*neck+.017*base+.016*np.sin(u*3.+phase)
            z=np.cos(v)*(.217*radius*pinches*(1.-neck*.592)+.138*base**2)
            z+=.011*fold+.008*np.cos(17*u+4*v+phase)+.016*np.sin(12*u+phase)*(neck+base)
            rotation=Rotation.from_euler('yx',[angle, rng.uniform(-.105,.105)]).as_matrix()
            pos=[center,.078+layer*.204,.031*layer+rng.uniform(-.036,.036)]
            xyz=np.stack([x,y,z*flip],axis=2)@rotation.T+pos
            dye=rng.choice([WEB,KHAKI*.82,MOSS,CLOTH,rgb('777862'),rgb('697064')])
            shading=1.+.17*wrinkle-.066*np.sin(u*32+phase+v*3)**2-.12*(base+neck)
            cloth_grid(a,xyz,dye,shading,True)
            for front in [0,8]:
                edge=xyz[:,front]
                sign=1 if front==0 else -1
                strip=np.stack([edge+[0.,.008,0.],edge+[0.,-.002,.009*flip*sign],edge+[0.,-.009,0.]],1)
                cloth_grid(a,strip,dye*.76,np.array([[.92,1.36,.66]]))
            top=xyz[-1].mean(0)
            a.rod(top,top+[.022*flip,.009,0.],.026,ROPE*.79,6)
            # Stitched lips at both ends, including the bit of slack over the knot.
            for j in [0,-1]:
                rim=xyz[j]
                c=rim.mean(0)
                edge=rim-c
                out=.012 if j==0 else .081
                final=c+edge*[.3,.14,1.11]+np.array([(-1 if j==0 else 1)*flip*out,.001 if j==0 else -.025,.004])
                if j==-1: final[:,2]+=np.sin(v[0])*.048
                cloth_grid(a,np.stack([rim,final]),dye*.9,1.,True)
                a.face([final[0],final[4],final[8],final[12]],dye*.68)
            a.mark(CANVAS,layer*.225+i*.035,1.5)
    a.save('parapet')

if __name__=='__main__':
    if '--joinery' in sys.argv:
        ppe()
        timber()
        scaffold()
        stations()
        raise SystemExit
    from costume import palette, carry
    palette(OUT)
    for v in range(4): carry(v)
    if '--carried' in sys.argv: raise SystemExit
    ppe()
    scout()
    rollpack()
    baggage(True)
    baggage(False)
    timber()
    scaffold()
    stations()
    supplies()
    sacks()
