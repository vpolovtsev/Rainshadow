"""Run python -B column.py with the offline art tools in design/ARTILLERY.md."""
# [FICTIONAL] Visual profiles and suspension poses serve the in-game models.
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter, grey_closing
from scipy.spatial.transform import Rotation
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import connected_components
from source import ART, REF, Original
from export import Exhibit
from detail import Detail, belt, rgb, wheel
from workshop import utility

# Bind-pose registration from whole-vehicle projections. Exclude display plinths,
# baked wheels and plants. None of the original scene nodes or animations survive.
BIND = {
    'm1-abrams-source':(-90,9.45,(0,.242,-.1),[0]),
    'type98':(90,2.37,(-.096,.007,-.23),[*range(10,23),33,34,37]),
    'oak':(90,.252,(0,-.151,0),[18,19,26]),
    't72':(180,.158,(0,-.098,-7),[]),
    'lys':(-67.6,(1.12,1.135,1.125),(-.17,.79,.11),[]),
    'msta':(180,1,(0,0,.21),[0,1]),
    'mesa':(180,.764,(0,0,0),[0,3]),
    'komodo':(90,.0103,(-3.82,6.828,4.46),[0,1,2,3,6,7,8]),
    'birch':(180,1,(0,0,.73),[1]),
    'gaz':(180,.0084,(-2.27,23.226,-11),[1,8,9,10])}

FLEET = {'20':'m1-abrams-source','21':'type98','22':'oak','23':'t72',
         '30':None,'31':None,'32':'msta','33':'lys',
         '90':'mesa','91':'komodo','92':'birch','93':'gaz'}


def groups(p):
    # Merge UV seams for the component test only, not for shading.
    _, inv = np.unique((p.position*2000).round().astype('int32'),axis=0,return_inverse=True)
    triangles = inv[p.faces]
    a,b = triangles.ravel(), triangles[:,[1,2,0]].ravel()
    edges = csr_matrix((np.ones(len(a),bool),(a,b)),shape=(inv.max()+1,)*2)
    count,labels = connected_components(edges,directed=False)
    lo = np.full((count,3),np.inf)
    hi = -lo
    np.minimum.at(lo,labels[inv],p.position)
    np.maximum.at(hi,labels[inv],p.position)
    return labels[triangles[:,0]],lo,hi


def body(key):
    name = FLEET[key]
    v = Original(name)
    angle,scale,origin,skip = BIND[name]
    v.panels = [p for i,p in enumerate(v.panels) if i not in skip and not (key=='21' and p.material>1)]
    v.transform(Rotation.from_euler('y',angle,degrees=True).as_matrix(),origin,scale)
    if name == 'lys':
        # Level the museum scan against the ground. Remove grass, pedestal and wheels.
        for i,p in enumerate(v.panels):
            p.position[:,1] += p.position[:,2]*.025
            x,y = p.position[p.faces].mean(axis=1).T[:2]
            keep = (abs(x)<1.97) & (y>1.025)
            # The UV charts are split across the three primitives of this scan.
            # Even tiny islands may be part of a continuous outer skin.
            v.panels[i] = p.crop(keep)
        if key=='33':
            v.transform(np.eye(3),scale=(.965,.954,1.045))
    elif name in ('m1-abrams-source','t72','oak','msta'):
        for i,p in enumerate(v.panels):
            if p.position[:,1].min()>1.15:
                continue
            g,lo,hi = groups(p)
            side = ((lo[:,0]>.99)|(hi[:,0]<-.99)) & (hi[:,1]<1.205)
            rolling = side & (lo[:,1]<.67) & (hi[:,2]-lo[:,2]<1.1)
            v.panels[i] = p.crop(~rolling[g])
    elif key=='92':
        # Keep the lower edging of the original bed; replace the planar box above it.
        p = v.panels[-1]
        v.panels[-1] = p.crop(p.position[p.faces,1].max(axis=1)<1.82)
    elif key=='93':
        # This primitive is the complete single-piece canvas cargo block.
        del v.panels[5]
    v.panels = [p for p in v.panels if len(p.faces)]
    return v


