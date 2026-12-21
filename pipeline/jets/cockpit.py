"""[FICTIONAL] One or two active stations. Rig and glass coordinates in mesh space.

Hands and feet meet the same small pilot controls drawn by the animation
controller. The instruments are an invented moving prop for the unit viewer.
"""
from carrier import *
from hood import canopy
from booths import dashboard, decal
from metalwork import (UP,X,Z,INK,YELLOW,RED,cover,curved,hose,sleeves,tube,pod)

CHAIRS={
    'falcon': ((0.,.263,-3.367,.921),),
    'chengdu':((0.,.43,-4.116,.972),),
    'flanker':((0.,.407,-4.996,.955),),
    'phantom':((0.,.212,-4.751,.921),(0.,.423,-3.187,.908))
}
def seats(name):return CHAIRS[name]


def anchors(folder=OUTPUT):
    rows=['[gd_resource type="Resource" format=3]','','[resource]']
    for k,name in enumerate(NAMES):
        for j,seat in enumerate(seats(name)):
            rows.append(f'metadata/s{k}{j} = Vector4('+','.join(map(str,seat))+')')
    (folder/'pilots.tres').write_text('\n'.join(rows)+'\n',encoding='ascii',newline='\n')


def chair(t,k):
    cloth=rgb(['505842','504e41','444739','635e4a'][k])
    strap=rgb(['89815c','777056','9c924f','85775e'][k])
    tilt=spin('x',[.259,.173,.172,.144][k])
    # Narrow cushion pan, moulded back and two exposed guide rails.
    t.box([0.,-.123,-.077],[.433,.127,.524],cloth,.034,spin('x',.093))
    t.box([0.,-.197,-.036],[.472,.066,.514],FRAME,.019)
    def pad(x,y,z,dims,col,r=.012):
        t.box(tilt@np.array([x,y,z])+[0.,0.,.115],dims,col,r,tilt)
    pad(0,.244,.056,[.45,.939,.069],BOOT)
    pad(0,.293,-.024,[.421,.71,.089],cloth,.036)
    pad(0,.646,.026,[.341,.239,.182],PIT,.029)
    pad(0,.692,-.087,[.24,.218,.096],cloth,.036)
    for side in (-1,1):
        pad(side*.205,.301,-.063,[.047,.437,.124],strap)
        pad(side*.214,.573,-.046,[.036,.093,.14],RIM)
        pad(side*.183,.226,.101,[.045,1.117,.034],RIM)
        pad(side*.184,.491,.122,[.019,.57,.024],PIN)
        pad(side*.126,.617,-.045,[.072,.054,.079],BOOT)
        pad(side*.088,.49,-.118,[.046,.298,.029],strap)
        pad(side*.088,.385,-.131,[.053,.05,.022],PIN)
        # Hose ends are fixed to the headrest, clear of the moving helmet.
        q=tilt@np.array([side*.122,.728,.043])+[0.,0.,.115]
        hose(t,[q,q+UP*.049+X*side*.012,q+X*side*.055+UP*.05,
                q+X*side*.063-UP*.229],.014,BOOT,8)
    if k==3:
        for s in (-1,1):
            theta=np.linspace(.06,3.085,14)
            p=[np.array([(.08+.079*np.cos(u))*s,.746+.069*np.sin(u),.204-.021*np.sin(u)]) for u in theta]
            for i in range(13):t.pin(p[i],p[i+1],.012,INK if i%2 else YELLOW,7)


