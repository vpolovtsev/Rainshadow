"""[FICTIONAL] Costumes for the four field actors. Purely visual CC0 game
props, without any mechanics. Run the import step in COSTUME.md first.
"""
from pathlib import Path
from io import BytesIO
import hashlib
import struct
import zipfile
import zlib
import numpy as np
from PIL import Image
from fieldkit import rgb, ROOT, OUT
from drape import WEB
from costume_marks import map_paint,emboss

# The costume editor's frame follows the gloves. Each figure carries a
# different silhouette. Keep motion, palette and shoulder tape independent.
FIT = [(.955, -.046, -.057, 1.),
       (.824, .065, -.019, -1.),
       (.923, -.067, -.077, -1.),
       (1.01, -.064, -.043, -1.)]
# Per slot: surface treatment and dye. Ink, coated, fabric, varnish.
DYES = [[(1,'444646'), (0,'353639'), (2,'262723')],
        [(0,'353637'), (1,'464935')],
        [(9,'ffffff')],
        [(1,'383935'), (3,'724129'), (0,'414244')]]
ARCHIVE=ROOT/'reference'/'costume'/'paint.zip'
SOURCE=ROOT/'.work'/'wardrobe'
PROOF='993aba55c8575e2cb9c17495f1f68373c9633ebc2d44b61ccecc8107e98df534'


def palette(out):
    emboss(out)
    if hashlib.sha256(ARCHIVE.read_bytes()).hexdigest()!=PROOF:
        raise ValueError('See reference/costume/SOURCES.txt for the paint archive')
    with zipfile.ZipFile(ARCHIVE) as source:
        def layer(label):
            p='Textures/AK_2/AK_2_'+label+'.png'
            image=Image.open(BytesIO(source.read(p)))
            assert image.size==(1024,1024)
            return np.asarray(image.convert('RGB'),dtype=np.uint8)

        paint=np.dstack((layer('Albedo'),layer('AO')[:,:,0]))
        relief=np.dstack((layer('Normal')[:,:,:2],layer('Roughness')[:,:,0],layer('Metalness')[:,:,0]))
    for name,stream in zip(('dye','finish'),(paint,relief)):
        (out/('carry_'+name+'.bin')).write_bytes(zlib.compress(stream.tobytes(),9))


def shell(i,detail,origin,span):
    with np.load(SOURCE/('form%d-%d.npz'%(i,detail))) as data:
        scale,x,y,flip=FIT[i]
        shift=np.array([x,y,0.])
        turn=np.array([flip,1.,flip])
        size=np.array([1.,1.,[1.05,1.075,1.17,1.29][i]])
        xyz=(data['points']-origin)*(turn*scale/span)*size+shift
        n=data['normal']*turn/size
        n/=np.maximum(.0001,np.linalg.norm(n,axis=1))[:,None]
        tags=data['layer']
        kind=np.array([d[0] for d in DYES[i]])[tags]
        shade=np.sqrt(np.array([rgb(d[1]) for d in DYES[i]])[tags])
        uv=data['uv']
        if i==2: uv[:,1]=1.-uv[:,1]
        else: uv=map_paint(i,xyz)
        stream=np.c_[xyz,n,kind,data['ambient'],uv,shade,data['rim']]
        return stream,data['faces']


def tape(i,surface):
    # Sample the outside of the actual prop under each end. The centre
    # of this woven arc follows the moving shirt and pack.
    data=surface[0]
    start,end=[(.298,-.247),(.322,-.188),(.272,-.25),(.265,-.267)][i]
    def contact(x):
        p=data[:,:3]
        dist=np.linalg.norm((p[:,:2]-[x,.022])*[.95,.92],axis=1)
        sample=p[np.argmin(dist-.52*p[:,2])]
        return (sample[0],sample[1],sample[2]+.001)

    a,b=contact(start),contact(end)
    return ribbon(a,b,i)


