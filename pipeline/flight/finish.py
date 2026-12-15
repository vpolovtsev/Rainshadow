# [FICTIONAL] Rendered vehicle fittings, shape and finish are game art.
"""Paint shop for the inert flight shells. All image data are baked offline."""
import cv2
import numpy as np
from PIL import Image
from source import REFERENCE, NAMES
from plates import draw

# sRGB, observed in sun and open shade. Not a team-colour overlay.
# Base, secondary and faded patches, top-side contrast, fictional tail number.
PAINT = {
    'falcon': ((156,161,160),(102,114,124),(164,168,169),.94,'083'),
    'chengdu': ((148,157,164),(112,122,134),(158,163,169),.9,'524'),
    'flanker': ((141,161,173),(79,108,124),(175,190,191),.93,'35'),
    'phantom': ((102,111,83),(61,75,57),(161,130,88),.98,'334'),
    'apache': ((132,125,98),(86,81,69),(139,131,109),.99,'035'),
    'storm': ((96,103,93),(71,76,72),(127,130,118),1.,'715'),
    'hind': ((124,129,92),(74,88,62),(172,153,102),1.,'19'),
    'cobra': ((127,121,87),(87,88,65),(139,131,95),.97,'407')
}
SIZE = 2048
SPLIT = 736


def u8(x):
    return np.clip(x,0,255).astype('uint8')


def grime(rng):
    # Mottled enamel, scratches and paint repairs borrowed from the actual
    # wing. Random patch offsets, reflected borders, no faces or emblems.
    photo = Image.open(REFERENCE/'photos/falcon-0.jpg').convert('L')
    crop = np.asarray(photo.crop((2560,1390,2850,1538)), dtype='f')
    relief = crop - cv2.GaussianBlur(crop, (0,0), 11)
    grain = np.empty((SIZE,SIZE),'f')
    for y in range(0,SIZE,128):
        for x in range(0,SIZE,256):
            v,u = rng.integers([0,0],[19,33])
            panel = relief[v:v+128,u:u+256]
            grain[y:y+128,x:x+256] = np.flip(panel, rng.integers(2).item())
    return grain


def panelwork(rng):
    relief = np.zeros((SIZE,SIZE),'f')
    mask = np.zeros_like(relief)
    def seam(p,q,weight=1.):
        a,b=np.array(p),np.array(q)
        cv2.line(relief,p,q,-.62*weight,1)
        cv2.line(mask,p,q,-15.*weight,1)
        if weight<.7:
            return
        length=np.linalg.norm(b-a)
        step=(b-a)/length
        offset=np.array([-step[1],step[0]])*3
        for i in np.arange(4,length-3,8):
            pt=tuple(np.rint(a+step*i+offset).astype(int))
            cv2.circle(relief,pt,1,.18,-1)
            cv2.circle(mask,pt,1,rng.uniform(-10,3),-1)
    # Offset joints rather than a tiled square grid. Fasteners are spaced in
    # the local projection and deliberately disappear at command distance.
    for y0,y1 in ((0,SPLIT),(SPLIT,SIZE)):
        row=y0+int(rng.integers(32,98))
        while row<y1:
            end=min(y1,row+int(rng.integers(82,190)))
            x=int(rng.integers(-120,24))
            while x<SIZE:
                far=x+int(rng.integers(119,352))
                shift=int(rng.choice([-27,-8,0,0,0,8,18]))
                if rng.random()<.79:
                    seam((x,row),(x+shift,end),rng.uniform(.42,1.15))
                if rng.random()<.65:
                    seam((x,row),(far,row),rng.uniform(.3,.96))
                if rng.random()<.27:
                    cv2.rectangle(mask,(x+18,row+9),(far-12,end-3),rng.uniform(-4,3),-1)
                if rng.random()<.39 and end-row>68:
                    centre=(x+60,row+39)
                    axes=(int(rng.integers(12,32)),int(rng.integers(10,24)))
                    cv2.ellipse(mask,centre,axes,0,0,360,-20,2)
                    cv2.ellipse(relief,centre,axes,0,0,360,-.55,2)
                    cv2.line(mask,(x+52,row+38),(x+68,row+38),-21,2)
                x=far
            row=end
    # Recessed slots, abraded rectangles, faded microtype in short clusters.
    for i in range(88):
        x,y=map(int,rng.integers(35,SIZE-70,2))
        if i%5==0:
            for j in range(5):
                cv2.line(mask,(x+5*j,y),(x+5*j-6,y+23),-33,2)
                cv2.line(relief,(x+5*j,y),(x+5*j-6,y+23),-.8,2)
        else:
            for j in range(int(rng.integers(1,4))):
                cv2.line(mask,(x,y+3*j),(x+int(rng.integers(7,21)),y+3*j),-29,1)
    return relief,mask


