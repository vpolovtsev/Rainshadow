"""[FICTIONAL] Build the jets, their articulated control surfaces and crew rigs.

Inputs, credits and local tool versions are in reference/jets/SOURCES.txt.
Run python -B pipeline/jets/sortie.py and regenerate the four crash models.
Use --quick --out .work/preview to check just the bind pose during editing.
"""
import argparse
import hashlib
from PIL import Image
from carrier import *
from airchart import unwrap
from shell import Builder
from strip import adapt
from cockpit import furnish,anchors
from doors import fair
from turbine import install
from surfaces import divide,rigging
from lacquer import glass_film

SOURCES={
    '4b53e9a27.glb':'fa460820d55f7813254b4cebcb68463a638aa3597cfef30be91da25294b28ca5',
    '1e4d5f155.glb':'1217e8fb824754ce1ac94c452c3417a68d043a5e00c17ef7000cda39332a1ea8',
    'f1a700d3b.glb':'0a384beae2fe200ef6836c311f3658e409cf803f2cd007a7487937715acba008',
}
TINTS=[(105,99,77),(68,80,89),(81,95,98),(88,92,86)]


def fit(name,library):
    if name in GLBS:
        path=library/(GLBS[name]+'.glb')
        if hashlib.sha256(path.read_bytes()).hexdigest()!=SOURCES[path.name]:
            raise ValueError(f'Expected the original donor for {name}')
    m=adapt(name,library)
    fair(m)
    furnish(m)
    install(m)
    from pylons import fitments
    fitments(m)
    return divide(m)


class Pack(Builder):
    def emit(self,label,sheet,light,maps,joint=False):
        p=merged(sheet.parts)
        c=np.vstack(sheet.colours).astype('f')*light
        if label=='skin' or joint:
            p,ids=unwrap(self.key,p)
            c=c[ids]
        elif label=='glass':
            x,y,z=p.position.T
            p.uv[:,0]=(z-z.min()+.02)/(np.ptp(z)+.04)
            p.uv[:,1]=.5-.322*(y-.687)+.413*x
            c=np.ones_like(p.position)
        elif label not in ('instruments','combiner'):
            x,y,z=p.position.T
            p.uv=np.c_[z+.141*x,y-.72*x]
        self._emit(p.position,p.normal,p.uv,p.faces,c,self.key+'_'+label,*maps,False)
        mat=self.data['materials'][-1]
        pbr=mat['pbrMetallicRoughness']
        if joint:
            # Reuse the existing skin and samplers. Keep the mesh in body
            # coordinates so scars stay on the material as the hinge turns.
            self.data['materials'].pop()
            prim=self.data['meshes'][0]['primitives'].pop()
            prim['material']=0
            nodes=self.data['nodes']
            nodes[0]['children'].append(len(nodes))
            nodes.append(dict(name=label,mesh=len(self.data['meshes'])))
            self.data['meshes'].append(dict(name=self.key+'_'+label,primitives=[prim]))
        elif label=='glass':
            mat.update(alphaMode='BLEND',doubleSided=False)
            pbr.update(baseColorFactor=[1.,1.,1.,.35])
        elif label=='combiner':
            mat.update(alphaMode='BLEND',doubleSided=True)
            pbr.update(baseColorFactor=[.59,.757,.594,.218])
        elif label!='skin':
            pbr.update(roughnessFactor=.44,metallicFactor=.69 if label=='alloy' else .19)

    def assemble(self,m):
        self.data['asset'].update(generator='Rainshadow fixed-wing art',
              copyright='Authors, CC BY credits and changes in reference/jets/SOURCES.txt')
        k=NAMES.index(m.name)
        joints=[(tag,j.part) for tag,j in m.joints.items()]
        groups=[(label,s) for label,s in m.stock() if label not in ('instruments','glass','combiner')]+joints
        arrays=[p for label,s in groups for p in s.parts]
        count=sum(len(p.position) for p in arrays)
        light=np.ones((count,1)) if self.quick else daylight(arrays,26).reshape(-1,1)
        if self.quick:
            maps=[Image.new('RGB',(8,8),c) for c in ('#'+PAINT[m.name],(128,128,255),(244,159,9))]
        else:
            from livery import paint
            maps=paint(self.key,m.skin.parts+[p for j,s in joints for p in s.parts])
        offset=0
        unlit=(None,None,None)
        for label,s in groups:
            n=sum(len(p.position) for p in s.parts)
            self.emit(label,s,light[offset:offset+n],maps if label=='skin' else unlit,label in m.joints)
            offset+=n
        assert offset==count
        self.emit('instruments',m.fore,1.,unlit)
        self.emit('glass',m.glass,1.,glass_film(12871+k,TINTS[k]))
        self.emit('combiner',m.combiner,1.,unlit)
        self.save(arrays+m.glass.parts+m.fore.parts+m.combiner.parts)


def build(names,library,folder,quick):
    folder.mkdir(parents=True,exist_ok=True)
    rigging(folder)
    anchors(folder)
    for name in names:
        k=NAMES.index(name)
        if not quick:
            from mask import wardrobe
            wardrobe(k,folder)
        model=fit(name,library)
        Pack(name,folder,quick).assemble(model)


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('name',nargs='*')
    p.add_argument('--library',type=Path,default=ARCHIVE)
    p.add_argument('--out',type=Path,default=OUTPUT)
    p.add_argument('--quick',action='store_true')
    args=p.parse_args()
    if any(name not in NAMES for name in args.name):
        p.error('Choose from '+', '.join(NAMES))
    if args.quick and args.out.resolve()==OUTPUT.resolve():
        p.error('Use --out with a temporary output directory for a quick preview')
    build(args.name or NAMES,args.library,args.out,args.quick)
