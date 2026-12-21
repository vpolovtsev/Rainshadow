"""[FICTIONAL] Build the air crash meshes and compact contact sets.

The ordinary airframe retains its texture cache. Fracture materials are
markers for the matching surfaces already loaded by the flight artist.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import numpy as np
from scipy.spatial import ConvexHull
from saw import ROLES, prepare, joint
from hulls import BANK, NAMES
from flanges import flange


def outline(vertices,keel):
    # Small set of contacts from the actual silhouette, augmented with
    # extremities of the undercarriage and the belly along the centerline.
    cloud=np.ascontiguousarray(vertices[:,:3])
    hull=ConvexHull(cloud)
    outer=cloud[hull.vertices]
    directions=np.indices((3,3,3)).reshape(3,-1).T-1
    directions=directions[np.abs(directions).sum(1)>0]
    points=outer[np.argmax(outer@directions.T,axis=0)].tolist()
    if keel:
        lo,hi=outer[:,2].min(),outer[:,2].max()
        zones=np.linspace(lo-.01,hi+.01,8)
        for start,end in zip(zones,zones[1:]):
            mask=cloud[(cloud[:,2]>=start)&(cloud[:,2]<end)]
            if len(mask):
                for side in (-.66,.0,.66):
                    points.append(mask[np.argmin(mask[:,1]+mask[:,0]*side)])
    # Weld near-duplicates to avoid applying the same impulse twice.
    probe=[]
    for p in points:
        if not probe or min(np.linalg.norm(np.asarray(probe)-p,axis=1))>.117:
            probe.append(p)
    return np.asarray(probe)


class Writer:
    def __init__(self,name):
        self.name=name
        self.header={'asset':{'version':'2.0','generator':'Rainshadow flight partitions'},
            'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'name':name+'_sections','children':[]}],
            'materials':[],'accessors':[],'meshes':[],'bufferViews':[]}
        self.data=bytearray()
        self.tags={}

    def array(self,values,channel):
        d=self.data
        indices=channel=='indices'
        data=values.astype('<u4' if indices else '<f4')
        assert np.all(np.isfinite(data))
        views=self.header['bufferViews']
        views.append(dict(buffer=0,byteOffset=len(d),byteLength=data.nbytes,target=34963 if indices else 34962))
        d.extend(data.tobytes(order='C'))
        count=len(data)
        info={'bufferView':len(views)-1,'type':'SCALAR' if indices else 'VEC'+str(values.shape[1]),
            'componentType':5125 if indices else 5126,'count':count}
        if channel=='POSITION':
            info.update(min=data.min(0).tolist(),max=data.max(0).tolist())
        access=self.header['accessors']
        access.append(info)
        return len(access)-1

    def material(self,key):
        if key not in self.tags:
            mats=self.header['materials']
            self.tags[key]=len(mats)
            mats.append({'name':'lost_'+key,'doubleSided':True,
                    'pbrMetallicRoughness':{'metallicFactor':.14,'roughnessFactor':.62}})
        return self.tags[key]

    def mesh(self,key,parts):
        primitives=[]
        for layer,tris in parts.items():
            area=np.cross(tris[:,1,:3]-tris[:,0,:3],tris[:,2,:3]-tris[:,0,:3])
            keep=tris[np.linalg.norm(area,axis=1)>1e-9]
            if not len(keep):
                continue
            data,ids=np.unique(keep.reshape(-1,11),axis=0,return_inverse=True)
            attrs={name:self.array(data[:,a:b],name) for name,a,b in (
                ('POSITION',0,3),('NORMAL',3,6),('TEXCOORD_0',6,8),('COLOR_0',8,11))}
            primitives.append(dict(attributes=attrs,indices=self.array(ids.ravel(),'indices'),material=self.material(layer)))
        h=self.header
        name=ROLES[key]
        h['meshes'].append({'name':self.name+'_'+name,'primitives':primitives})
        h['nodes'][0]['children'].append(len(h['nodes']))
        h['nodes'].append({'name':name,'mesh':key})

    def save(self,path):
        self.header['buffers']=[{'byteLength':len(self.data)}]
        header=json.dumps(self.header,separators=(',',':'),allow_nan=False).encode()
        header+=b' '*(-len(header)%4)
        size=28+len(header)+len(self.data)
        with path.open('wb') as f:
            f.write(struct.pack('<4sIIII',b'glTF',2,size,len(header),0x4e4f534a))
            f.write(header)
            f.write(struct.pack('<II',len(self.data),0x004e4942))
            f.write(self.data)
        return size


def build(name,out):
    h,groups,seams=prepare(name)
    data=Writer(name)
    planes={}
    probes=[]
    for index,pieces in enumerate(groups):
        p=np.concatenate([tris[:,:,:3].reshape(-1,3) for tris in pieces.values()])
        probes.append(outline(p,index==0))
        if index:
            coords=np.vstack([v[:,:,:3].reshape(-1,3) for v in seams[index].values()])
            planes[index]=(coords.min(0)+coords.max(0))*.5
            pieces['rim%d'%index]=flange(name,index,seams[index],False)
        else:
            for part in range(1,4):
                pieces['rim%d'%part]=flange(name,part,seams[part],True)
        data.mesh(index,pieces)
    size=data.save(out/(name+'_parts.glb'))
    line=['[gd_resource type="Resource" format=3]','','[resource]']
    line+=['metadata/source = "'+hashlib.sha256(h.blob).hexdigest()+'"']
    def store(key,points):
        numbers=', '.join('%.5f'%x for x in np.asarray(points).ravel())
        line.append('metadata/'+key+' = PackedVector3Array('+numbers+')')
    store('joints',[planes[k] for k in range(1,4)])
    for key,points in enumerate(probes):
        store(ROLES[key],points)
    (out/(name+'_fit.tres')).write_text('\n'.join(line)+'\n',encoding='utf8',newline='\n')
    print(name,'probes',list(map(len,probes)),round(size/2**20,2),'MiB',flush=True)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('name',nargs='*')
    parser.add_argument('--out',type=Path,default=BANK/'debris')
    args=parser.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    for name in args.name or NAMES:
        build(name,args.out)
