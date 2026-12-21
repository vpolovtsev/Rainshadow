"""[FICTIONAL] Tandem crew anchors fitted to the imported seat pans.

All numbers are local to the illustrated meshes. The four sets place a
pilot at the rear and an observer in the forward seat, in that order.
"""
from math import pi, cos, sin
import numpy as np
from airframes import ROOT, OUTPUT, FLEET, rgb, spin, axis, unit, PIT, FRAME, RIM, PIN
from metalwork import (X, UP, Z, INK, FLAT, BOOT, ENAMEL, BRIGHT, BLUE, RED,
                       pod, lamp, tube, curved, cover, hose, sleeves)

# X, Y, Z of hips, body scale. The same anchors locate the deck furniture,
# the pilot's control ball, the seated animation and the close-up lenses.
SEATS={
    'apache':((.002,.079,-2.918,.966),(.003,-.351,-4.489,.937)),
    'storm': ((.0,.306,-1.975,.998),(.0,-.34,-3.604,.985)),
    'hind':  ((.0,-.496,-4.552,.881),(.0,-1.081,-5.948,.859)),
    'cobra': ((.008,-.434,-3.109,.929),(.004,-.748,-4.473,.917)),
}


def seats(name):
    return SEATS[name]


def anchors(folder=OUTPUT):
    lines=['[gd_resource type="Resource" format=3]','','[resource]']
    for i,n in enumerate(FLEET):
        for j,p in enumerate(seats(n)):
            text=','.join(map(str,p))
            lines.append(f'metadata/s{i}{j} = Vector4({text})')
    (folder/'tandem.tres').write_text('\n'.join(lines)+'\n',encoding='ascii',newline='\n')


def decal(target,centre,frame,width,height,band,index):
    from airframes import Panel
    size=512 if band==3 else 256
    w,h=2048,1280
    # Small border to contain the linear filter at normal cockpit distances.
    uv=(np.array([(0,1),(1,1),(1,0),(0,0)])*(size-11)+
        [index*size+5.5,band*256+5.5])/[w,h]
    outline=np.array([[-1.,-1.,0.],[1.,-1.,0.],[1.,1.,0.],[-1.,1.,0.]])
    p=(outline*[width*.5,height*.5,1.])@frame.T+centre
    n=np.broadcast_to(frame[:,2],p.shape)
    target.donor(Panel(p,n,uv,np.array([(0,1,2),(0,2,3)]),0),np.ones(3))


def station(m,k,i):
    from airframes import Skin
    t=Skin()
    cards=Skin()
    colour=rgb(['46493f','33383d','267d7d','414246'][k])
    fabric=rgb(['505440','484e45','60553d','5e604c'][k])
    dark=rgb('1b201e')
    rubber=rgb('27282a')
    silver=rgb('8d8c7e')
    # Pads, shell, shoulder guards, routed harness through a raised headrest.
    rake=spin('x',.132)
    t.box([0.,-.119,-.058],[.439,.109,.501],fabric,.037,spin('x',.037))
    t.box([0.,-.182,-.069],[.461,.071,.519],dark,.025)
    t.box([0.,.251,.173],[.416,.78,.118],fabric,.042,rake)
    t.box([0.,.269,.249],[.463,.889,.077],dark,.026,rake)
    t.box([0.,.669,.228],[.292,.219,.152],rubber,.041,rake)
    for s in (-1,1):
        t.box([s*.205,.305,.124],[.057,.484,.157],dark,.02,rake)
        t.box([s*.202,.53,.137],[.021,.112,.058],silver,.006,rake)
        t.box([s*.207,.52,.122],[.026,.061,.06],BOOT,.008,rake)
        t.pin([s*.198,-.162,-.245],[s*.198,-.317,.155],.026,FRAME)
        t.box([s*.264,-.065,-.201],[.029,.286,.501],FRAME,.007)
        # Grip boots and pedal travel underneath the main panel.
        q=np.array([s*.148,-.32+(.107 if k==3 else (.08 if k==2 else 0.)),-.724+.057*i])
        t.pin(q,q+UP*.228-Z*.051,.022,PIT)
        t.pin(q,q-UP*.057+Z*.173,.019,BOOT)
        heel=q-UP*.057+Z*.173
        t.pin(heel,heel-UP*(.114 if k==1 else .031),.023,FRAME)
        t.box(q+UP*.037,(.137,.091,.035),FRAME,.008,spin('x',-.314))
        for d in (-1,0,1):
            a=q+Z*.021+d*UP*.022
            t.pin(a-X*.055,a+X*.055,.005,PIN,5)
    floor=[-.398,-.463,-.296,-.245][k]
    t.box([0.,floor,-.269],[.479,.052,1.012],PIT,.019)
    t.box([0.,(floor-.177)*.5,-.062],[.417,-floor-.15,.391],FRAME,.019)
    for x,y,z in [(-.259,-.177,-.311),(.069+i*.019,-.231,-.429+i*.024)]:
        t.box([x,.5*(y+floor),z],[.122,y-floor+.026,.136],rubber,.016)
        for j in range(4):
            r=.063-j*.0051
            t.pin([x,y+.009*j-.009,z],[x,y+.009*j+.002,z],r,rubber,12)
    if k==1:
        # Stepped steel tub under the raised rear seat.
        base=-.89-SEATS['storm'][i][1]
        t.box([0.,(base+floor)*.5,-.286],[.858,floor-base,1.136],BOOT,.034)
        t.box([0.,.249,.334],[.831,1.358,.098],PIT,.022,rake)
    if k==2 and i==0:
        t.box([0.,-.026,-.727],[.892,.88,.086],PIT,.026)
    # Side consoles. Leave the whole lever arc clear to the left.
    sideways=spin("x",-pi*.5)
    outside=[.356,.356,.337,.31][k]
    for s in (-1,1):
        q=X*s*outside
        w=[.159,.159,.146,.112][k]
        top=.019 if s>0 else -.026
        bottom=floor+.055 if k>=2 else floor
        t.box(q+[0.,(top+bottom)*.5,-.189],[w,top-bottom,.737],dark,.015)
        for u in range(3):
            origin=q+[0.,top+.001,-.412+.202*u]
            t.box(origin,[w-.007,.014,.195],colour,.003)
            decal(cards,origin+UP*.008,sideways,w-.016,.183,2,
                  ([3,5,7][u]+int(s==1)*(u!=2)) if k==2 else (u+k+i+int(s>0))%3)
            for j in range(3):
                a=origin+UP*.008+X*((j-1)*.037)+Z*.061
                t.pin(a,a+UP*.006,.009,PIN,7)
                t.pin(a,a+UP*.024+Z*(.005 if j%2 else -.007),.004,silver,6)
                if u==1:
                    b=a-Z*.124
                    t.pin(b,b+UP*.022,.018,BOOT,9)
                    t.pin(b+UP*.022,b+UP*.024,.014,RIM if j!=1 else RED,9)
    dashboard(k,i,t,cards,colour)
    x,y,z,scale=seats(m.name)[i]
    for target,part in [(m.cabin,t),(m.fore,cards)]:
        for p,c in zip(part.parts,part.colours):
            p.position=p.position*scale+[x,y,z]
            target.donor(p,c)


