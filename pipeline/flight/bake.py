# [FICTIONAL] Rendered vehicle fittings, shape and finish are game art.
"""Run with Python 3, NumPy, SciPy, Pillow, OpenCV and Node.js, from any cwd.
Usage: python -B bake.py [falcon chengdu flanker phantom apache storm hind cobra]
"""
import os
for var in ('OMP_NUM_THREADS','MKL_NUM_THREADS','OPENBLAS_NUM_THREADS'):
    os.environ[var] = '1'
import io
import json
import struct
import subprocess
import sys
import cv2
import numpy as np
from PIL import Image
from source import NAMES, REFERENCE, OUTPUT
from shapes import build
from cabins import detail
from coachwork import spanwise
from finish import skin, glazing, SPLIT, SIZE

cv2.setNumThreads(2)
REDUCE = '''
const { MeshoptSimplifier } = await import(process.argv[1]);
const fs = await import('node:fs');
await MeshoptSimplifier.ready;
const input=fs.readFileSync(0);
const count=input.readUInt32LE();
const xyz=new Float32Array(input.buffer,input.byteOffset+4,count*3);
const mesh=new Uint32Array(input.buffer,input.byteOffset+4+xyz.byteLength);
const budget=Math.trunc(mesh.length/9)*3;
const [indices]=MeshoptSimplifier.simplify(mesh,xyz,3,budget,.0014,['PreserveFolds']);
process.stdout.write(new Uint8Array(indices.buffer,indices.byteOffset,indices.byteLength));
'''


def reduce(part):
    if len(part.xyz)<3000:
        return
    coords,first,indices=np.unique(part.xyz.reshape(-1,3).round(5),axis=0,return_inverse=True,return_index=True)
    data=struct.pack('<I',len(coords))+coords.astype('<f4').tobytes()+indices.astype('<u4').tobytes()
    tool=(REFERENCE/'meshoptimizer/meshopt_simplifier.mjs').as_uri()
    result=subprocess.check_output(['node','--input-type=module','-e',REDUCE,tool],input=data,
                                   creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
    keep=np.frombuffer(result,dtype='<u4').reshape(-1,3)
    part.xyz=coords[keep]
    part.tint=part.tint.ravel()[first[keep]]


def norm(a):
    return np.linalg.norm(a,axis=-1)


def unit(a):
    return a/np.maximum(1e-12,norm(a))[...,None]


def face_vectors(p):
    return np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0])


def corner_normals(p, glass):
    # Angle-weighted normals across UV splits. Stop at genuine hard breaks.
    a=unit(np.roll(p,1,1)-p)
    b=unit(np.roll(p,-1,1)-p)
    weights=np.arccos(np.clip((a*b).sum(-1),-1.,1.)).ravel()
    normals=np.repeat(unit(face_vectors(p)),3,axis=0)
    _,labels=np.unique(p.reshape(-1,3).round(5),axis=0,return_inverse=True)
    labels=labels.ravel()
    order=np.argsort(labels)
    counts=np.bincount(labels)
    first=np.cumsum(counts)-counts
    smooth=np.zeros_like(normals)
    cosine=.39 if glass else .64
    for k in range(counts.max()):
        i=np.flatnonzero(counts[labels]>k)
        j=order[first[labels[i]]+k]
        weight=weights[j]*((normals[i]*normals[j]).sum(-1)>cosine)
        smooth[i]+=normals[j]*weight[:,None]
    return unit(smooth).reshape(p.shape)


