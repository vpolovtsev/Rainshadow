"""[FICTIONAL] Flight-specific helmets, shields, face cups, and oxygen fittings.

The scored bead on the connector matches the animated hose endpoint in
code/flight/hose.gd. Preserve the head and chest axes of the rotary rig.
"""
from carrier import *
from metalwork import (UP,X,Z,INK,WHITE,BLUE,cover,curved,hose,sleeves,tube,pod)
from gear import FlightWear, bowl, curved_strap, COATS, gear, handle

PAINTS=('484a49','d0d5d0','deded2','d6d6cc')
TINTS=('49332a','273539','4b3531','3d352f')
MASKS=('575c55','acaea3','8c918c','454840')
STRAP=rgb('222421')


def shield(frame,lens,k):
    # One wrapping shield, with an upper return bolted to a brow band.
    a=np.linspace(-1.295,1.295,49)
    f=np.cos(a)
    width=(.129,.126,.134,.126)[k]
    apex=(.181,.166,.156,.154)[k]
    paint=rgb(PAINTS[k])
    def row(t):
        low=.042+.038*(1.-f)+.024*np.exp(-np.square(a/.177))
        y=low+(apex+.012*f-low)*t
        x=width*np.sin(a)*(1.-.054*t**3)
        z=-.032-f*(.136+.012*np.sin(2.83*t)-.009*t*t)
        return np.stack([x+.002,y,z],1)
    curved(lens,[row(t) for t in np.linspace(0.,1.,14)],rgb(TINTS[k]),
           invert=True,loop=False)
    hose(frame,row(.0)[::2],.0028,STRAP,6)
    for j in (0,-1):hose(frame,[row(t)[j] for t in np.linspace(0.,1.,6)],.0036,BOOT)
    for s in (-1,1):
        foot=np.array([s*.119,.131,-.029])
        frame.pin(foot-.016*X*s,foot+.006*X*s,.024,RIM,16)
        frame.pin(foot,foot+.009*X*s,.018,INK,16)
        frame.pin(foot+.006*X*s,foot+.012*X*s,.008,PIN,12)
        frame.box(foot-Z*.024,(.013,.023,.057),BOOT,.004,spin('x',-.178))
    base=row(1.)
    top=[]
    for t in np.linspace(0.,1.,13):
        x=(base[:,0]-.002)*(1.-.563*t*t)
        y=base[:,1]-.006+.009*f+(.228-apex)*np.sin(1.522*t)
        z=base[:,2]-.008*f+.113*t**1.77*f
        top.append(np.stack((x+.002,y,z),axis=1))
    curved(frame,top,paint*.946,invert=True,loop=False)
    hose(frame,top[0][::2],.004,STRAP)
    if k==2:
        frame.box([.0,.191,-.156],[.115,.044,.031],RIM,.009,spin('x',.358))
        for j in (-1,1):
            frame.box([.036*j,.197,-.166],[.034,.019,.019],FRAME,.005,spin('x',.309))
        hose(frame,[[.001,.195,-.172],[.002,.166,-.177],[.002,.071,-.18]],.0035,BOOT)
    elif k==0:
        frame.box([0.,.209,-.144],[.064,.032,.022],BOOT,.005,spin('x',.682))
        for j in (-1,1):
            frame.pin([j*.016,.211,-.159],[j*.016,.212,-.161],.004,PIN,8)
    elif k==1:
        # A painted blue crown device.
        pod(frame,[.002,.198,-.16],[.016,.009,.004],BLUE,n=14,steps=5)
    else:
        for j in (-1.,1.):
            p=np.array([.041*j,.197,-.145])
            frame.pin(p,p+[.026*j,.018,.032],.0042,INK,7)