def sand_livery(base, rough):
    # Recover detail separately from the four very disparate swatches. Compress
    # only the painted field; don't fill actual joints or blur the small abrasions.
    colour = np.asarray(base.convert('RGB'),'f')
    luma = colour @ np.array([.26,.62,.12],'f')
    fine = gaussian_filter(luma,.94)
    field = gaussian_filter(fine,3.7)
    tone = np.interp(.71*field+.29*fine,[0,24,48,83,120,172,220,255],
                     [9,42,87,108,119,143,166,183]).astype('f')
    # The source occlusion map retains recessed shadow and bare chips. Soften the
    # glossy new coat with the chalk and rain texture of photographed working paint.
    recess = np.asarray(rough.getchannel('R'),'f')/255.
    small = np.clip(luma-fine,-33,31)+.32*np.clip(fine-field,-19,19)
    tone = (tone+small)*(.76+.24*recess)
    photo = Image.open(REF/'photos'/'03-front-left.jpg').convert('L')
    wash = photo.crop((2083,1201,2272,1348)).resize(base.size,Image.Resampling.BICUBIC)
    rain = np.asarray(wash,'f')
    rain = rain-gaussian_filter(rain,24)
    rain /= max(.01,rain.std())
    # Restrict the warm scuffed topcoat to paint, preserving rubber and blue glass.
    dye = np.stack([tone*1.071,tone*.988,tone*.831],axis=-1)
    dye += .18*(colour-luma[:,:,None])
    dye += np.clip(rain,-2.5,2.5)[:,:,None]*np.array([7.,6.5,5.8],'f')
    mask = np.clip((luma-7.)/31.,0.,1.)*np.clip((colour[:,:,0]-colour[:,:,2]+18.)/17.,0.,1.)
    colour += (dye-colour)*mask[:,:,None]
    return Image.fromarray(np.uint8(np.clip(colour,0,255)))


def _overpaint(image, boxes):
    # The acquired colour charts include insignia and writing. Continue the
    # adjacent unmarked pigment across them, in every layer including relief.
    pixels = np.array(image.convert('RGB'))
    for bounds,axis in boxes:
        x,y,x1,y1 = np.round(np.array(bounds)*image.width/640).astype(int)
        patch = np.swapaxes(pixels[y:y1,x:x1],0,axis)
        t = np.linspace(0,1,len(patch))[:,None,None]
        patch[:] = patch[0]*(1-t)+patch[-1]*t
    return Image.fromarray(pixels)


def coat(v,key,out):
    by_material = {}
    for p in v.panels:
        by_material.setdefault(p.material,[]).append(p)
    plain, colours = [], []
    for idx,parts in sorted(by_material.items()):
        mat = v.materials[idx]
        pbr = mat['pbrMetallicRoughness']
        glass = (key,idx) in [('90',0),('91',4),('92',0),('93',1)]
        if glass:
            # Give each pane an independent casing. Its normalised coordinates are
            # stable under motion; front lamps get their own fluted lens in the shader.
            for p in parts:
                g,lo,hi = groups(p)
                labels = np.empty(len(p.position),int)
                labels[p.faces] = g[:,None]
                low = lo[labels]
                span = hi[labels]-low
                uvw = (p.position-low)/np.maximum(span,.001)
                u = np.where(span[:,0]>span[:,2],uvw[:,0],uvw[:,2])
                # Tag the windscreen separately from side/rear glass so a swept
                # patch of dust never appears on a passenger's quarterlight.
                front = (span[:,0]>.67)&(low[:,2]<{'90':-.85,'91':-1.2,'92':-3.,'93':-2.4}[key])
                p.uv = np.c_[u - (low[:,1]<1.4)*2.,uvw[:,1]+front*2.]
            out.surface(parts,'glazing',ao=False)
            continue
        if 'baseColorTexture' not in pbr or key=='23':
            tint = np.array(pbr.get('baseColorFactor',[.174,.174,.174])[:3])
            if key=='23':
                tint = rgb('8d7c5c')
            if key=='22':
                tint = tint * np.array([.87,.82,.64])
            plain.extend(parts)
            colours.append(np.tile(tint,(sum(len(p.position) for p in parts),1)))
            continue
        base = v.texture(pbr['baseColorTexture'])
        normal, rough = None, None
        if 'normalTexture' in mat:
            normal = v.texture(mat['normalTexture'])
        if 'metallicRoughnessTexture' in pbr and key in ('20','21','93'):
            rough = v.texture(pbr['metallicRoughnessTexture'])
        if key=='20':
            base = sand_livery(base,rough)
        elif key=='21' and idx==1:
            boxes = [((16,151,43,213),1),((37,212,87,254),0),
                     ((198,151,225,213),1),((155,212,205,254),0)]
            base,normal,rough = (_overpaint(image,boxes) for image in (base,normal,rough))
        elif key=='90' and idx==1:
            base = _overpaint(base,[((227,226,267,243),1),((364,221,427,244),1),
                                    ((139,254,178,291),1),((415,505,478,519),0),
                                    ((23,208,52,221),0)])
        elif key=='91':
            # Keep the irregular colour fields but lose the orthographic layout,
            # grid and labels baked into the old low-resolution projection.
            pigment = np.asarray(base.convert('RGB'))
            pigment = grey_closing(pigment,size=(23,23,1))
            base = Image.fromarray(gaussian_filter(pigment,(3.,3.,0)))
        out.surface(parts,'paint'+str(idx),base=base,normal=normal,orm=rough)
    if plain:
        out.surface(plain,'paint',np.vstack(colours))


