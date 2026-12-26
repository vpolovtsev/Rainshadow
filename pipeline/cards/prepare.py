"""[FICTIONAL] Bake a single studio mesh from each assembled game pose."""
from pathlib import Path
from functools import lru_cache
import json
import sys
import numpy as np
from PIL import Image
ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'.work/cards'


def masonry():
    # Unpack mip 0 of the production BC7 array. The game repeats each layer.
    pixels=(ROOT/'assets/structures/stone.dds').read_bytes()
    stride=(len(pixels)-148)//16
    for i in range(16):
        start=148+i*stride
        data=pixels[start:start+1024**2]
        Image.frombytes('RGBA',(1024,1024),data,'bcn',7).convert('RGB').save(WORK/f'layer{i}.png',compress_level=1)


def single_sheet(vertices,faces):
    # fabric.py triangulates each polygon around its own first vertex.
    # A pane can have two fans with opposite winding and different diagonals
    # for in-game backface culling. Cycles already lights both sides. Leaving
    # both sheets in the offline scene makes them shadow one another.
    anchors,start,owner,counts=np.unique(faces[:,-1],return_index=True,return_inverse=True,return_counts=True)
    assert np.all(np.diff(start)>0) and np.all(anchors+counts+1<len(vertices))
    _,point=np.unique(np.rint(vertices*1e5).astype('i'),axis=0,return_inverse=True)
    visible=np.zeros(len(anchors),bool)
    for count in np.unique(counts):
        polys=np.flatnonzero(counts==count)
        corners=point[anchors[polys,None]+np.arange(count+2)]
        _,first=np.unique(np.sort(corners,axis=1),axis=0,return_index=True)
        visible[polys[first]]=True
    return visible[owner]


@lru_cache(maxsize=1)
def trajectory():
    return np.fromfile(ROOT/'assets/structures/loose/motion.bin','<f2').reshape(512,2,-1,4).astype('f')


def released(points,normals,centers,elapsed,variant=0):
    # The exact RGBAH texture and interpolation in pieces.gdshader. Keep a
    # single rotation and offset for every corner of each rigid fragment.
    table=trajectory()
    end=table.shape[2]-1
    pos=min(float(end),max(0.,elapsed*50.))
    f=int(pos)
    a=pos-f
    samples=table[:,:,f]*(1.-a)+table[:,:,min(f+1,end)]*a
    row=np.rint(centers[:,3]).astype('i')
    row=row//32*32+(row+variant)%32
    q=samples[row,0]
    q/=np.linalg.norm(q,axis=1,keepdims=True)
    travel=samples[row,1]
    def rotate(p):
        return p+2.*np.cross(q[:,:3],np.cross(q[:,:3],p)+q[:,3:]*p)
    points=centers[:,:3]+travel[:,:3]+rotate(points-centers[:,:3])
    return points,rotate(normals),travel[:,3]


def ruins_frame(name):
    return int(name[-3:])/24. if name.startswith('decay/1-f') else -1.


