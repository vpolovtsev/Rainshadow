# [FICTIONAL] The shape, folds and appearance of clothing are authored for the game rig.
"""python -B textile.py. Develop four print runs over the archived garment maps."""
import io
import json
import struct
import cv2
import numpy as np
from PIL import Image
from rig import ORIGINAL, OUT, WORK, smooth
from sewing import assemble, tailor

cv2.setNumThreads(1)
W = 1024
Y,X = np.mgrid[0:W,0:W].astype('f')
DYES = [
    # shell, canvas, deep, dry leaf, chalk, weathered tape, accent swatch
    [(148,137,109),(119,109,85),(79,76,56),(165,143,104),(191,180,148),(165,148,112),(194,155,81)],
    [(109,119,116),(82,94,94),(60,70,70),(127,132,117),(153,161,151),(136,141,133),(164,98,68)],
    [(117,125,86),(93,96,70),(64,71,45),(141,134,91),(168,160,123),(153,148,110),(187,175,129)],
    [(166,144,111),(135,108,79),(106,86,64),(145,121,97),(194,174,135),(182,156,117),(94,127,114)],
]


def raw(name):
    buf = (ORIGINAL/name).read_bytes()
    size = struct.unpack_from('<I',buf,12)[0]
    j = json.loads(buf[20:20+size]); b = memoryview(buf)[28+size:]
    def view(k):
        v=j['bufferViews'][k]; start=v.get('byteOffset',0)
        return b[start:start+v['byteLength']]
    def attr(k):
        a=j['accessors'][k]; n={'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']]
        dtype=np.dtype({5126:'f',5123:'H',5125:'I'}[a['componentType']]); size=dtype.itemsize
        stride=j['bufferViews'][a['bufferView']].get('byteStride',size*n)
        return np.ndarray((a['count'],n),buffer=view(a['bufferView']),offset=a.get('byteOffset',0),strides=(stride,size),dtype=dtype).copy()
    meshes=[]
    for m in j['meshes']:
        pr=m['primitives'][0]; a=pr['attributes']
        meshes.append((attr(a['POSITION']),attr(a['TEXCOORD_0']), attr(pr['indices']).reshape(-1,3)))
    maps = [np.asarray(Image.open(io.BytesIO(view(im['bufferView']))).convert('RGB'),dtype='f') for im in j['images']]
    return meshes, maps


