"""[FICTIONAL] Flight helmets, shades, leads and five-point harnesses.

Head and Chest are sockets on the skinned actor. All coordinates are in
their local unscaled rest spaces. Each rigid part is baked once per style,
not rebuilt as the gaze or arms move. The control handle has its own pivot.
"""
from math import sin, cos, pi
import json
import struct
import numpy as np
from airframes import (ROOT, OUTPUT, FLEET, Skin, spin, unit, axis, merged,
                       daylight, rgb, PIN, DARK, FRAME, RIM, BRIGHT, BOOT)
from export import Exhibit
from metalwork import (curved, tube, pod, hose, lamp, sleeves, cover, X, UP,
                       Z, XY, INK, FLAT, TYRE, RED, YELLOW, NICKEL, BLUE)

COATS=('86836b','526167','afae9f','787253')
HARNESS=('525342','44515a','4b5745','5a5945')
INSIDE=rgb('151618')
FABRIC=rgb('353a34')
STRAP=rgb('30302b')
VELCRO=rgb('282a23')
LABEL=rgb('b0a992')


def curved_strap(t,points,width,normal,tone,stitch=False):
    p=np.array(points)
    a=unit(np.broadcast_to(normal,p.shape))
    d=unit(np.gradient(p,axis=0))
    u=unit(np.cross(a,d))
    rows=[]
    for dx,h in ((-.51,0),(-.48,.0012),(-.42,.0019),(.42,.0019),
                 (.48,.0012),(.51,0),(.47,-.0016),(-.47,-.0016)):
        rows.append(p+width*dx*u+h*a)
    curved(t,np.stack(rows,axis=1),tone,invert=True)
    if stitch:
        for s in (-1.,1.):
            v=p+width*.402*s*u+a*.0021
            hose(t,v,.00061,tone*1.83,5)


def bowl(t,k):
    paint=rgb(COATS[k])
    # Elliptical arc over the skull. Cut up above the brow and drop the
    # rear at the mastoid. The foam liner has a smaller, rolled edge.
    a=np.arange(56)*pi/28
    f=np.cos(a)
    s=np.sin(a)
    width=(.113,.115,.114,.112)[k]
    apex=(.237,.24,.246,.242)[k]
    edge=.037+.104*np.clip((f-.047)*1.39,0.,1.)**1.57+.017*np.maximum(0.,-f)
    def ring(u,r=1.,dy=0.):
        taper=1.-.042*np.maximum(-f,0.)-.038*np.maximum(f,0.)
        y=edge+(apex-edge)*np.sin(u*pi*.5)+dy
        # Shape the curved crown with a low shoulder above the earcups.
        scale=(1.-.046*(1-u)**2)*np.cos(u*pi*.5)**.54
        w=width*taper*r*scale
        z=(.126+.013*f)*r*scale
        return np.stack([.002+s*w,y,-f*z-.009],axis=1)
    curved(t,[ring(u) for u in np.r_[np.linspace(.0,.99,18),.999996]],paint,invert=True)
    rim=[ring(u,r,h) for u,r,h in ((.032,1.007,.0),(.008,1.012,0),
         (.0,1.014,-.001),(.0,.989,-.003),(.0,.923,-.003),(.009,.874,.0),
         (.039,.852,.005),(.081,.847,.01))]
    curved(t,rim,STRAP)
    curved(t,[ring(.041,1.003),ring(.05,1.006),ring(.061,1.002)],paint*1.22,invert=True)
    for side in (-1.,1.):
        d=np.array([side,0,0])
        p=np.array([side*.105+.002,.079,.022])
        # Cushion, shell bead and latch. The hardware projects below the
        # crown, as in the close pass of the Apache cockpit.
        rot=spin("y",side*-.123)@spin("x",side*.13)
        pod(t,p,(.027,.061,.052),STRAP,rot,20,10)
        pod(t,p+d*.006,(.029,.056,.048),paint*.667,rot,20,10)
        arm=p+d*.032
        t.pin(arm-d*.004,arm+d*.006,.022,BOOT,14)
        t.pin(arm,arm+d*.008,.017,RIM,16)
        t.pin(arm+d*.004,arm+d*.009,.009,paint,10)
        # A coiled lead and the black clevis crossing the side.
        hose(t,[arm-.021*Z+.002*UP,arm-.026*Z+.041*UP,
                p+d*.019+UP*.068-Z*.038,p+d*.009+UP*.082-Z*.059],.0044,VELCRO,8)
        strap=np.array([[.108,.113,-.032],[.111,.134,-.006],
                   [.107,.14,.022],[.099,.147,.05],[.083,.149,.072],
                   [.051,.144,.097],[.012,.142,.116]])*[side,1,1]
        curved_strap(t,strap,.017,d,STRAP)
        t.pin(arm+UP*.018,strap[1],.004,BOOT,8)
        for z,y,x in ((-.061,.171,.093),(-.022,.127,.109),(.062,.141,.098),
                      (.071,.092,.087),(.069,.157,.077)):
            screw=np.array([x*side+.002,y,z])
            t.pin(screw-d*.031,screw+d*.006,.0042,RIM,8)
            t.pin(screw,screw+d*.0068,.0021,PIN,6)
        # The chin strap follows the curved jaw rather than crossing the cheek.
        route=np.array([[.097,.064,-.006],[.092,.031,-.032],[.082,.009,-.053],
          [.058,-.012,-.085],[.035,-.028,-.092],[-.002,-.037,-.093]])*[side,1,1]
        curved_strap(t,route,.016,[side,-.49,-.22],STRAP)
        t.box(route[2],[.013,.025,.018],PIN,.003,spin("y",-.341*side))
    # Rear keeper, plugs and strain relief.
    pod(t,[.002,.105,.101],(.071,.044,.027),paint*.722,n=20,steps=9)
    t.box([.002,.11,.108],(.106,.063,.029),paint*.784,.011)
    t.box([.002,.11,.123],(.084,.041,.008),STRAP,.009)
    for i in range(5):
        t.pin([-.031,.097+.006*i,.127],[.034,.097+.006*i,.127],.0012,FLAT,6)
    t.box([.008,.14,.124],(.047,.01,.002),LABEL)
    t.box([.003,.14,.125],(.032,.006,.002),BOOT)
    for side in (-1.,1.):
        p=np.array([side*.073,.056,.085])
        t.pin(p-.009*Z,p+.018*Z,.009,BOOT,10)
        t.pin(p+.012*Z,p+.021*Z,.006,RIM,10)
        t.pin(p+.019*Z,p+.029*Z,.004,INK,10)