def round_joined_edges(part):
    # Interpolate a curved midpoint along smooth shared edges only. Open
    # borders and creased edges stay exactly on the source silhouette. Weld
    # the result by undirected edge so no view can reveal a tesselation crack.
    p=part.xyz
    n=corner_normals(p,True)
    q=np.roll(p,-1,1)
    m=np.roll(n,-1,1)
    d=q-p
    delta=((d*m).sum(2,keepdims=True)*m-(d*n).sum(2,keepdims=True)*n)*.125
    limit=np.minimum(norm(d)*.085,.036)
    delta*=np.minimum(1.,limit/np.maximum(norm(delta),1.e-10))[...,None]
    _,ids=np.unique(p.reshape(-1,3).round(5),axis=0,return_inverse=True)
    ids=ids.reshape(-1,3)
    pair=np.stack((ids,np.roll(ids,-1,1)),axis=2).reshape(-1,2)
    _,edge,count=np.unique(np.sort(pair,axis=1),axis=0,return_inverse=True,return_counts=True)
    edge=edge.ravel()
    bend=np.zeros((len(count),3))
    np.add.at(bend,edge,delta.reshape(-1,3)*.5)
    face=unit(face_vectors(p))
    average=np.zeros_like(bend)
    np.add.at(average,edge,np.repeat(face,3,axis=0)*.5)
    bend[(count!=2)|(norm(average)<.87)]=0.
    mids=(p+q)*.5+bend[edge].reshape(p.shape)
    corners=np.array([[0,3,5],[3,1,4],[5,4,2],[3,4,5]])
    part.xyz=np.concatenate((p,mids),axis=1)[:,corners].reshape(-1,3,3)
    tone=(part.tint+np.roll(part.tint,-1,1))*.5
    part.tint=np.concatenate((part.tint,tone),axis=1)[:,corners].reshape(-1,3)


def accessibility(parts):
    # Directional visibility against the whole silhouette, including adjacent
    # shells, baked only as gentle joint/contact darkening (never a sun shadow).
    rng=np.random.default_rng(1611)
    p=np.vstack([part.xyz for part in parts])
    area=norm(face_vectors(p))
    f=p[rng.choice(len(p),size=110000,p=area/area.sum())]
    x,y=rng.random((2,len(f),1))
    x=np.sqrt(x)
    sample=f[:,0]*(1-x)+x*(f[:,1]*(1-y)+f[:,2]*y)
    pts,inv=np.unique(p.reshape(-1,3).round(4),axis=0,return_inverse=True)
    points=np.vstack([pts,sample]).astype('f')
    scale=307./norm(np.ptp(pts,axis=0))
    points=(points-(points.max(0)+points.min(0))*.5)*scale
    dark=np.zeros(len(pts),'f')
    for j in range(16):
        angle=2.39996323*j
        h=(j+.5)/16*2.-1.
        r=np.sqrt(1.-h*h)
        z=np.array([r*np.cos(angle),h,r*np.sin(angle)])
        x=unit(np.cross([0.,1.,0.],z))
        y=np.cross(z,x)
        px,py,depth=(points@np.array([x,y,z],dtype='f').T).T
        u=(px+160).astype('i');v=(py+160).astype('i')
        frame=np.full((320,320),-1e4,'f')
        np.maximum.at(frame,(v,u),depth)
        cv2.dilate(frame,np.ones((3,3),'uint8'),dst=frame)
        occluded=frame[v[:len(pts)],u[:len(pts)]]-depth[:len(pts)]
        dark+=np.clip(.55*(occluded-1.22),0.,1.)
    amount=1.-.48*np.clip((dark-6.)/9.,0.,1.)
    return amount[inv].reshape(-1,3)


def unwrap(p,finish,low,high):
    # A continuous, shallow shear across the elevation keeps cap tangents
    # defined without repeating registrations at the first steep cheek.
    if finish=='glass':
        low,high=p.min((0,1)),p.max((0,1))
        x,y,z=np.moveaxis(p,2,0)
        u=(z-low[2])/(high[2]-low[2])
        angle=np.arctan2(x,np.maximum(.01,y-low[1]))
        return np.stack([u,.5+angle/np.pi*.975],axis=2)
    xyz=.018+.964*(p-low)/(high-low)
    x,y,z=np.moveaxis(xyz,2,0)
    normals=unit(face_vectors(p))
    face=np.abs(normals)
    top=((face[:,1]>face[:,0]) & (face[:,2]<=.77))[:,None]
    u=np.where(top,z,z+.014*(x-.5))
    reverse=(normals[:,0]>0.)[:,None]
    elevation=(1.-y+reverse)*SPLIT/(2*SIZE)
    v=np.where(top, (SPLIT+x*(SIZE-SPLIT))/SIZE, elevation)
    return np.stack([u,v],axis=2)