def fit(m):
    k=FLEET.index(m.name)
    for i in range(2):
        station(m,k,i)


def dashboard(k,i,t,cards,colour):
    plane=spin("x",[-.264,-.19,-.173,-.134][k])
    x,y,z=plane.T
    distance=[.557,.647,.575,.613][k]-(.055 if i and k==3 else 0.)
    height=[.259,.308,.284,.249][k]-(.027 if k==3 and i else 0.)
    centre=np.array([0.,height,-distance])
    span=[.666,.732,.591 if i else .693,.562 if i else .642][k]
    depth=.305 if k!=3 else .273
    def block(p,size,col,b=.008):
        t.box(p,size,col,b,plane)
    block(centre-z*.107,[span+.036,depth+.043,.193],BOOT,.019)
    block(centre-z*.027,[span,depth,.048],colour)
    block(centre+depth*.509*y-z*.043,[span+.029,.032,.217],PIT)
    t.pin(centre-z*.161,centre-z*.161-UP*(.388 if k==3 else .526),.079,FRAME,12)
    for s in (-1,1):
        a=centre+x*s*(span*.5-.008)
        t.pin(a-y*depth*.47,a+y*depth*.47,.006,PIN,6)
        block(a-z*.13,[.034,depth+.007,.22],FRAME)
        for d in (-1,1):
            q=a+y*d*(depth*.5-.011)
            t.pin(q,q+z*.007,.008,RIM,6)
        foot=centre+s*x*.268
        t.pin(foot,foot+[s*.061,-.354,.097],.036,FRAME,8)

    def gauge(c,diam,number,scroll=False):
        r=.436*diam
        origin=c+z*.008
        block(c+z*.002,[diam,diam,.012],INK)
        tube(t,origin,axis([0.,0.,0.],z),[(-.003,.96*r),(.003,1.009*r),(.007,.987*r),
              (.007,.919*r),(.001,.884*r)],rgb('535655'),n=18)
        decal(cards,origin+z*.0019,plane,diam*.989,diam*.989,int(scroll),number%8)

    def lit(c,w,index):
        block(c,[w+.027,w+.039,.051],FRAME,.012)
        block(c+z*.022,[w+.011,w+.011,.011],INK)
        decal(cards,c+z*.028,plane,w,w,3,index)
        for sign in (-1,1):
            for j in range(5):
                block(c+z*.028+x*w*(j-2)*.189+y*sign*(w*.5+.012),
                      [.017,.009,.009],RIM,.002)
            q=c+x*sign*(w*.5+.006)+z*.02-y*(w*.5+.013)
            t.pin(q,q+z*.021,.011,PIN,7)

    if k in (0,1):
        w=.215 if k==1 else .204
        offset=w*.5+(.087 if k==1 else .066)
        for j in range(2):
            lit(centre+x*offset*(2*j-1),w,[[0,1],[2,3]][i][j] if k==0 else [[1,0],[0,2]][i][j])
        if k==0:
            for r in range(3):
                gauge(centre+y*(1-r)*.089,.086,i*3+r,True)
        else:
            lit(centre,.131,3 if i else 2)
            for s in (-1,1):
                for b in range(4):
                    block(centre+x*.031*(b-1.5)+y*s*.111,[.022,.012,.011],
                          RED if s>0 and b==0 else PIN,.002)
    else:
        w=min(depth*.314,span/6.07)
        seq=[1,7,0,2,4,5,3,6]
        for row in range(2):
            for j in range(6):
                centre_j=centre+y*w*(.211+row)+x*w*(j-2.5)-y*.024
                a=seq[(j+row*6+i*3+k)%8]
                gauge(centre_j,w*.952,a,k==2 or (row+j)%3==0)
        # Lower row and grouped rocker switches.
        for j in range(6):
            pos=centre+x*w*(j-2.5)-y*(depth*.396)
            if j in (0,5) or k==2 and j==2:
                gauge(pos,w*.55,j+i,True)
            else:
                block(pos,[w*.969,.058,.014],INK)
                decal(cards,pos+z*.008,plane,w*.93,.054,2,
                      5+j%2 if k==2 else (j+i)%3)
                for a in (-1,0,1):
                    q=pos+x*a*.025-y*.016
                    t.pin(q,q+z*.019+y*.007,.0045,PIN,7)