def shades(t,glass,k):
    # Tinted curved shield beneath a separate articulated brow. The left and
    # right mounting pivots rise into the crown and remain clear of the eyes.
    a=np.linspace(-1.11,1.11,32)
    x=.119*np.sin(a)
    f=np.cos(a)
    cut=[.055,.06,.064,.069][k]
    def row(u,h=0.):
        notch=.023*np.exp(-np.square(a/.18))
        c=cut+.021*(1.-f)+notch
        y=c+(.169-c)*u
        z=-.043-(.111+h)*f-.014*np.sin(pi*u)
        return np.stack([x+.003,y,z],axis=1)
    curved(glass,[row(i) for i in np.linspace(0.,1.,9)],
           rgb(('202422','1a2c30','332925','282b20')[k]),invert=True,loop=False)
    for band in (0.,1.):
        hose(t,row(band),.0028,BOOT,6)
    for j in (0,-1):
        hose(t,[row(u)[j] for u in np.linspace(.0,1.,8)],.0032,BOOT,6)
    for side in (-1.,1.):
        p=np.array([.103*side,.144,-.057])
        q=p+np.array([-.004*side,.011,-.042])
        s=side*X
        t.pin(p-s*.023,p+s*.008,.026,FRAME,16)
        t.pin(p,p+s*.011,.019,BOOT,16)
        t.pin(p,p+s*.013,.009,PIN,10)
        t.box(q,(.014,.015,.058),FRAME,.004,spin('x',-.154))
        t.pin(q-.029*Z,q-.033*Z-s*.013,.0098,BOOT,10)
        t.pin(p-.006*UP,p-.026*UP-Z*.047,.0068,BOOT,8)
        t.pin(p+.005*s,p+.006*s,.0081,PIN,7)
    def arch(u):
        w=x*(1.-.449*u)
        y=.143+f*.009+np.sin(u*pi*.5)*.086
        z=-.046-(.124-.082*u*u)*f
        return np.stack((w+.003,y,z),axis=1)
    curved(t,[arch(u) for u in np.linspace(0,1,10)],FLAT if k!=2 else FRAME,
           invert=True,loop=False)
    for j in (0,-1):
        hose(t,[arch(u)[j] for u in np.linspace(0.,1.,8)],.0048,VELCRO,6)
    hose(t,arch(0),.0041,VELCRO,7)
    if k==0:
        # Monocular bracket low on the front, ribbed brow and a rear latch.
        t.box([.048,.122,-.154],(.029,.034,.051),BOOT,.004)
        t.pin([.048,.114,-.177],[.056,.098,-.183],.0135,RIM,12)
        t.box([.048,.087,-.174],(.049,.046,.028),INK,.003)
        lamp(t,[.048,.088,-.19],-Z,.016,BLUE)
        t.box([0.,.194,-.163],(.08,.043,.026),BOOT,.008,spin("x",.549))
        t.box([0.,.219,.061],(.071,.029,.049),INK,.005,spin("x",.61))
        t.box([0.,.209,.068],(.082,.026,.046),FRAME,.008,spin("x",.553))
        for u in (.687,.826):
            hose(t,arch(u),.00283,FRAME,7)
    elif k==1:
        t.box([0.,.194,-.156],(.089,.053,.042),FRAME,.01,spin("x",.338))
        for s in (-1.,1.):
            lamp(t,[s*.024,.195,-.175],-Z,.017,BLUE)
            t.box([s*.082,.178,-.121],(.013,.027,.058),RIM,.004)
    else:
        t.box([.0,.204,-.157],(.034,.044,.016),FRAME,.004,spin("x",.523))
        for j in range(5):
            t.pin([-.013,.189+j*.006,-.177+j*.003],[.013,.189+j*.006,-.177+j*.003],
                  .0016,BOOT,7)
    # Bend the microphone arm around the jaw line, above the lip.
    p=[[-.128,.066,-.003],[-.131,.044,-.057],[-.112,.036,-.113],
       [-.073,.024,-.139],[-.021,.023,-.143]]
    hose(t,p,.0037,INK,9)
    t.pin(p[0],p[1],.006,FRAME,10)
    pod(t,p[-1],(.021,.011,.012),STRAP,n=14,steps=8)
    t.pin([-.131,.062,.013],[-.126,.061,.013],.012,RIM,10)
    p=[[-.123,.058,.022],[-.118,.026,.062],[-.112,.013,.099],
       [-.079,.018,.128],[-.041,.044,.133],[-.023,.085,.115]]
    hose(t,p,.0051,BOOT,8)