class Export:
    def __init__(self,name):
        self.name=name
        self.data=bytearray()
        self.materials={}
        self.primitives=[]
        self.doc={'asset':{'version':'2.0','generator':'Rainshadow paint shop',
                  'copyright':'Credits and adaptations: reference/flight/SOURCES.txt'},
                  'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'name':name,'mesh':0}],
                  'meshes':[{'name':name,'primitives':self.primitives}],
                  'accessors':[],'bufferViews':[],'images':[],'textures':[],'materials':[]}

    def add(self,key,entry):
        self.doc[key].append(entry)
        return len(self.doc[key])-1

    def buffer(self,data):
        ix=self.add('bufferViews',{'buffer':0,'byteOffset':len(self.data),'byteLength':len(data)})
        self.data.extend(data)
        self.data.extend(b'\0'*(-len(self.data)%4))
        return ix

    def attr(self,array,indices=False):
        entry={'count':len(array),'type':'SCALAR' if indices else 'VEC'+str(array.shape[1]),
               'componentType':5125 if indices else 5126,'min':array.min(0).reshape(-1).tolist(),
               'max':array.max(0).reshape(-1).tolist()}
        entry['bufferView']=self.buffer(array.astype('<u4' if indices else '<f4').tobytes())
        return self.add('accessors',entry)

    def texture(self,label,pixels,normal=False):
        out=io.BytesIO()
        fmt='PNG' if normal else 'JPEG'
        Image.fromarray(pixels).save(out,fmt,quality=94,subsampling=0,compress_level=2)
        img=self.add('images',{'name':self.name+'_'+label,'mimeType':'image/'+fmt.lower(),
                               'bufferView':self.buffer(out.getvalue())})
        return {'index':self.add('textures',{'source':img})}

    def material(self,finish):
        props={}
        mat={'name':self.name+'_'+finish,'doubleSided':True,'pbrMetallicRoughness':props}
        if finish=='metal':
            props.update(baseColorFactor=[.069,.078,.078,1.],metallicFactor=.43,roughnessFactor=.45)
        elif finish=='trim':
            props.update(metallicFactor=.15,roughnessFactor=.47)
        else:
            if finish=='glass':
                color,orm=glazing(self.name)
                mat.update(alphaMode='BLEND',doubleSided=False)
                props.update(baseColorFactor=[1.,1.,1.,.51])
            else:
                color,orm,normals=skin(self.name,self.low,self.high)
                mat['normalTexture']=self.texture('normal',normals,True)
            props.update(baseColorTexture=self.texture(finish,color),
                         metallicRoughnessTexture=self.texture(finish+'_orm',orm))
        return self.add('materials',mat)

    def mesh(self,p,n,uv,tint,finish,joint):
        primitives=self.primitives
        if joint:
            # Register the two moving masses in model space. The pose code
            # uses these actual pivots, not a second artist-maintained table.
            origins={
                'apache': ((0,1.97,-1.), (-.76,2.12,8.06)),
                'storm': ((0,2.23,-.54), (.5,1.84,7.26)),
                'hind': ((0,2.15,-1.79), (-.656,1.82,9.07)),
                'cobra': ((0,2.31,-2.06), (-.377,.737,6.568))
            }
            centre=origins[self.name][joint=='FinHub']
            p=p-centre
            primitives=[]
            ix=self.add('meshes',{'name':self.name+'_'+joint,'primitives':primitives})
            child=self.add('nodes',{'name':joint,'mesh':ix,'translation':centre})
            self.doc['nodes'][0].setdefault('children',[]).append(child)
        linear=np.clip(tint/1.12,.04,1.)**2.2
        if linear.ndim==2:
            linear=np.broadcast_to(linear[:,:,None],p.shape)
        data=np.concatenate((p,n,uv,linear),axis=2).reshape(-1,11).round(6).astype('f')
        verts,indices=np.unique(data,axis=0,return_inverse=True)
        attributes={'POSITION':self.attr(verts[:,:3]),'NORMAL':self.attr(verts[:,3:6]),
                    'TEXCOORD_0':self.attr(verts[:,6:8]),'COLOR_0':self.attr(verts[:,8:])}
        if finish not in self.materials:
            self.materials[finish]=self.material(finish)
        primitives.append({'attributes':attributes,'indices':self.attr(indices.ravel(),True),
                           'material':self.materials[finish]})

    def save(self):
        self.doc['buffers']=[{'byteLength':len(self.data)}]
        header=json.dumps(self.doc,separators=(',',':'),allow_nan=False).encode()
        header+=b' '*(-len(header)%4)
        dest=OUTPUT/(self.name+'.glb')
        with dest.open('wb') as f:
            f.write(struct.pack('<4sIIII',b'glTF',2,28+len(header)+len(self.data),len(header),0x4e4f534a))
            f.write(header)
            f.write(struct.pack('<II',len(self.data),0x004e4942))
            f.write(self.data)
        return dest.stat().st_size