def face(t,k):
    dark=rgb(MASKS[k])
    # The rim carries the face cup back into the cheeks on both sides.
    pitch=spin('x',.384)
    c=np.array([0.,.016,-.141])
    a=np.arange(34)*np.pi/17
    def row(z,width,height,drop=.0):
        # The fitted masks vary from a faceted lower half to a narrow,
        # rounded chin. Use separate silhouettes even at a distance.
        exponent=(.72,1.,.66,.79)[k]
        def power(v):
            return np.sign(v)*np.abs(v)**exponent
        t=power(np.cos(a))
        w=width*(1.-(.224,.13,.519,.347)[k]*t)*[.903,.997,.877,.944][k]
        depth=z+(.008 if k in (0,2) else .004)*np.sin(a)**2
        q=np.stack((w*power(np.sin(a)),height*t+drop,depth),1)
        return q@pitch.T+c
    rings=[row(.046,.053,.063),row(.024,.069,.072),
           row(.008,.071,.069),row(-.011,.068,.063)]
    curved(t,rings,STRAP,invert=True)
    curved(t,[rings[-2],row(-.017,.065,.063),row(-.034,.05,.05,-.008),
           row(-.041,.032,.035,-.015),row(-.04,.001,.002,-.017)],dark,invert=True)
    # Two yoke straps over the jaw and a ratchet between the helmet and cup.
    for s in (-1,1):
        side=X*s
        foot=c+side*.055+Z*.006-UP*.009
        for upper in (.005,.039):
            run=[foot+UP*upper,side*.081+UP*(.008+upper)-Z*.1,
                 side*.102+UP*(.016+upper)-Z*.063,side*.114+UP*(.032+upper)-Z*.024]
            curved_strap(t,np.array(run),.013,side,BOOT)
        buckle=side*.082+UP*.03-Z*.098
        t.box(buckle,(.015,.043,.022),RIM,.004,spin('y',-.537*s))
        t.pin(buckle,buckle+.012*side,.005,PIN,7)
        t.pin(foot-side*.005,foot+side*.012,.015,dark,12)
        t.pin(foot+side*.012,foot+side*.014,.008,INK,10)
    stem=np.array([.0,-.033,-.183])
    d=unit(np.array([0.,-.776,-.628]))
    b=axis(np.zeros(3),d)
    tube(t,stem,b,[(-.052,.023),(-.026,.027),(-.024,.031),(-.014,.029),
         (-.01,.022),(.005,.021)],dark*.864,20)
    for r in (-.021,-.013,-.004):
        tube(t,stem,b,[(r-.001,.024),(r,.026),(r+.002,.026),(r+.003,.024)],
             RIM if r==-.013 else STRAP,20)
    # Slant valve / spare outlet.
    side=np.array([-.034,.014,-.168])
    if k in (0,3):
        radius=.019 if k==0 else .027
        for s in ([-1] if k==0 else [-1,1]):
            v=side*[-s,1.,1.]
            b=axis([0.,0.,0.],[.518*s,.11,-1.])
            tube(t,v,b,[(-.016,radius),(.012,radius),(.014,radius*.77),(.015,.001)],FRAME,16)
            for h in (-.007,.0,.007):
                t.pin(v+b@[.016,h,-.009],v+b@[.016,h,.009],.002,PIN,6)
    if k==0:
        q=np.array([.031,.003,-.173])
        t.box(q,[.023,.034,.011],RIM,.003,spin('y',-.395))
        for k in range(4):
            t.pin(q+[-.01,k*.006-.008,-.012],q+[.008,k*.006-.008,-.006],.0018,INK,7)
    elif k==1:
        t.pin([.046,.015,-.152],[.077,.017,-.177],.009,RIM,12)
        t.pin([.075,.017,-.175],[.083,.017,-.18],.013,BOOT,16)
    elif k==2:
        v=np.array([.0,.009,-.177])
        t.box(v,[.026,.036,.011],RIM,.004,spin('x',.185))
        t.pin(v+[.0,-.007,-.006],v+[.0,-.007,-.009],.005,PIN,10)
        for s in (-1,1):
            p=np.array([.043*s,-.021,-.153])
            t.pin(p-X*.011*s,p+X*.026*s-Z*.009,.021,FRAME,16)


def thumbrest(t,k,left):
    # Wrap the generic hand target with a canted grip crown. Twin rollers,
    # recessed buttons and a stepped boot leave the palm patch unchanged.
    handle(t,left)
    side=1. if left else -1.
    a=np.array([.009*side,.121,.008])
    v=unit(np.array([.122*side,.754,.645]))
    c=rgb(['36383a','3a3939','454a48','383433'][k])
    pod(t,a,[.039,.023,.037],c,n=23)
    t.pin(a-.006*v,a+.019*v,.033,STRAP,24)
    t.pin(a+.018*v,a+.023*v,.031,RIM,24)
    t.pin(a+.021*v,a+.025*v,.029,INK,24)
    right=np.cross(v,X)
    for i,(x,z) in enumerate([(-.012,.01),(.012,.009),(.0,-.012)]):
        q=a+v*.025+x*X*side+right*z
        t.pin(q,q+.004*v,.008,PIN,14)
        hue=rgb('953229') if i==int(left) else (FRAME if i else BOOT)
        t.pin(q+.003*v,q+.006*v,.006,hue,16)
        if i==2:
            t.box(q+.006*v,(.018,.006,.011),STRAP,.002)
            for h in range(3):
                o=q+.011*v+X*(h-1)*.004
                t.pin(o,o-.004*right,.0014,PIN,6)
    anchor=a-X*side*.029-UP*.014-Z*.018
    t.pin(anchor,anchor-X*side*.013,.013,BOOT,12)
    t.pin(anchor-X*side*.011,anchor-X*side*.021,.008,FRAME,10)
    t.box([-.012*side,.052,-.028],[.018,.035,.017],RIM,.004,spin('x',.24))


def wardrobe(k,folder=OUTPUT):
    wear=FlightWear(NAMES[k])
    wear.data['asset'].update(generator='Rainshadow high canopy wardrobe')
    crown,glass,harness,left,right=[Skin() for _ in range(5)]
    bowl(crown,k)
    for i,c in enumerate(crown.colours):
        original=rgb(COATS[k])
        if np.allclose(c[0],original,atol=.0001):
            crown.colours[i]=np.broadcast_to(rgb(PAINTS[k]),c.shape)
    shield(crown,glass,k)
    face(crown,k)
    gear(harness,k)
    thumbrest(left,k,True)
    thumbrest(right,k,False)
    for s,name in zip((crown,glass,harness,left,right),
                      ('Crown','Shield','Straps','Lever','Stick')):
        wear.component(s,name,name!='Shield')
    wear.store(folder/('jetcrew%d.glb'%k))