def field(rng, pitch, pixel=1):
    s = int(W/pitch)
    sample = rng.standard_normal((s,s), dtype='f')
    a = cv2.resize(sample, (W//pixel,W//pixel), interpolation=cv2.INTER_CUBIC)
    return a if pixel == 1 else cv2.resize(a,(W,W),interpolation=cv2.INTER_NEAREST)


def print_run(dyes, n, rng, size):
    px = [1,4,2,1][n]
    a = field(rng, 47*size, px)+field(rng,18*size,px)*.67+field(rng,7*size,px)*.38
    b = field(rng, 23*size, px)+field(rng,10*size,px)*.49+field(rng,4*size,px)*.32
    c = field(rng, 8*size, px)+field(rng,3*size,px)*.48
    dark = (a > [1.1,.70,.78,1.2][n]) | (b > 1.5) | ((c>1.) & (a>.6))
    light = (a < -1.25) | (b < -1.52) | ((c < -1.) & (a < -.8))
    ink = np.where(light,4,np.where(dark,2,np.where(b<-.24,3,0)))
    return cv2.GaussianBlur(dyes[ink], (5,5), .94)


def clamp(v):
    return np.asarray(np.clip(v,0,255), dtype=np.uint8)


def cover_sheet(faction):
    # [FICTIONAL] A single radial panel covers the cap. The side welts and
    # band are modelled separately. Let the two bias seams meet in a crown.
    dyes=np.array(DYES[faction],dtype='f')
    rng=np.random.default_rng(71973)
    base=print_run(dyes,faction,rng,[1.64,1.34,1.49,2.03][faction])
    grain=field(rng,1.14)
    tooth=field(rng,3.32)
    grime=field(rng,27.)+.57*field(rng,11.)+.47*tooth
    ripple=field(rng,53.)+.38*field(rng,21.)
    x=X-512.; y=Y-512.
    radius=np.hypot(x,y)
    turn=np.arctan2(x,y)
    u=x+.64*ripple
    v=y+.52*ripple
    # The diagonal twill sits below interrupted heavier threads.
    weave=np.cos(2.47*u-2.7*v)*(.91+.36*grain)
    warp=np.maximum(.0,np.cos(u*.413+v*.013))**8
    weft=np.maximum(.0,np.cos(v*.421-u*.013))**8
    check=(warp+weft-.48)*(.84+.26*tooth)
    ridges=field(rng,15.)+.754*field(rng,6.2)
    # Shallow folds gather at the rolled edge of the cover.
    drift=turn+.008*ripple+.044*np.sin(radius*.032+turn*3.)
    fold=np.sin(41.*drift+turn)+.772*np.sin(62.*turn+1.09*ripple)
    fold*=smooth((radius-283.)/168.)
    seam=np.abs(x+2.78*np.sin(.023*y)+1.2*ripple)
    dart=np.maximum(smooth((-y-41.)/65.),smooth((y-167.)/144.))
    rib=(np.exp(-((seam-5.)/1.66)**2)-.63*np.exp(-(seam/3.)**2))*dart
    thread=np.exp(-((seam-9.)/1.17)**2)*smooth(.46+.81*np.cos(.761*v))*dart
    worn=smooth((radius-432.+grime*4.)/48.)+.44*smooth((grime-1.39)/1.4)
    surface=2.01*rib+1.48*thread+.684*fold+.169*check+.211*grain+.092*weave+.373*ridges
    tone=8.4*ripple+4.1*grime+5.*tooth+2.4*grain+1.7*weave+2.46*check
    tone+=16.5*rib+25.*thread+6.7*fold+9.4*worn
    portion=[.629,.341,.636,.399][faction]
    color=dyes[0]*.906+(base-dyes[0])*portion+tone[...,None]*[1.04,.93,.83]
    normal=np.full_like(color,255.)
    normal[:,:,0]=128.-np.gradient(surface,axis=1)*38.41
    normal[:,:,1]=128.+np.gradient(surface,axis=0)*38.41
    rough=217.-14.*worn+6.*grain+6.*tooth+3.*grime-21.*thread
    return clamp(color),clamp(normal),clamp(rough)


def reprint_covers():
    """Update only the cap chart on the six existing wardrobe maps."""
    for f in range(4):
        layers=cover_sheet(f)
        for i,name in enumerate([f'cloth_{f}.png','fibre.png','finish.png']):
            if i and f: continue
            path=OUT/name
            with Image.open(path) as source:
                page=source.copy()
            assert page.size==(2048,2048)
            page.paste(Image.fromarray(layers[i]),(0,0))
            page.save(path,compress_level=3)


def sheet(maps, cell, faction, panels):
    if cell==0: return cover_sheet(faction)
    dyes=np.array(DYES[faction],dtype='f')
    rng=np.random.default_rng(433+cell)
    s,r,n=maps
    grey=cv2.cvtColor(s,cv2.COLOR_RGB2GRAY)
    mu=cv2.GaussianBlur(grey,(0,0),8.)
    fine=field(rng,2); fibre=field(rng,4); earth=field(rng,21)+.45*fibre
    weave=np.sin(2.6*X+Y*.19)*np.cos(2.9*Y-.07*X)
    # Raised ripstop thread every few mm. A little drift and interruption
    # keeps the grid from looking like a regular screen-space dither.
    warp=np.maximum(0.,np.cos(.53*X+.09*Y+earth*.15))**6
    weft=np.maximum(0.,np.cos(.48*Y-.08*X+earth*.18))**6
    yarn=(warp+weft-.3)*(.81+.17*fibre)
    faded=field(rng,61)*3.8+earth*3.4+fine*2.6+weave*2.8
    g=grey[...,None]
    # Preserve sculpted creases in the original, and introduce small woven grain.
    normal=n.copy()
    normal[:,:,0:2]=(normal[:,:,0:2]-128.)*.8+128.
    normal[:,:,0]+=fine*5.+weave*4.
    normal[:,:,1]+=fibre*6.-weave*4.
    rough=np.clip(r[:,:,1]*.61+76+faded*1.6,145,248)
    printcloth=print_run(dyes,faction,rng,[1.28,1.1,1.11,1.43][cell])
    if cell==1:
        # Preserve the relief and wear of the original yoke but dye the canvas
        # separately from the shirt. No repeating high contrast flap print.
        buckle=(s[:,:,2]>=s[:,:,1]*.86)&(grey<57.)
        shade=np.clip((grey-mu)*.004+(mu+37.)/113.,.49,1.2)
        color=(dyes[1]*.94+printcloth*.06)*shade[...,None]
        color[buckle]=[58.,55.,47.]
        color[(s[:,:,2]>s[:,:,1]*1.4)] = dyes[2]*.63
        rough[:]=216.+faded
        rough[buckle]=159.+faded[buckle]
    elif cell==2:
        color=assemble(panels,dyes,printcloth,rough,normal,faded,grey,faction)
    else:
        # Original rucksack scan compressed into the lower-right sheet. The
        # remaining 320-pixel selvage supplies the extra cut panels and seams.
        color=(dyes[1]*.95+printcloth*.05)*(.24+g/225.)*(.55+.45*r[:,:,:1]/255.)
        color+=np.clip((grey-mu)[...,None]*.38,-26.,20.)
    # Cotton absorbs between raised fibres. Leave optical and moulded
    # surfaces alone; the narrow trim is printed separately below.
    nap=np.clip((rough-170.)/32.,0.,1.)*yarn
    color += (faded+nap*9.)[...,None]
    rough-=nap*9.+fibre*5.
    normal[:,:,0]-=np.gradient(nap,axis=1)*19.
    normal[:,:,1]+=np.gradient(nap,axis=0)*19.
    if cell==3:
        for layer in (normal,rough,color):
            layer[:704,:704]=cv2.resize(layer,(704,704),interpolation=cv2.INTER_AREA)
        # Forty-pixel woven tapes: canvas, binding, webbing, smoked polymer,
        # identification cloth, split suede, optical glass and zipper teeth.
        swatches=[dyes[1]*.83,dyes[1],dyes[5],dyes[2]*.69,dyes[6],dyes[0]*.75,[39,49,48],dyes[1]*.66]
        for i,base in enumerate(swatches):
            start=704+40*i
            stripe=slice(start,start+40)
            u=X[:,stripe]-start; v=Y[:,stripe]
            dist=np.minimum(u,39.-u)
            edge=np.exp(-((dist-4.)/1.4)**2)
            trench=np.exp(-((dist-8.)/1.8)**2)
            grain=np.sin(.93*v+.14*np.sin(u*.5))
            seam=edge*smooth((grain+.56)*3.)
            ribs=np.sin(v*2.45)*3.+np.sin(u*2.9)
            high=seam*.72+edge*.46-trench*.63
            tint=33.*seam+10.*edge-24.*trench+ribs
            if i in (3,6):
                high=high*.08
                tint=ribs*.26
            if i==7:
                zipline=np.exp(-((u-19.5)/7.8)**4)
                teeth=smooth((np.sin(v*1.29+(u>19.)*np.pi)+.5)*3.)
                high+=zipline*teeth
                tint+=zipline*(123.*teeth-31.)-22.*np.exp(-((u-19.5)/1.9)**2)
            color[:,stripe]=base+(tint+faded[:,stripe])[...,None]
            normal[:,stripe,0]=128.+weave[:,stripe]*6.-np.gradient(high,axis=1)*79.
            normal[:,stripe,1]=128.+fine[:,stripe]*5.+np.gradient(high,axis=0)*64.
            normal[:,stripe,2]=254.
            rough[:,stripe]=[215.,215.,203.,152.,218.,217.,68.,157.][i]+fine[:,stripe]*4.
        def fabric(area,height,base,tone,matte):
            # Shape, retained dirt and wear all follow the same local drape.
            grain=yarn[area]
            surface=height+grain*.21+fibre[area]*.11
            color[area]=base+(faded[area]+tone+grain*11.)[...,None]
            normal[area][...,0]=128.+weave[area]*6.-np.gradient(surface,axis=1)*80.
            normal[area][...,1]=128.+fine[area]*6.+np.gradient(surface,axis=0)*79.
            normal[area][...,2]=254.
            rough[area]=matte+fine[area]*6.+earth[area]*7.-grain*9.-np.clip(tone,-20.,27.)*.62

        # Shoulder-to-palm shell. Two rows of turned stitching with an uneven
        # crease, and a reinforced darker band where it slips under the glove.
        area=np.s_[710:,:355]
        u=X[area]; v=Y[area]-719.
        line=np.abs(u-89.+v*.061+3.*np.sin(v*.062))
        ridge=np.exp(-((line-3.)/1.7)**2)
        trough=np.exp(-(line/1.9)**2)
        tack=ridge*smooth(.8+np.cos(v*1.78))
        height=.61*ridge-.76*trough+.58*tack
        dye=dyes[0]*.45+printcloth[area]*.55
        tie=smooth((v-222.)/11.)
        dye+=(dyes[1]*.83-dye)*tie[...,None]
        fold=np.zeros_like(u)
        for center,slope,offset in [(66.,.45,.7),(89.,-.26,2.),(121.,.37,.4),
                                    (153.,-.29,1.7),(188.,.51,.6),(214.,-.42,2.6)]:
            # Curved pinch along a bias. Each valley has one broad shoulder
            # and one sharp return; these are not periodic bands on the arm.
            d=(v-center+14.*np.sin(u*.038+offset)+slope*(u-174.))*.19
            fall=np.exp(-((u-(173.+109.*np.cos(offset*3.)))/122.)**2)
            fold+=(.93*np.exp(-((d-1.)/1.25)**2)-np.exp(-(d/.79)**2))*fall
        tone=12.*ridge+27.*tack-30.*trough+25.*fold
        fabric(area,height+1.16*fold,dye,tone,210.)
        # Diagonal grain and bunching in the shawl, not straight sweater ribs.
        area=np.s_[710:,355:700]
        u=X[area]; v=Y[area]-719.
        bias=v*.172+u*.059+1.5*np.sin(u*.05)+earth[area]*.21
        gathers=np.sin(bias)+.43*np.sin(2.*bias+.7)+.4*np.sin(.27*v-u*.146)
        knit=np.sin(u*2.48+.832*v)*np.sin(1.7*v-u*.516)
        fabric(area,gathers*.91+knit*.19,dyes[1]*.92,gathers*11.+knit*7.,218.)
    return clamp(color),clamp(normal),clamp(rough)


def main():
    body,images=raw('operator.glb')
    pack,pm=raw('rucksack.glb')
    np.savez(WORK/'source.npz',*[v for part in body+pack for v in part])
    panels=tailor(body[3])
    for f in range(4):
        groups=[sheet(maps,i,f,panels) for i,maps in enumerate((images[:3],images[3:6],images[6:],pm))]
        for layer, filename in enumerate([f'cloth_{f}.png','fibre.png','finish.png']):
            if layer and f:
                continue
            a,b,c,d=[item[layer] for item in groups]
            atlas=np.concatenate((np.concatenate((a,b),1),np.concatenate((c,d),1)),0)
            Image.fromarray(atlas).save(OUT/filename, compress_level=3)


if __name__=='__main__':
    import argparse
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--covers',action='store_true',help='Refresh just the cap quadrant')
    if parser.parse_args().covers: reprint_covers()
    else: main()