def bake(name):
    model=Export(name)
    parts=build(name)
    for part in parts:
        reduce(part)
        valid=norm(face_vectors(part.xyz))>1.e-9
        part.xyz,part.tint=part.xyz[valid],part.tint[valid]
        if name in ('falcon','phantom','hind') and not part.joint:
            round_joined_edges(part)
            if name=='falcon' and part.finish=='skin' and len(part.xyz)<2100:
                round_joined_edges(part)
        if name=='apache' and part.finish=='skin':
            round_joined_edges(part)
        if name=='storm' and part.finish=='skin':
            # Fair over the sparse donor's broad flats without rounding the
            # actual sheet-glass boundaries or the trim cast over them.
            repeat=2 if 250<len(part.xyz)<650 else 1
            for _ in range(repeat):
                round_joined_edges(part)
    spanwise(name,parts)
    detail(name,parts)
    parts.sort(key=lambda part:(part.joint,part.finish))
    pts=np.vstack([part.xyz for part in parts])
    model.low,model.high=pts.min((0,1)),pts.max((0,1))
    ao=accessibility(parts)
    start=0
    for joint,finish in sorted(set((p.joint,p.finish) for p in parts)):
        groups=[a for a in parts if a.finish==finish and a.joint==joint]
        p=np.vstack([part.xyz for part in groups])
        visibility=ao[start:start+len(p)]
        tint=np.vstack([a.tint for a in groups])
        if finish=='trim':
            tint*=.59+.41*visibility[:,:,None]
        elif finish!='glass':
            # Contact shadow belongs in recesses, not across broad strips
            # of open paint or on clear glass in front of the interior.
            tint*=.31+.69*visibility
        start+=len(p)
        n=corner_normals(p,finish=='glass')
        uv=unwrap(p,finish,model.low,model.high)
        model.mesh(p,n,uv,tint,finish,joint)
    size=model.save()
    draws=sum(len(m['primitives']) for m in model.doc['meshes'])
    print(f'{name:<8s} {len(pts):6d} tris {draws} draws; {size/1e6:.2f} MB',flush=True)


if __name__=='__main__':
    OUTPUT.mkdir(parents=True,exist_ok=True)
    for item in sys.argv[1:] or NAMES:
        bake(item)