def elevations(atlas):
    # Fit both side elevations without doubling the atlas VRAM. They share
    # the same patina but the port and starboard numbers read independently.
    half=SPLIT//2
    strip=cv2.resize(atlas[:SPLIT],(SIZE,half),interpolation=cv2.INTER_AREA)
    atlas[:half]=strip
    atlas[half:SPLIT]=strip

def skin(name,low,high):
    idx=NAMES.index(name)
    rng=np.random.default_rng(1719+idx)
    rotary=idx>=4
    base,shade,fade,top,code=PAINT[name]
    def cloud(x,y):
        return cv2.resize(rng.standard_normal((y,x),dtype=np.float32),(SIZE,SIZE),interpolation=cv2.INTER_CUBIC)
    grain=grime(rng)
    haze=cloud(27,25)*3.+cloud(98,124)*2.+cloud(530,579)*1.25+cloud(29,361)*1.5
    field=cloud(7,8)+cloud(18,21)*.32+haze*.018
    albedo=np.full((SIZE,SIZE,3),base,'f')
    if idx in (2,3,6):
        albedo[field>.58]=fade
        albedo[field<-.25]=shade
        albedo=cv2.GaussianBlur(albedo,(0,0),3)
    else:
        albedo+=(field[:,:,None]*np.array([4.,4.,4.])).astype('f')
    if idx<4:
        fade_down=np.clip((np.arange(SPLIT,dtype='f')-452.)/120.,0.,1.)[:,None,None]
        pale=np.array(base)*.85+np.array((199,202,201))*.15
        albedo[:SPLIT]+=fade_down*(pale-albedo[:SPLIT])
    if idx==0:
        albedo[SPLIT:]=shade
        albedo[:,:253] = (116,121,126)
        albedo[SPLIT:,253:557] = base
        # Continue the dark upper coat over the shoulder instead of leaving
        # a faceted hard boundary where the projection changes charts.
        coat=np.clip((np.arange(SIZE,dtype='f')-551.)/140.,0.,1.)
        coat=coat[None,:]*np.clip((548.-np.arange(SPLIT,dtype='f')[:,None])/99.,0.,1.)
        coat*=np.clip((np.arange(SPLIT,dtype='f')[:,None]-231.)/136.,0.,1.)
        albedo[:SPLIT]+=coat[:,:,None]*(np.array(shade)*top-albedo[:SPLIT])
    if idx in (1,2):
        albedo[:,:224]= (73,78,86) if idx==1 else (209,211,207)
    albedo[SPLIT:]*=top
    if name=='hind':
        # Pale, oxidised lower quarter in the head-on archive photograph.
        # Vary the break over the forward cheek and soften the join.
        height=high[1]-(high[1]-low[1])*(np.arange(SPLIT,dtype='f')/SPLIT-.018)/.964
        boundary=np.clip((-height[:,None]-1.07+.072*field[:SPLIT])/.16,0.,1.)
        albedo[:SPLIT]+=boundary[:,:,None]*(np.array([148,157,153])-albedo[:SPLIT])
    relief,seams=panelwork(rng)
    # Backwash streaks behind the spine, lighter over exposed surfaces.
    stain=np.zeros_like(grain)
    for i in range(290):
        x,y=map(int,rng.integers(360,SIZE,2)); l=int(rng.integers(40,269))
        cv2.line(stain,(x,y),(x+l,y+int(rng.integers(-4,6))),float(rng.uniform(.2,.86)),int(rng.integers(1,7)))
    stain=cv2.GaussianBlur(stain,(89,9),18,sigmaY=2.2)
    # Dust and cleaning runs on the vertical surfaces. Stretch the top-side
    # streaks in the opposite chart direction along the painted skin.
    runs=cloud(495,15)*.36+cloud(202,28)*.52
    runs[SPLIT:]=cloud(16,370)[SPLIT:]*.69
    residue=np.clip(runs+field*.23-.33,0.,1.)
    residue[:SPLIT]*=np.clip((np.arange(SPLIT,dtype='f')[:,None]-142.)/436.,0.,1.)
    if rotary:
        albedo[:SPLIT]*=np.clip(1.19-.00054*np.arange(SPLIT,dtype='f')[:,None,None],.79,1.08)
        albedo+=field[:,:,None]*np.array([3.4,3.,2.3],'f')
    if name=='storm':
        from storm_paint import paint
        paint(albedo,relief,seams,grain)
    stamp,satin=draw(name,albedo,relief,seams,low,high,SPLIT,rng,code)
    # The cracks are interrupted by worn paint and irregularly exposed
    # primer; keep the wings satin rather than mirroring the entire sky.
    seams*=np.clip(1.06+haze*.046,.34,1.47)
    abrasion=cv2.dilate(abs(relief),np.ones((7,7),'uint8'))
    wear=np.clip((abs(grain)-5.)*.24+haze*.048,0.,1.)*np.clip(abrasion*1.6,0.,1.)
    exposed=np.clip(wear*1.65-.41,0.,1.)
    albedo+=exposed[:,:,None]*(np.array([172.,164.,144.],'f')-albedo)*.72
    wash=cv2.GaussianBlur(seams,(9,9),2.6)
    patina=haze*1.18+grain*.67+wear*36.+seams+.62*wash-stain*39.-residue*18.
    albedo=u8((albedo+patina[:,:,None])*1.12)
    elevations(albedo)
    y,x=stamp
    patch=albedo[SPLIT//2+y.start//2:SPLIT//2+y.stop//2,x]
    patch[:]=cv2.flip(patch,1)
    rough=(153 if rotary else 146)+grain*1.1-haze*2.34-seams*.58+stain*46.-exposed*42.
    rough+=runs*12.+field*8.+residue*22.-satin*59.
    metal=11.+exposed*146.+np.clip(satin,0.,1.)*38.
    occlusion=255.+np.minimum(seams,0.)*1.75+np.minimum(wash,0.)*1.35-stain*33.
    orm=np.stack((u8(occlusion),u8(np.clip(rough,62.,236.)),u8(metal)),axis=2)
    elevations(orm)
    orm=cv2.resize(orm,(1024,1024),interpolation=cv2.INTER_AREA)
    bump=relief*1.17+grain*.007+seams*.004-exposed*.24+satin*.144+runs*.04
    elevations(bump)
    x=cv2.Sobel(bump,cv2.CV_32F,1,0,ksize=3)*.055
    y=cv2.Sobel(bump,cv2.CV_32F,0,1,ksize=3)*.055
    normal=np.stack((-x,y,np.ones_like(x)),axis=2)
    normal/=np.linalg.norm(normal,axis=2,keepdims=True)
    return albedo,orm,u8(normal*127.+128.)


def glazing(name):
    # Transmitted cabin light, not a painted cabin. Vary the absorption by
    # coating and arc; all frames, seats, heads and highlights are separate.
    idx=NAMES.index(name)
    base=((84,68,32),(54,66,72),(53,69,74),(58,68,66),
          (53,62,62),(66,82,82),(53,69,64),(53,69,69))[idx]
    y,x=np.mgrid[0:256,0:640].astype('f')
    v=abs(y-128)/128
    if name=='storm':
        from storm_paint import laminated_glass
        glass,orm=laminated_glass(x,y)
    else:
        angle=x*.012+y*.008
        light=.87+.16*np.cos(6*v)+.09*np.cos(angle)-.15*v
        glass=u8(np.array(base)*light[:,:,None])
        orm=np.full_like(glass,(255,32,35))
        orm[:,:,1]=u8(30+v*11+5*np.sin(angle))
    # Long fine lines of water and small beads. In the viewer the response
    # is gated by weather; the dry film still has its own polished texture.
    rng=np.random.default_rng(918+idx)
    rain=np.zeros_like(x)
    for i in range(1450):
        px,py=map(int,rng.integers((0,0),(640,256)))
        length=int(rng.integers(4,27)) if i%8==0 else 1
        drift=int(length*(py-128)*.0017)
        cv2.line(rain,(px,py),(px+length,py+drift),float(rng.uniform(.5,1.)),1)
        cv2.circle(rain,(px,py),int(rng.choice([1,1,1,2])),1.,-1)
    rain=cv2.GaussianBlur(rain,(3,3),.74)
    orm[:,:,0]=u8(255.-rain*119.)
    orm[:,:,1]=u8(orm[:,:,1]+5.*np.sin(x*.071+y*.059)+3.*rng.standard_normal(x.shape))
    return glass,orm