def gear(t,k):
    colour=rgb(HARNESS[k])
    khaki=rgb(('72705b','525960','646958','70715c')[k])
    # Shoulder webbing is swept over the clavicle and into the lap buckle.
    # Aim each local rail along the outside of a bend in the fabric.
    for side in (1.,-1.):
        web=np.array([[.117,.047,.119],[.129,.139,.122],[.137,.221,.12],
                [.134,.281,.111],[.127,.32,.077],[.123,.341,.037],
                [.121,.342,-.017],[.12,.329,-.074],[.123,.308,-.142],
                [.12,.27,-.181],[.111,.223,-.188],[.113,.184,-.187],
                [.104,.113,-.191],[.097,.072,-.198],[.077,.025,-.206],
                [.057,-.018,-.211],[.024,-.047,-.218]])*[side,1.,1.]
        n=unit(np.cross(X,np.gradient(web,axis=0)))
        curved_strap(t,web,.067,n,colour,True)
        curved_strap(t,web+.0023*n,.039,n,khaki,True)
        for i in (11,13):
            p=web[i]-Z*.006
            t.box(p,[.06,.052,.008],BOOT,.005)
            for j in (-1.,1.):
                q=p+UP*j*.024-Z*.006
                t.pin(q-X*.029,q+X*.029,.003,PIN,8)
                q=p+X*j*.028-Z*.005
                t.pin(q-UP*.026,q+UP*.026,.003,BRIGHT,8)
            t.box(p-Z*.008,[.039,.03,.006],colour,.003)
        q=web[10]
        t.box(q-Z*.008,[.024,.044,.012],FLAT,.004)
        t.pin(q-X*.019+UP*.021-Z*.013,q+X*.019+UP*.021-Z*.013,.004,PIN,8)
        t.pin(q-X*.019-UP*.022-Z*.013,q+X*.019-UP*.022-Z*.013,.004,PIN,8)
        q=web[14]
        t.box(q-Z*.018,[.046,.061,.024],colour*.65,.008,spin('z',-.361*side))
        t.box(q-Z*.027,[.039,.035,.011],khaki,.004,spin('z',-.361*side))
        p=np.array([[.18,-.112,-.126],[.154,-.111,-.173],[.119,-.097,-.19],
                    [.079,-.079,-.201],[.031,-.059,-.22]])*[side,1.,1.]
        curved_strap(t,p,.051,[-.04,-.15,-1.],colour,True)
    c=np.array([0.,-.057,-.229])
    t.pin(c+Z*.016,c-Z*.005,.046,STRAP,20)
    t.pin(c,c-Z*.009,.04,BRIGHT,20)
    t.pin(c-Z*.004,c-Z*.013,.032,FLAT,16)
    t.box(c-Z*.014,(.059,.019,.009),RIM,.004,spin("z",.27))
    t.pin(c-Z*.014,c-Z*.022,.011,RED,16)
    for j in range(5):
        a=j*pi*.4
        p=c+.037*np.array([cos(a),sin(a),0.])
        t.pin(p,p-.013*Z,.0036,PIN,6)
    cord=np.array([[.091,.218,-.195],[.061,.233,-.188],
          [.054,.295,-.132],[.079,.357,-.051],[.099,.372,.023],
          [.093,.335,.095],[.082,.309,.129],[.058,.274,.134]])
    hose(t,cord,.0054,STRAP,8)
    t.box([.062,.241,-.196],[.025,.046,.017],BOOT)
    t.box([.062,.241,-.207],[.019,.023,.005],RED)
    for i in range(6):
        t.pin([.131,.251+i*.005,-.172],[.162,.251+i*.005,-.154],.002,PIN,7)


