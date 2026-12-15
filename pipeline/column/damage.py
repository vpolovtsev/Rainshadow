"""[FICTIONAL] Prepare the five patrol inspection poses and OSL preview.
Mesh-space deformation follows aftermath.gdshaderinc. No player inputs changed.
"""
from pathlib import Path
import json, os
os.environ['OPENCV_IO_ENABLE_OPENEXR']='1'
import numpy as np
import cv2
ROOT=Path(__file__).resolve().parents[2]
DATA=ROOT/'.work/cards/wear'
DIR=ROOT/'assets/units/column'
MAT=ROOT/'code/aftermath.gdshaderinc'


def smooth(a,b,v):
    t=np.clip((v-a)/(b-a),0,1)
    return t*t*(3-2*t)


def buckle(p,state,folds=None):
    if state['loss']==0.: return p
    marks=np.array(state['marks'],'f')
    if folds is not None:
        d=folds(p,state)
    else:
        # Reproduce the earlier five-stage comparison for the original edit.
        dist=np.min([np.linalg.norm(p-m[:3],axis=1)/m[3] for m in marks if m[3]>0],axis=0)
        d=p+.001
        d/=np.maximum(1.e-6,np.linalg.norm(d,axis=1,keepdims=True))
        d*=(-min(.082,marks[0,3]*.14)*(1.-smooth(0.,.55,dist)))[:,None]
    if state['loss']>=.999 and folds is None:
        x,y,z=p.T
        seed=state['seed']
        sag=smooth(-.1,1.7,y)
        d[:,1]-=sag*(.153+.115*np.sin(z*2.1+seed)+.043*np.sin(x*6.+z*4.))
        d[:,0]+=sag*.11*np.cos(z*1.92+seed)
        top=smooth(.87,1.91,y)
        crease=np.abs(z+.42*x+.46*np.sin(seed*2.05))
        pinch=1.-smooth(.014,.29,crease)
        crush=top*(1.-smooth(.07,1.04,crease))
        side=smooth(.32,.91,np.abs(x))
        curl=np.sin(z*4.37-y*2.25+seed)
        d[:,0]-=np.sign(x)*side*(.084*crush+.059*pinch*top+.034*curl*top)
        d[:,1]+=-crush*.137-.075*pinch*top+.019*side*curl
        d[:,2]+=.047*top*np.sin(x*4.15+seed+.74*z)
    return p+d