def _horizon():
    # One softly filtered horizon for all panes, with dark ground, broken crowns
    # and an overcast opening. Only use sky and unoccupied foliage in the crops.
    photo = Image.open(REF/'photos'/'truck.jpg').convert('RGB')
    cloud = Image.open(REF/'photos'/'wrigley.jpg').convert('RGB')
    size = (1024,384)
    leaves = photo.crop((1010,4,2680,296)).resize(size,Image.Resampling.LANCZOS)
    sky = cloud.crop((0,0,1790,232)).resize(size,Image.Resampling.LANCZOS)
    leaves,sky = (np.asarray(img,dtype='f')/255. for img in (leaves,sky))
    x = np.arange(size[0])/size[0]
    y = np.arange(size[1])[:,None]/size[1]
    height = .318+.121*np.sin(x*38)+.103*np.cos(x*23)+.044*np.sin(x*132)
    luminosity = leaves @ [.21,.69,.10]
    air = np.clip((height-y)*7+luminosity*2.9-1.06,0.,1.)[:,:,None]
    light = sky*[.65,.6,.48]+[.538,.506,.512]
    trees = leaves*[.47,.59,.66]+[.092,.111,.124]
    field = trees+(light-trees)*air
    # Lower flanks reflect the road and interrupted slivers of pale sky.
    line = np.clip((y-.72+.034*np.sin(47*x))*14,0.,1.)[:,:,None]
    field += line*(.216+.28*luminosity[:,:,None]-field)
    field = gaussian_filter(field,(1.21,1.21,0))
    edge = np.clip((abs(x-.5)-.43)*14.2857,0,1)[None,:,None]
    field += (np.roll(field,size[0]//2,axis=1)-field)*edge
    Image.fromarray(np.uint8(np.clip(field*255.,0,255))).save(ART/'treeline.png')


def enamel():
    # One atlas shared across the fleet. Fictional depot codes on chipped lacquer.
    font = ImageFont.truetype(str(ART.parents[2]/'ui'/'mono.ttf'),49)
    atlas = Image.new('RGB',(1024,228),'#322f29')
    draw = ImageDraw.Draw(atlas)
    chips = np.random.default_rng(8317)
    for i,serial in enumerate(('C 412','K 708','P 256','T 183',
                               'C 857','K 109','P 947','T 225',
                               'C 302','K 623','P 539','T 871')):
        x,y = i%4*256,i//4*76
        ivory = '#c8bfa1'
        draw.rounded_rectangle((x+4,y+4,x+251,y+71),6,outline=ivory,width=2)
        draw.text((x+137,y+38),serial,anchor='mm',font=font,fill=ivory,stroke_width=1)
        draw.rectangle((x+23,y+16,x+43,y+59),fill=('#af7543','#817759','#938552','#b88246')[i%4])
        for u,v,size in chips.integers([7,5,1],[246,66,5],(189,3)):
            draw.ellipse((x+u,y+v,x+u+size,y+v+size//2),fill='#433c33')
    atlas.save(ART/'depot.png')

    # Two independent passes of real painted steel: water trails on the museum display,
    # warm dusty scuffs in the field. Remove illumination and wrap only the boundary.
    def sample(file, area):
        im = Image.open(REF/'photos'/file).convert('L').crop(area).resize((384,384),Image.Resampling.BICUBIC)
        x = np.asarray(im,'f')
        x = x - gaussian_filter(x,31)
        x = x / max(.01,np.std(x))
        for axis in (0,1):
            x = np.swapaxes(x,axis,0)
            edge = np.roll(x,len(x)//2,axis=0)
            blend = np.clip((abs(np.linspace(-1,1,len(x)))-.71)*3.5,0,1)[:,None]
            x = np.swapaxes(x*(1-blend)+edge*blend,axis,0)
        return x
    rain = sample('03-front-left.jpg',(2083,1201,2272,1348))
    dust = sample('wrigley.jpg',(445,780,565,854))
    # A third camera pass: oxidised work-truck paint and the dry mineral crust on
    # the road. Keep stone chips and directional rain marks in independent channels.
    chalk = sample('truck.jpg',(1210,1066,1466,1215))
    road = sample('truck.jpg',(2393,2167,2834,2555))
    marks = rain*.69 + dust*.26 + chalk*.41
    grain = np.random.default_rng(571).standard_normal(rain.shape)
    # Broken fine scratches and downhill trails. Keep the original long-wave
    # photographic values: they still need to read once the chips mip away.
    scars = Image.new('L',rain.shape)
    gouge = ImageDraw.Draw(scars)
    for x,y,length in chips.integers((26,18,3),(355,366,26),(117,3)):
        for step in range(length):
            if chips.random()<.79:
                gouge.point((x+step,y+round(step*.25+.6*np.sin(x+step*.45))),int(chips.integers(72,256)))
    scratch = np.asarray(scars,'f')/255.
    runoff = gaussian_filter(road,(17.,1.8),mode='wrap')
    runoff /= runoff.std()
    dy,dx = np.gradient(gaussian_filter(marks,.67,mode='wrap')+.145*grain+scratch*1.54)
    grit = road*.61+gaussian_filter(road,.79,mode='wrap')*.36+runoff*.58
    detail = np.stack([128+dx*55,128+dy*55,124+marks*34+grain*4+scratch*153,125+grit*34],axis=-1)
    Image.fromarray(np.uint8(np.clip(detail,0,255))).save(ART/'enamel.png')
    # Neutralised woven cover variation and the leaves reflected across the glass.
    weave = sample('truck.jpg',(2495,847,2653,1104))
    dy,dx = np.gradient(gaussian_filter(weave,1.25,mode='wrap')+.082*grain)
    fabric = np.stack([128+dx*98,128+dy*98,128+weave*36+grain*11],axis=-1)
    Image.fromarray(np.uint8(np.clip(fabric,0,255))).save(ART/'canvas.png')
    _horizon()


def build(key):
    if key in ('30','31','32','33'):
        from guns import build as gun
        gun(key).write()
        return
    if key in ('20', '21', '22', '23'):
        from armour import TANKS
        TANKS[key]().write()
        from running import build as running_gear
        running_gear(key)
        return
    art = Detail()
    cloth = Detail()
    out = Exhibit('body'+key)
    v = body(key)
    coat(v,key,out)
    utility(art,cloth,key)
    art.surface(out)
    cloth.surface(out,'textile')
    out.write()
    print(key, sum(len(p.faces) for p in v.panels), 'exterior faces',flush=True)


if __name__ == '__main__':
    if not sys.argv[1:]:
        from coats import finish, pixel, log_sheet
        from stencils import marks
        marks()
        finish()
        pixel()
        log_sheet()
        enamel()
        belt()
        wheel(False)
        wheel(True)
    for key in (sys.argv[1:] or FLEET):
        build(key)
    if not sys.argv[1:]:
        # Use the finished body vertices for the moving support sets.
        from seating import export as seats
        from socket_mesh import build as ring
        from tempered import metal
        seats()
        ring()
        metal()
