"""[FICTIONAL] Assemble one flight body, moving fittings and a clear canopy.

The hull stays in local space for damage. Hub vertices move into each pivot
space here, exactly once. Triangles never carry an animated texture.
"""
import argparse
from io import BytesIO
import json
import struct
from pathlib import Path
from PIL import Image
import numpy as np
from airframes import OUTPUT, LIBRARY, FLEET, daylight, merged, TINT
from hangar import fit
from export import Exhibit
from rake import chart


class Builder(Exhibit):
    def __init__(self,name,folder,quick):
        super().__init__(name)
        self.folder=folder
        self.quick=quick
        self.data['asset'].update(generator='Rainshadow flight art',
             copyright='Authors and changes in reference/rotary/SOURCES.txt')
        self.data['nodes'][0].update(name=name)
        self.data['nodes'][0]['children']=[]

    def image(self,im,tag):
        buffer=BytesIO()
        fmt='PNG' if tag.endswith('n') or im.width<1024 else 'JPEG'
        im.save(buffer,fmt,quality=95,subsampling=0,compress_level=3)
        pics=self.data.setdefault('images',[])
        slots=self.data.setdefault('textures',[])
        # Preserve the five existing Godot texture resource IDs by name.
        key={'0n':'normal','0paint':'skin','0rough':'skin_orm'}.get(tag)
        if key is None:
            key='glass' if tag.endswith('paint') else 'glass_orm'
        pics.append(dict(name=self.key+'_'+key,bufferView=self.block(buffer.getvalue()),
                         mimeType='image/'+fmt.lower()))
        slots.append(dict(source=len(pics)-1))
        return dict(index=len(slots)-1)

    def part(self,name,sheet,origin=None,visibility=1.):
        if not sheet.parts:
            raise ValueError((name,'empty part'))
        p=merged(sheet.parts)
        c=np.vstack(sheet.colours).astype('f')*visibility
        maps=[None,None,None]
        if name=='skin':
            p,ids=chart(self.key,p)
            c=c[ids]
            if self.quick:
                maps=[Image.new('RGB',(8,8),v) for v in
                      ('#'+TINT[self.key],(128,128,255),(245,148,8))]
            else:
                from lacquer import skin
                maps=skin(self.key,sheet)
        elif name=='glass':
            from lacquer import glazing
            p.uv[:,0]=(p.position[:,2]-p.position[:,2].min()+.02)/(np.ptp(p.position[:,2])+.04)
            p.uv[:,1]=.5-.291*p.position[:,1]+.124*p.position[:,0]
            c=np.ones_like(p.position)
            maps=glazing(self.key)
        elif name=='instruments':
            # Preserve the card UVs and screen index.
            pass
        else:
            # Planar coordinates on small accessories only need tangent
            # continuity. Their metal and rubber are separate from the paint.
            p.uv=np.c_[p.position[:,2]+.12*p.position[:,0],
                       p.position[:,1]-.73*p.position[:,0]]
        if origin is not None:
            p.position-=origin
        self._emit(p.position,p.normal,p.uv,p.faces,c,self.key+'_'+name,*maps,False)
        material=self.data['materials'][-1]
        pbr=material['pbrMetallicRoughness']
        if name=='glass':
            material.update(alphaMode='BLEND',doubleSided=False)
            pbr.update(baseColorFactor=[1.,1.,1.,.347])
        elif name!='skin':
            pbr.update(roughnessFactor=.508,metallicFactor=.22)
        if origin is not None:
            ix=len(self.data['meshes'])
            tree=self.data['nodes']
            tree[0]['children'].append(len(tree))
            tree.append(dict(name=name,mesh=ix,translation=origin.tolist()))
            meshes=self.data['meshes']
            part=meshes[0]['primitives'].pop()
            meshes.append(dict(name=self.key+'_'+name,primitives=[part]))

    def assemble(self,m):
        stock=[('skin',m.skin),('trim',m.trim)]
        if m.cabin.parts:
            stock.append(('cabin',m.cabin))
        arrays=[p for name,s in stock for p in s.parts]
        count=sum(len(p.position) for p in arrays)
        visibility=np.ones((count,1)) if self.quick else daylight(arrays,36).reshape(-1,1)
        offset=0
        for label,s in stock:
            n=sum(len(p.position) for p in s.parts)
            self.part(label,s,visibility=visibility[offset:offset+n])
            offset+=n
        self.part('instruments',m.fore)
        self.part('glass',m.glass)
        self.part('CrownHub',m.hub,m.crown)
        self.part('FinHub',m.tail,m.axis)
        self.save(m.geometry())

    def save(self,parts):
        self.data['buffers']=[{'byteLength':len(self.blob)}]
        info=json.dumps(self.data,separators=(',',':')).encode('utf8')
        info+=b' '*(-len(info)%4)
        self.folder.mkdir(parents=True,exist_ok=True)
        target=self.folder/(self.key+'.glb')
        with target.open('wb') as f:
            f.write(struct.pack('<4sIII4s',b'glTF',2,28+len(info)+len(self.blob),len(info),b'JSON'))
            f.write(info)
            f.write(struct.pack('<I4s',len(self.blob),b'BIN\0'))
            f.write(self.blob)
        print(self.key,sum(len(p.faces) for p in parts),'faces',
              sum(len(mesh['primitives']) for mesh in self.data['meshes']),
              'draws',round(target.stat().st_size/2**20,2),'MiB',flush=True)


def build(name,library,out,quick):
    model=fit(name,library)
    Builder(name,out,quick).assemble(model)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('name',nargs='*')
    parser.add_argument('--quick',action='store_true')
    parser.add_argument('--library',type=Path,default=LIBRARY)
    parser.add_argument('--out',type=Path,default=OUTPUT)
    options=parser.parse_args()
    if not options.quick:
        from gear import wardrobe
        from booths import anchors
        from dials import atlas
        atlas(options.out)
        anchors(options.out)
        for i in range(len(FLEET)):
            wardrobe(i,options.out)
    for subject in options.name or FLEET:
        if subject not in FLEET:
            parser.error('Choose an aircraft in '+', '.join(FLEET))
        build(subject,options.library,options.out,options.quick)
