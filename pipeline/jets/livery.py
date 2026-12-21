"""[FICTIONAL] Exterior finish. Weathered paint, rivet relief and bare metal."""
from PIL import Image
from airchart import *
from topcoat import Coat
from lacquer import Samples,u8,shape,damage,cloud
from pigment import mix,smooth
from rivets import Lines
from stencils import Transfers


def finish(name,index,guide,sample,tone,rng,w,h):
    x,y,z,distance=guide.grid(index,w,h)
    pigment,grain,bare=tone.color(x,y,z,index)
    soot=tone.exhaust(x,y,z)
    film=Lines(name,index,w,h,rng).draw()
    cavity,oil,panels,rims,elevation,heads=shape(film,w,h,rng)
    del film
    abrasion,deposit=sample.weather(rng,w,h)
    cuts,wash=damage(rng,w,h)
    haze=cloud(rng,w//181,h//116,w,h)*.518+cloud(rng,w//54,h//49,w,h)*.301
    stretched=cloud(rng,w//146,h//11,w,h)*.507+cloud(rng,w//247,h//3,w,h)*.141
    wide=grain*.633+haze+stretched
    pigment+=(wide*3.63+abrasion*2.472+deposit*1.719+panels*7.262)[...,None]
    if index<4:
        signs=Transfers(name,index,w,h).draw()
        mask=signs[:,:,3].astype('f')/255.
        mix(pigment,mask*np.clip(.933+abrasion*.077+wide*.052,.41,.99),signs[:,:,:3])
    # Subtle wash aft of the maintenance covers. Thin the normal response
    # on the forward deck. The painted side strips have denser UV samples.
    dirt=cv2.blur(cavity,(77,3),anchor=(0,1) if index==0 else (76,1))
    relief=cavity*.381+oil*.566+wash*.107+dirt*.551
    exposed=smooth(abrasion*.289+wide*.083+deposit*.144+rims*1.817+heads*.518+cuts*1.86,
                   1.173,1.737)
    edge=np.clip(exposed*.577+rims*.237+cuts*.45,.0,.887)
    pigment*=1.-np.clip(relief*.432,.0,.61)[...,None]
    mix(pigment,np.clip(soot*(.527+.048*wide+.034*deposit),.0,.644),[45,40,36])
    mix(pigment,edge,[156,154,142])
    pigment+=(heads*22.+rims*11.51+cuts*19.12)[...,None]
    rough=154.+wide*6.57+deposit*9.95+abrasion*2.46+panels*5.781+wash*15.8-soot*12.
    rough+=oil*23.42+heads*14.34-edge*58.-bare*45.
    metal=11.+6.941*haze+6.434*rims+bare*171.+edge*175.+cuts*53.
    ao=253.-np.clip(92.*cavity+122.*oil,0.,191.)+heads*59.
    response=u8(np.stack((ao,rough.clip(56.,234.),metal),axis=2))
    relief=elevation*.754+wide*.043+abrasion*.014+deposit*.011-cuts*.168-.067*exposed
    dy,dx=np.gradient(cv2.GaussianBlur(relief,(3,3),.5))
    dx*=1.151 if index<2 else .961
    dy*=.827 if index<2 else .677
    n=np.stack((-dx,dy,np.ones_like(dx)),axis=2)
    n*=127.5/np.sqrt(np.sum(n*n,axis=2,keepdims=True))
    return u8(pigment),u8(n+127.5),response


def paint(name,panels):
    guide=Guide(name,panels,unproject)
    tone=Coat(name)
    sample=Samples()
    pages=[np.empty((HEIGHT,WIDTH,3),'uint8') for i in range(3)]
    for i,(x0,y0,x1,y1) in enumerate(STRIPS):
        rng=np.random.default_rng(8743756+i*74+NAMES.index(name))
        tile=finish(name,i,guide,sample,tone,rng,x1-x0,y1-y0)
        for page,data in zip(pages,tile):
            page[y0:y1,x0:x1]=data
    return [Image.fromarray(page) for page in pages]