def object_data(name,pose=None,directory=WORK):
    sec=ruins_frame(name)
    if pose is None:
        src='decay/barracks' if sec>=0 else name
        cfg=json.loads((directory/(src+'.json')).read_text())
        blob=(directory/(src+'.raw')).read_bytes()
    else:
        cfg,blob=pose
    def arr(key,n=1,typ='<f4'):
        offset,length=cfg['arrays'][int(part[key])]
        data=np.frombuffer(blob,dtype=typ,offset=offset,count=length//4)
        return data.reshape(-1,n) if n else data
    allp=[]
    allt=[]
    alluv=[]
    allnorm=[]
    allc=[]
    allm=[]
    labels=[]
    base=0
    for part in cfg['parts']:
        if sec>=0:
            part_id=part['layer']
            front=1.<=sec<3.72
            settled=sec>=3.72
            elapsed=sec-(3.72 if settled else 1.)
            if part_id=='station1' and (front or settled): continue
            if part_id=='open/station1' and not front: continue
            if part_id=='breach' and not 1.<=sec<4.43: continue
            if part_id=='debris' and not settled: continue
            if part_id=='loose/station1' and not 0.<=elapsed<(trajectory().shape[2]-1)/50.: continue
        p=arr('vertices',3)
        normal=arr('normal',3) if 'normal' in part else np.zeros_like(p)
        if 'bind' in part:
            a=np.array(part['bind'],dtype='f').reshape(-1,4,3)
            ids=arr('bones',0,'<i4').reshape(len(p),-1)
            weights=arr('weights',0).reshape(len(p),-1)
            transform=np.einsum('nkij,nk->nij',a[ids],weights)
            p=np.einsum('ni,nij->nj',p,transform[:,:3,:])+transform[:,3,:]
            normal=np.einsum('ni,nij->nj',normal,transform[:,:3,:])
        world=np.array(part['matrix'],dtype='f').reshape(4,3)
        xyz=p@world[:3]+world[3]
        assert np.isfinite(xyz).all(),name
        faces=(arr('i',3,'<i4') if 'i' in part else np.arange(len(p)).reshape(-1,3))[:,::-1]
        if not faces.size: continue
        # Mirrored scaffold bays retain their normals only after changing parity.
        if np.linalg.det(world[:3])<0: faces=faces[:,::-1]
        color=arr('c',4)[:,:3].copy() if 'c' in part else np.ones_like(xyz)
        uv=arr('uv',2).copy() if 'uv' in part else np.zeros((len(p),2),'f')
        uv2=arr('uv2',2) if 'uv2' in part else np.zeros((len(p),2),'f')
        mode=part['type']
        tex=part['texture']
        tint=np.array(part['tint'])
        def material(path,gloss=.68):
            tag=[path,gloss]
            if tag not in labels: labels.append(tag)
            return labels.index(tag)
        ids=np.full(len(faces),material(tex),dtype=np.int32)
        if mode=='masonry':
            layer=np.rint(uv2[faces[:,0],0]).astype(int)%16
            group=np.rint(uv2[faces[:,0],1]).astype(int)
            stage=part.get('stage',1.)
            install=arr('c',4)[:,3]
            keep=(install[faces[:,0]]<=stage+.002)&((group!=7)|(.126<=stage<.947))
            if 'centers' not in part and not part.get('soil'): keep&=single_sheet(p,faces)
            shutter=(np.rint(uv2[:,1])==3)&(p[:,1]<.44)
            entry=part.get('entry',0.)
            roll=3.35*(.16+.77*entry)
            xyz[shutter,1]+=roll
            uv[shutter & (np.rint(uv2[:,0])%16==10),1]-=.5*roll
            if entry and 'hinge' in part:
                # Match masonry.gdshader, using the authored local hinge,
                # before placing the rotated door in the studio.
                turn=1.48*entry
                co,si=np.cos(turn),np.sin(turn)
                mat=np.float32([[co,0,-si],[0,1.,0],[si,0,co]])
                x,z=part['hinge']
                anchor=np.float32([x,0.,z])
                leaf=np.isin(np.rint(uv2[:,1]),[9,10])
                xyz[leaf]=((p[leaf]-anchor)@mat+anchor)@world[:3]+world[3]
                normal=normal.copy()
                normal[leaf]=normal[leaf]@mat
            if sec>=0:
                outside=(uv2[faces[:,0],0]>=16.)|(group==12)
                if part_id=='open/station1' and front:
                    keep&=~outside
                    color*=.47
                if 'anchors' in part:
                    anchor=arr('anchors',4)
                    age=sec-(1. if part_id=='breach' else 3.72)
                    phase=np.clip((age-.121-anchor[:,2])/.266,0,1)
                    away=np.clip((sec-3.94)/.49,0.,1.) if part_id=='breach' else 0.
                    xyz[:,1]-=1.94*(1.-phase*phase*(3.-2.*phase)+away*away*(3.-2.*away))
                    keep&=phase[faces[:,0]]>0.
                if part_id=='loose/station1':
                    keep&=(outside&(group!=26)) if front else ~outside
                    xyz,normal,alive=released(xyz,normal,arr('centers',4),elapsed)
                    keep&=alive[faces[:,0]]>.001
                    color*=max(.27,.711-.23*elapsed)
            if stage<1:
                t=np.clip((stage+.002-install)/np.minimum(.044,1.002-install),0,1)
                xyz[:,1]+=.185*(1.-t*t*(3.-2.*t))*(install>.045)*(uv2[:,1]!=7)
            if not np.any(keep): continue
            layer=layer[keep]
            group=group[keep]
            faces=faces[keep]
            color*=color
            color[np.isin(np.rint(uv2[:,1]).astype(int),[4,12])]*=[.15,.27,.38]
            ids=np.array([material(f'.work/cards/layer{i}.png') for i in range(16)])[layer]
            glass=np.isin(group,[1,6,10,15,16])
            ids[glass]=material('',.23)
            color[faces[glass].ravel()]=[.032,.062,.075]
        elif mode=='interior':
            # [FICTIONAL] Keep the production pigment and finish IDs. The
            # second UV fractions belong to the game's baked light sheet.
            color*=color
            for kind in np.unique(np.floor(uv2[:,0]).astype(int)):
                which=np.floor(uv2[faces[:,0],0]).astype(int)==kind
                ids[which]=material(f'.work/cards/layer{kind}.png',.69)
            service=np.floor(uv2[faces[:,0],1]).astype(int)
            ids[service==4]=material('!light',.38)
            ids[np.isin(service,[6,7])]=material('',.79)
            ids[service==5]=material('@canvas',.88)
            ids[service==8]=material('.work/rooms43/stationery.png',.77)
        elif mode=='cloth':
            if 'pattern' in part:
                # [FICTIONAL] The packs now have full-panel weave coordinates.
                # Use the same cloth dye and pocket cut as in the field.
                kind=arr('pattern',4)[:,3]
                tag=np.rint(kind).astype(int)
                canvas=(kind>7.75)&(kind<11.75)
                cut=tag==11
                printed=(np.array([1032.,1745.])+uv[cut,::-1]*[333.,292.])/2048.
                trim=np.where(tag==8,0,np.where(tag==10,5,1))
                uv[canvas,0]=(1747.+40.*trim[canvas])/2048.
                uv[canvas,1]=.716
                uv[cut]=printed
                color[canvas]*=.79
                # [FICTIONAL] At portrait scale the side straps are a few pixels
                # wide. Keep their woven swatch and the metal catches distinct.
                # The crown (16) already uses its radial patch on the print.
                for patch,slot,scale in [(18,2,.81),(19,1,.72),(20,1,.61),
                                         (22,1,.69),(28,4,1.),(29,1,.78)]:
                    chosen=tag==patch
                    uv[chosen]=[(1747.+40.*slot)/2048.,.716]
                    color[chosen]*=scale
                for patch,dye,matte in [(17,[.038,.032,.026],.81),(21,[.021,.019,.016],.54),
                                         (23,[.027,.025,.021],.57),(24,[.083,.076,.058],.36),
                                         (25,[.41,.36,.259],.36),(26,[.045,.041,.035],.87),
                                         (27,[.029,.026,.021],.42)]:
                    chosen=tag==patch
                    if chosen.any():
                        ids[chosen[faces[:,0]]]=material('',matte)
                        color[chosen]*=dye
                clasp=tag==6
                if np.any(clasp):
                    ids[clasp[faces[:,0]]]=material('',.53)
                    color[clasp]*=[.028,.027,.023]
                    color[clasp & (kind>6.24)]*=[2.71,2.37,1.78]
                color[(tag==4) | (tag==7)]*=.524
            face=uv2[:,0]>.04
            if 'soaked' in part:
                # [FICTIONAL] Follow the same leg, garment height and clock
                # as the realtime cloth, even when the sole leaves the bed.
                left,right,lt,rt,clock=part['soaked']
                line=np.where(uv2[:,1]>.5,left,right)
                age=clock-np.where(uv2[:,1]>.5,lt,rt)
                t=np.clip((age-3)/18,0.,1.)
                hem=(np.abs(uv2[:,1]-.5)-.041)/.55-line
                t2=np.clip((hem+.023)/.049,0.,1.)
                wet=(line>.001)*(~face)*(1.-t*t*(3.-2.*t))*(1.-t2*t2*(3.-2.*t2))
                color*=1.-wet[:,None]*np.array([.565,.591,.618])
            globe=face & (uv[:,0]>1.1)
            uv[face]=np.clip(uv2[face],.02,.98)
            uv[face,0]=(uv[face,0]+part['face']%5)*.2
            uv[face,1]=(uv[face,1]+part['face']//5)*.25
            ids[face[faces[:,0]]]=material('assets/units/people/portraits.png',.58)
            if 'pattern' in part:
                fringe=(kind>11.8)&(kind<13.8)
                ids[fringe[faces[:,0]]]=material('',.81)
                color[fringe]=[.052,.027,.014]
            if globe.any():
                # [FICTIONAL] At card resolution the whole eye spans a few
                # pixels. Use the member's iris value and a steady gaze here.
                ids[globe[faces[:,0]]]=material('',.313)
                x,y=(uv2[globe]*256.-[128.,77.]).T
                r=np.hypot(abs(x)-35.35,y+.4*np.sign(x)+.92)
                dye=np.asarray(part.get('iris',[.142,.097,.064]))
                tone=dye[None,:]*np.clip(1.96-r*.219,.213,1.09)[:,None]
                tone[r<1.97]=[.003,.002,.002]
                tone[r>5.54]=[.328,.284,.246]
                color[globe]*=tone
        elif mode=='lamps':
            # The game's vertex color describes the holder. The lens
            # selection lives in UV2, including the neutral front glass.
            kind=np.rint(uv2[:,0]).astype('i')
            palette=np.array([[.028,.032,.031],[.384,.373,.311],[.793,.254,.044],
                              [.231,.225,.193],[.473,.027,.012],[.684,.162,.027],
                              [.29,.29,.269],[.516,.023,.014]])
            color[:]=palette[kind]
            ids[:]=material('',.24)
        elif mode in ('glazing','cab_glass','laminate'):
            color[:]=[.035,.078,.099]
            if name.endswith('-13'):
                color[:]=[.022,.039,.041]
                ids[:]=material('',.26)
            else: ids[:]=material('',.15)
        elif mode=='shutter':
            # [FICTIONAL] Static exposure on the same closed blades as
            # the active game, including the split pair on the Apache.
            color[:]=tint
            caps=(uv[:,0]>.961)&(uv[:,0]<.992)
            if name in ('unit-1-8','unit-3-8'):
                color[caps]=[.53,.338,.066]
            ids[:]=material('',.52)
        elif mode=='instruments':
            color[:]=[.237,.294,.281]
        elif mode=='costume':
            # [FICTIONAL] The deforming strap is generated by the runtime
            # vertex shader. Drop the unstretched strip. Use the actual
            # painted islands on the third rifle and dye on the other kits.
            part_kind=np.rint(uv[:,0]).astype('i')
            active=part_kind[faces[:,0]]!=6
            faces=faces[active]
            ids=np.full(len(faces),material('',.47),dtype=np.int32)
            color**=2.
            color*=np.clip(.77+.23*uv[:,1,None],.66,1.15)
            color[part_kind==3]*=[.89,.814,.757]
            island=part_kind==9
            if np.any(island):
                import zlib
                path=directory/'rifle.png'
                texels=zlib.decompress((ROOT/'assets/fieldwork/carry_dye.bin').read_bytes())
                Image.frombytes('RGBA',(1024,1024),texels).save(path,compress_level=2)
                slot=material(path.relative_to(ROOT).as_posix(),.553)
                ids[island[faces[:,0]]]=slot
                uv[island]=uv2[island]
                color[island]=[.573,.605,.634]
        elif mode=='fieldwork':
            color*=color
            if 'stage' in part:
                start,stop=uv2.T
                stage=part['stage']
                shown=(stop>=1.99)|((stage>=start)&(stage<=stop))
                keep=shown[faces[:,0]]
                ids=ids[keep]
                faces=faces[keep]
                def falloff(t):
                    t=np.clip(t,0,1)
                    return 1.-t*t*(3.-2.*t)
                release=part.get('handoff',-2.)
                drop=np.where((release>=-1.)&(np.abs(release-start)>.0001),.038,.21)
                xyz[:,1]+=(drop*falloff((stage-start)/.03)**2+.096*falloff((stop-stage)/.02))*(stop<1.99)
            # The board movement, grain scale and temperature follow the game finish.
            if 'grain' in part: p=p+part['grain']
            kind=np.rint(uv[:,0]).astype(int)
            wood=kind==2
            if np.any(wood):
                pointing=np.abs(normal[:,0])>.66
                projection=np.stack([np.where(pointing,p[:,2],p[:,0]),
                                     np.where(pointing,p[:,1],p[:,1]+p[:,2])],axis=1)
                uv[wood]=projection[wood]*[.547,.516]+[.19,.048]
                color[wood]*=[2.41,3.73,4.0]
                ids[wood[faces[:,0]]]=material('.work/cards/layer6.png',.69)
            for k,rough in [(0,.47),(1,.88),(3,.44),(4,.78)]:
                use=kind==k
                if not np.any(use): continue
                projection=np.argmax(np.abs(normal),axis=1)
                u=np.where(projection==0,p[:,2],p[:,0])
                v=np.where(projection==1,p[:,2],p[:,1])
                uv[use]=np.stack([u[use],v[use]],axis=1)*(3.62 if k in (1,4) else 2.34)
                ids[use[faces[:,0]]]=material('@'+('canvas' if k in (1,4) else 'enamel'),rough)
            if name.endswith('-12'): color*=[1.49,1.21,1.18]
        elif mode=='panel':
            # [FICTIONAL] Preserve the paint identifiers as stored in the
            # game mesh. The field camouflage uses the shader's oblique UVs.
            key=part['face']
            # The high bits tag paired openings for the animated game.
            style=np.rint(uv[:,0]).astype('i')
            paint=(style%8==0) if key in (140,141,142,143) else uv[:,0]<.5
            if key in (21,31,131,141):
                x,y,z=p[paint].T
                uv[paint]=np.stack([z+.719*x,-y+.691*x],axis=1)*.142+tint[0]
                color[paint]/=[.185,.205,.057]
                if key==131: color[paint]*=[.821,.794,.858]
                ids[paint[faces[:,0]]]=material('assets/units/column/blocks.png',.67)
            if key==20:
                color[paint]*=[.761,.624,.498]
            if key==30:
                color[paint]*=[.943,.861,.716]
            if key==33:
                x,y,z=(p[paint]*[.896,1.31,1.94]).T
                mask=np.sin(z+.77*np.sin(x+1.3*y)+6*tint[0])+.39*np.cos(x*2.131+z*1.91-.93*y)>.054
                tones=([.801,.957,.73],[.319,.36,.427]) if tint[0]>.65 else ([1.61,1.51,1.51],[.83,.544,.461])
                color[paint]*=np.where(mask[:,None],tones[1],tones[0])
            dust=np.clip((1.7-p[:,1])*.193,0.,.3)[:,None]
            color+=dust*([.125,.091,.059]-color)
        elif mode=='finish' and not np.allclose(tint,1.):
            color*=np.clip(tint*2.6+.57,.4,1.56)
        elif mode=='paint':
            color*=tint
        elif mode=='tyre':
            color*=.721
        if not np.isfinite(color).all(): raise ValueError(name+' invalid colors')
        # Godot +Y is up, -Z is forward. Blender +Z is up, -Y is forward.
        allp.append(xyz[:,[0,2,1]]*[-1,1,1])
        allt.append(faces+base)
        n=normal@np.linalg.inv(world[:3]).T
        n/=np.maximum(1.e-9,np.linalg.norm(n,axis=-1,keepdims=True))
        allnorm.append(n[:,[0,2,1]]*[-1,1,1])
        allc.append(np.c_[color,np.ones(len(color),'f')])
        uv[:,1]=1.-uv[:,1]
        alluv.append(uv)
        allm.append(ids)
        base+=len(xyz)
    pts=np.vstack(allp)
    tris=np.vstack(allt).astype('i')
    tone=np.vstack(allc)
    uv=np.vstack(alluv)
    mats=np.concatenate(allm).astype('i')
    # Compact away any unused perimeter vertices before fitting the lens.
    keep,renum=np.unique(tris.ravel(),return_inverse=True)
    pts=pts[keep].astype('f')
    tris=renum.reshape(-1,3).astype('i')
    np.savez(directory/(name+'.npz'),pos=pts,tri=tris,normal=np.vstack(allnorm)[keep].astype('f'),color=tone[keep],uv=uv[keep],mat=mats,materials=json.dumps(labels))
    print(name,len(tris),np.round(np.ptp(pts,axis=0),2),flush=True)

if __name__=='__main__':
    command='--command' in sys.argv[1:]
    args=[item for item in sys.argv[1:] if item!='--command']
    source=WORK/'command' if command else WORK
    if not args or not (WORK/'layer0.png').exists(): masonry()
    for name in args or sorted(x.stem for x in source.glob('*.json')):
        object_data(name,directory=source)