def handle(t,left):
    # The artist's origin is at the grip centre in both cases. The game
    # rocks the whole lever around its base, then solves the palm around it.
    t.pin([0.,-.089,0.],[0.,.048,0.],.019,STRAP,15)
    for i in range(8):
        d=-.059+i*.012
        t.pin([0.,d,0.],[0.,d+.007,0.],.021,BOOT,14)
    t.pin([0.,.045,0.],[0.,.061,0.],.023,RIM,16)
    t.box([0.,.084,-.001],(.054,.072,.047),INK,.009)
    t.box([-.006,.09,.019],(.047,.059,.011),FLAT,.008)
    for j in range(2):
        p=np.array([-.014+j*.024,.093,.023])
        lamp(t,p,Z,.008,RED if j==int(left) else PIN)
    t.pin([0.,.093,0.],[0.,.135,0.],.014,BOOT,12)
    t.pin([0.,.123,0.],[0.,.136,0.],.019,RIM,14)
    t.pin([0.,-.061,0.],[0.,-.094,0.],.022,FRAME,16)
    p=[0.,-.084,0.]
    q=[0.,-.14 if left else -.172,-.026]
    b=[0.,-.328 if left else -.477,-.066 if left else -.096]
    t.pin(p,q,.016,RIM,12)
    t.pin(q,b,.014,FRAME,12)
    t.pin(np.asarray(q)+UP*.012,np.asarray(q)-UP*.014,.02,BRIGHT,12)
    pod(t,b,(.046,.035,.047),STRAP,n=14,steps=5)


class FlightWear(Exhibit):
    def __init__(self,name):
        super().__init__(name)
        self.data['asset'].update(generator="Rainshadow aviation wardrobe")
        self.data['nodes']=[dict(name="Aviator",children=[])]
        self.data['meshes']=[]

    def component(self,s,part,ao=True):
        p=merged(s.parts)
        colours=np.vstack(s.colours).astype('f')
        if ao:
            colours*=np.minimum(1.,daylight(s.parts,21)+.061)[:,None]
        uv=p.position[:,[0,1]]+p.position[:,2:3]*np.array([.663,-.461])
        nodes=self.data['nodes']
        bags=self.data['meshes']
        nodes[0]['children'].append(len(nodes))
        nodes.append(dict(name=part,mesh=len(bags)))
        bags.append(dict(name=part,primitives=[]))
        self._emit(p.position,p.normal,uv,p.faces,colours,part,None,None,None,False)
        if len(bags)>1:
            bags[-1]['primitives'].append(bags[0]['primitives'].pop())
        mat=self.data['materials'][-1]
        if part=='Shield':
            mat.update(alphaMode='BLEND',doubleSided=False)
            mat['pbrMetallicRoughness'].update(roughnessFactor=.129,metallicFactor=.221,
                                              baseColorFactor=[1.,1.,1.,.617])

    def store(self,path):
        self.data["buffers"]=[dict(byteLength=len(self.blob))]
        j=json.dumps(self.data,separators=(',',':')).encode()
        j+=b' '*(-len(j)%4)
        with path.open("wb") as f:
            f.write(struct.pack("<4sIII4s",b"glTF",2,len(j)+len(self.blob)+28,len(j),b"JSON"))
            f.write(j)
            f.write(struct.pack("<I4s",len(self.blob),b"BIN\0"))
            f.write(self.blob)


def wardrobe(k,folder=OUTPUT):
    wear=FlightWear(FLEET[k])
    crown,glass,harness,left,right=[Skin() for _ in range(5)]
    bowl(crown,k)
    shades(crown,glass,k)
    gear(harness,k)
    handle(left,True)
    handle(right,False)
    for s,name in zip((crown,glass,harness,left,right),
                      ("Crown","Shield","Straps","Lever","Stick")):
        wear.component(s,name,name!="Shield")
    wear.store(folder/("aviator%d.glb"%k))


if __name__=='__main__':
    for i in range(len(FLEET)):
        wardrobe(i)