def batch(k,state,folds=None):
    cfg=json.loads((DATA/f'pose{k}.json').read_text())
    blob=(DATA/f'pose{k}.raw').read_bytes()
    def arr(key,n=1,typ='<f4'):
        offset,length=cfg['arrays'][int(part[key])]
        return np.frombuffer(blob,dtype=typ,offset=offset,count=length//4).reshape(-1,n)
    bodies={}
    for i,part in enumerate(cfg['parts']):
        key=str(i)+'_'
        orig=arr('vertices',3)
        normal=arr('normal',3) if 'normal' in part else np.zeros_like(orig)
        mode=part['type']
        p=buckle(orig,state,folds) if mode!='tyre' and 'loose' not in part else orig
        world=np.array(part['matrix']).reshape(4,3)
        if mode=='tyre':
            p=orig.copy()
            up=(world[:3]@np.array(state['up']))[1:]
            up/=np.linalg.norm(up)
            shear=np.array([-up[1],up[0]])
            deflated=smooth(.79,.995,smooth(.47,1.,state['loss']))
            limit=.953-.131*deflated
            drop=-p[:,1:]@up
            contact=smooth(.66,limit,drop)
            rubber=smooth(.62,.88,np.linalg.norm(p[:,1:],axis=1))
            slide=p[:,1:]@shear
            p[:,1:]+=np.maximum(drop-limit,0.)[:,None]*up
            p[:,1:]+=(slide*.24*contact*deflated*rubber)[:,None]*shear
            p[:,0]*=1.+(.067+.31*deflated*rubber)*contact
        if 'loose' in part:
            # Keep the mesh pivot for the sampled transforms. Preserve its
            # original body-space coordinate for smoke and flaking.
            orig=p+np.asarray(part['pivot'],'f')
            world=np.vstack([np.eye(3),state['base']])
        if state.get('creased'):
            # Keep everything in its object space for the new moving study.
            world=np.vstack([np.eye(3),state['base']])
        xyz=p@world[:3]+world[3]-state['base']
        tri=(arr('i',3,'<i4') if 'i' in part else np.arange(len(p)).reshape(-1,3))[:,::-1]
        color=arr('c',4)[:,:3].copy() if 'c' in part else np.ones_like(p)
        uv=arr('uv',2) if 'uv' in part else np.zeros((len(p),2),'f')
        if mode=='finish':
            color*=np.clip(np.array(part['tint'])*2.6+.57,.4,1.56)
        if mode=='tyre' and not state.get('creased'):
            b=smooth(.47,1.,state['loss'])*.93
            steel=smooth(.058,.131,color[:,0:1])
            ash=np.array([.009,.008,.007])+.63*steel*np.array([.122,.084,.057])
            ash*=.93+.23*np.sin(p[:,2:]*41.+p[:,1:2]*17.33)
            color=color*.72*(1.-b)+ash*b
        bent=normal
        if k==4 and mode in ('finish','inside'):
            a,b,c=p[tri.T]
            cross=np.cross(b-a,c-a)
            # Retain the split shading normals on creases and texture seams.
            signs=np.sign(np.einsum('ij,ij->i',cross,normal[tri[:,0]]))
            accumulated=np.zeros_like(normal)
            for ix in tri.T: np.add.at(accumulated,ix,cross*signs[:,None])
            flat=accumulated/np.maximum(1.e-8,np.linalg.norm(accumulated,axis=1,keepdims=True))
            bent=.37*normal+.63*flat
        n=bent@np.linalg.inv(world[:3]).T
        n/=np.maximum(1.e-8,np.linalg.norm(n,axis=1,keepdims=True))
        bodies[key+'xyz']=np.float32(xyz[:,[0,2,1]]*[1.,-1.,1.])
        bodies[key+'n']=np.float32(n[:,[0,2,1]]*[1.,-1.,1.])
        bodies[key+'orig']=orig
        bodies[key+'axis']=normal
        bodies[key+'uv']=uv
        alpha=np.ones(len(color))
        if mode=='glazing' and state.get('creased') and 'c' in part:
            alpha=arr('c',4)[:,3]
        bodies[key+'colors']=np.float32(np.c_[color,alpha])
        bodies[key+'tri']=np.int32(tri)
    np.savez(DATA/f'body{k}.npz',**bodies)
    total=sum(len(v) for name,v in bodies.items() if name.endswith('_tri'))
    print('Stage',k,total,'triangles',flush=True)


def compile_fields(transform=None):
    # Translate the actual shared paint expressions. Shader coordinates and
    # input uniforms are supplied by the model in the studio renderer.
    game=MAT.read_text(encoding='utf-8-sig')
    work=game[game.index('float pit ='):game.index('clearcoat *= 1.-burnt;')]
    work=work.replace('vec3','color')
    for key in ('flakes','broad'):
        for i,c in enumerate('rgb'):
            work=work.replace(key+'.'+c,key+'['+str(i)+']')
    for i,c in enumerate('xyz'):
        work=work.replace('q.'+c,'q['+str(i)+']')
    work=work.replace('fire_seed','Seed').replace('float shadow =','float darkening =').replace('total*shadow*','total*darkening*')
    studio=Path(__file__).with_name('patina.osl').read_text(encoding='utf-8-sig')
    out=studio.replace('/* WEAR */',work)
    if transform: out=transform(out)
    (DATA/'Damaged.osl').write_text(out,encoding='utf-8',newline='\n')
    masks=np.fromfile(DIR/'wear.bin','u1').reshape(1024,1024,4).astype('f')/255
    detail=cv2.imread(str(DIR/'enamel.png'),cv2.IMREAD_UNCHANGED if transform else cv2.IMREAD_COLOR).astype('f')/255.
    assert cv2.imwrite(str(DATA/'Detail.exr'),detail)
    assert cv2.imwrite(str(DATA/'Wear.exr'),masks[:,:,[2,1,0,3]])


if __name__=='__main__':
    compile_fields()
    for k,state in enumerate(json.loads((DATA/'pose.json').read_text())):
        batch(k,state)