def sides(t,cards,k,i):
    dark=rgb(['353a3e','313b43','307670','4b4d4d'][k])
    for s in (-1,1):
        # Rounded outboard panels underneath the canopy rail.
        q=X*s*.333
        top=.055 if s>0 else -.012
        t.box(q+[0.,top-.088,-.18],[.144,.176,.861],PIT,.024)
        t.box(q+[s*.065,top+.12,-.184],[.023,.374,.866],dark,.01,spin('z',.051*s))
        for j in range(4):
            a=q+UP*top+Z*(-.488+.209*j)
            t.box(a,[.139,.01,.205],dark*.834)
            decal(cards,a+UP*.0055,spin('x',-np.pi*.5),.132,.199,2,(j+2*k+int(s>0))%8)
            for h in (-1,0,1):
                o=a+X*h*.041+Z*.067
                t.pin(o,o+UP*.014,.01,BOOT,7)
                t.pin(o+UP*.012,o+UP*.035-Z*.005,.0046,PIN,6)
                if h==0 and s>0:t.pin(o-Z*.062,o-Z*.062+UP*.026,.019,RIM,9)
        heel=UP*(-.327+[0.,0.,.082,.108][k])+Z*(-.574+.057*i)+X*s*.148
        t.pin(heel+Z*.083-UP*.092,heel-Z*.151+UP*.043,.018,RIM)
        t.box(heel-Z*.148+UP*.032,[.128,.111,.028],BOOT,.008,spin('x',-.282))
        t.pin(heel-Z*.128-X*.061,heel-Z*.128+X*.061,.017,FRAME,8)
    floor=[-.397,-.421,-.317,-.27][k]
    t.box([0.,floor,-.221],[.781,.042,1.219],PIT,.025)
    t.box([0.,.244,.406],[.733,1.116,.114],BOOT,.019,spin('x',.09))
    # Enclose the footwell. The dark front bulkhead stops under the hood.
    t.box([0.,-.098,-.857],[.789,.813,.042],BOOT,.016)
    for s in (-1.,1.):
        t.box([.399*s,-.039,-.249],[.021,.669,1.257],PIT,.006)
    if k==0:
        # Low bridge, button box, arm rest and small loop below the dials.
        t.box([0.,.041,-.571],[.151,.327,.17],PIT,.021)
        t.box([.319,.126,-.071],[.134,.078,.199],BOOT,.019)
        t.box([.299,.144,-.254],[.094,.064,.082],RIM,.016)
        t.box([0.,.429,-.527],[.198,.09,.107],INK,.007)
        for col in range(6):
            for row in range(4):
                q=np.array([(col-2.5)*.029,.429+(row-1.5)*.02,-.473])
                t.box(q,[.02,.014,.012],RIM,.003)
                t.box(q+Z*.006,[.012,.003,.002],PIN)
        curve=[np.array([.044*np.cos(a),.004+.028*np.sin(a),-.33]) for a in np.linspace(0,2*np.pi,28)]
        for j in range(len(curve)-1):
            t.pin(curve[j],curve[j+1],.0074,YELLOW if j%5 else INK,8)
        t.pin([.0,-.02,-.33],[.0,-.105,-.336],.011,FRAME)
    lever=(.281,-.249,-.391) if k==0 else (.069+i*.019,-.231,-.429+i*.024)
    for x,y,z in [(-.259,-.177,-.311),lever]:
        t.box([x,.5*(y+floor),z],[.129,y-floor+.046,.134],INK)
        for j in range(4):
            t.pin([x,y+.014*j-.009,z],[x,y+.014*j+.002,z],.069-j*.009,RIM,10)
    dashboard(k,i,t,cards,dark)


def hood(t,glass,k,i):
    # Dark coaming, two fasteners, small clear combiner and optical well.
    z=[-.588,-.641,-.591,-.619][k]+(.04 if i else 0.)
    y=[.441,.48,.47,.421][k]-(.044 if i else 0.)
    c=np.array([0.,y,z])
    t.box(c,[.67,.055,.205],BOOT,.019,spin('x',-.021))
    for s in (-1,1):
        q=c+X*s*.26+UP*.026
        t.pin(q,q+UP*.008,.012,FRAME,8)
    if i:
        t.box(c+UP*.075,[.357,.118,.195],PIT,.025)
        for s in (-1,1):t.pin(c+UP*.058+X*.12*s,c+UP*.129+X*.12*s,.017,FRAME,9)
        return
    c=c+UP*.038
    t.box(c,[.21,.052,.159],INK,.021)
    tube(t,c,axis(np.zeros(3),UP),[(.023,.059),(.036,.05),(.036,.002)],rgb('23523b'),16)
    lean=spin('x',-.234)
    o=np.array([.0,[.674,.681,.687,.641][k],z-.017])
    x,v,a=lean.T
    # Keep the combiner distinct from the canopy. Its UVs carry the live
    # attitude artwork and its rim can be seen edge-on from the other side.
    outline=np.array([(-.083,-.105),(.083,-.105),(.109,.079),(.097,.111),
                      (.0,.12),(-.097,.111),(-.109,.079)])
    corners=np.array([o+x*u+v*h for u,h in outline])
    normals=np.broadcast_to(a,corners.shape)
    uv=outline/[.218,-.225]+[.5,.53333]
    faces=np.array([(0,j,j+1) for j in range(1,6)])
    glass.donor(Panel(corners,normals,uv,faces,0),LENS)
    hose(t,corners[2:7],.0034,PIN,8)
    for s in (-1,1):
        q=o+x*s*.083-v*.105
        edge=o+x*s*.109+v*.079
        t.pin(q,edge,.0094,BOOT,10)
        t.pin(q-Z*.085-UP*.033,q+v*.116,.011,RIM,9)
        t.pin(c+s*x*.079,q,.014,FRAME,10)
        t.pin(c+s*x*.076-Z*.079,q-Z*.085-UP*.033,.009,BOOT,8)
        for step in (.24,.76):
            at=q*(1-step)+edge*step
            t.pin(at,at+a*.012,.006,PIN,8)


def furnish(m):
    k=NAMES.index(m.name)
    canopy(m)
    for i,(x,y,z,f) in enumerate(seats(m.name)):
        t,cards,glass=Skin(),Skin(),Skin()
        chair(t,k)
        sides(t,cards,k,i)
        hood(t,glass,k,i)
        for target,s in ((m.cabin,t),(m.fore,cards),(m.combiner,glass)):
            for p,c in zip(s.parts,s.colours):
                p.position=p.position*f+[x,y,z]
                target.donor(p,c)
    return m