def ribbon(a,b,i):
    # The sweep follows a moving spline in the vertex shader. Store a
    # circular cross section for the rolled edges, two protective hems
    # and tangent-space normals for the raised cords and sliding trim.
    a,b=map(np.array,(a,b))
    cloth=np.sqrt(WEB*.46+rgb(['81745b','67664d','646253','725240'][i])*.54)
    verts=[]
    faces=[]
    def sweep(start,stop,amount,profile,tint,metal=False):
        scalars=np.array([item[:2] for item in profile])
        tangent=np.roll(scalars,-1,axis=0)-np.roll(scalars,1,axis=0)
        normals=tangent[:,::-1]*[-1.,1.]
        normals/=np.maximum(1.e-7,np.linalg.norm(normals,axis=1,keepdims=True))
        for j,t in enumerate(np.linspace(start,stop,amount)):
            p=(1.-t)*a+t*b+[0.,.287*np.sin(np.pi*t),.116*np.sin(np.pi*t)]
            for k,(u,h,v) in enumerate(profile):
                m=len(verts)
                n=len(profile)
                z=m+1 if k+1<n else m+1-n
                verts.append([*(p+[0.,h,u]),*normals[k],0.,6.,h,t,u,*(tint*v),.88 if metal else .0])
                if j:
                    faces.extend(([m-n,z,m],[m-n,z-n,z]))
    profile=[(-.0147,0.,.61),(-.0141,.0015,.95),(-.0132,.0019,1.22),
             (-.0122,.0013,.81),(-.009,.0011,1.),(.009,.0011,1.),
             (.0122,.0013,.82),(.0132,.0019,1.18),(.0141,.0015,.94),
             (.0147,0.,.61),(.014,-.0018,.77),(-.014,-.0018,.78)]
    sweep(0.,1.,41,profile,cloth)
    # Rolled adjuster and its folded return, made on the same curve.
    metal=np.sqrt(rgb('4d4b43'))
    for k in (-1,1):
        u=.016*k
        sweep(.526,.568,4,[(u-.0022,.001,.6),(u-.0014,.004,1.1),(u+.0017,.004,1.),
              (u+.0022,.001,.7),(u+.0017,-.003,.61),(u-.0017,-.003,.62)],metal,True)
    for t in (.526,.562):
        sweep(t,t+.006,3,[(-.017,.0015,.63),(-.016,.0038,1.16),(.016,.0038,1.14),
              (.017,.0015,.63),(.016,-.0027,.72),(-.016,-.0027,.71)],metal,True)
    return np.array(verts),np.asarray(faces)


def carry(i,out=OUT):
    with np.load(SOURCE/('form%d-0.npz'%i)) as data:
        xyz=data['points']
        origin=(xyz.max(0)+xyz.min(0))*.5
        span=np.ptp(xyz,axis=0)[0]
    near=shell(i,1,origin,span)
    far=shell(i,0,origin,span)
    woven=tape(i,near)
    end=len(near[0])+len(far[0])
    close=np.vstack((near[1],woven[1]+end))
    # The thin tape stays present in both levels and moves identically.
    distant=np.vstack((far[1]+len(near[0]),woven[1]+end))
    vertices=np.vstack((near[0],far[0],woven[0])).astype('<f4')
    assert np.isfinite(vertices).all() and vertices.shape[1]==14
    # Split normals and UVs survive joining. Godot uses clockwise faces.
    chosen,idx=np.unique(vertices,return_inverse=True,axis=0)
    idx=idx.ravel()
    def pack(tri):
        tri=idx[tri[:,::-1]]
        a,b,c=chosen[tri,:3].transpose(1,0,2)
        keep=np.linalg.norm(np.cross(a-b,a-c),axis=1)>1.e-12
        return tri[keep].astype('<u4')
    close,distant=pack(close),pack(distant)
    assert len(distant)<len(close)
    with (out/('carry%d.bin'%i)).open('wb') as file:
        file.write(struct.pack('<II',len(chosen),close.size))
        for group in np.split(chosen,[3,6,8,10],axis=1):
            file.write(group.tobytes())
        file.write(close.tobytes())
        file.write(struct.pack('<4sI',b'LOD1',distant.size))
        file.write(distant.tobytes())
    print('Costume',i,len(chosen),'vertices',len(close),len(distant),'triangles',flush=True)
