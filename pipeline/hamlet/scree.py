"""[FICTIONAL] Compact the settled poses into a single surface per collapsed site."""
from struct import pack
import json
import cv2
import numpy as np
from scipy.ndimage import gaussian_filter,maximum_filter,map_coordinates
from scipy.spatial import ConvexHull
from scipy.spatial.transform import Rotation
from settle import STAGE,MODELS,BRICK,PLASTER,SLATE,TIN,CEMENT,STEEL,TIMBER,SOIL,TAR,TILE


def top_surface(vertices):
    # Rasterize the highest visible material. A slight footprint filter keeps
    # one thin upturned edge from becoming a step for the whole formation.
    surface=np.zeros((209,257),'f')
    pts=vertices.reshape(-1,3,3)
    coords=np.rint((pts[:,:,[0,2]]+[6.,5.])*[256/12,208/10]).astype('i')
    y=pts[:,:,1].mean(axis=1)
    for k in np.argsort(y):
        if y[k]>0: cv2.fillConvexPoly(surface,coords[k],float(y[k]))
    loc=coords.reshape(-1,2)
    np.maximum.at(surface,(loc[:,1].clip(0,208),loc[:,0].clip(0,256)),vertices[:,1])
    return surface


def assemble(name):
    cfg=json.loads((STAGE/(name+'.json')).read_text())
    poses=json.loads((STAGE/(name+'.rest')).read_text())
    rng=np.random.default_rng(231831+MODELS.index(name))
    rows=[]
    def add(points,normals,uv,material,color,center,timing):
        pts=points.reshape(-1,3)
        n=len(pts)
        normals=np.repeat(normals,3,axis=0)
        marks=np.broadcast_to([material,23.],(n,2))
        finish=np.broadcast_to(color,(n,3))
        if center is None:
            # The fractured ground bed conforms to every new rut.
            anchor=pts[:,[0,2]]
        else:
            anchor=np.broadcast_to(center[[0,2]],(n,2))
        origin=np.column_stack([anchor,np.broadcast_to(timing,(n,2))])
        rows.append(np.column_stack([pts,normals,uv.reshape(-1,2),marks,finish,np.zeros(n),origin]))

    bank=np.asarray(cfg['bed'])[np.asarray(cfg['faces'])]
    normal=np.cross(bank[:,2]-bank[:,0],bank[:,1]-bank[:,0])
    normal/=np.linalg.norm(normal,axis=1,keepdims=True)
    assert np.min(normal[:,1])>0.
    add(bank,normal,bank[:,:,[0,2]]*.636,SOIL,[.62,.604,.59],None,[.024,0.])
    count=0
    for item,rest in zip(cfg['objects'],poses):
        if rest is None: continue
        pos=np.array(rest[:3])
        local=np.array(item['shape'])
        rot=Rotation.from_quat(rest[3:]).as_matrix()
        hull=ConvexHull(local)
        n=hull.equations[:,:3]
        pts=local[hull.simplices]
        flip=np.sum(n*np.cross(pts[:,1]-pts[:,0],pts[:,2]-pts[:,0]),axis=1)>0
        pts[flip]=pts[flip,::-1]
        layer=int(item['layer'])
        y=np.argmax(abs(n),axis=1)
        u=np.where((y==0)[:,None],pts[:,:,2],pts[:,:,0])
        v=np.where((y==1)[:,None],pts[:,:,2],-pts[:,:,1])
        uv=np.stack([u,v],axis=2)/[1.49,1.36]+rng.random(2)
        tint=np.broadcast_to(np.array(item['tint']),(len(pts),3,3)).copy()
        tint*=.765+.214*np.clip(.5+(n@rot.T)[:,1,None,None],0.,1.)
        if layer in [TIMBER,STEEL]:
            ends=np.abs(pts[:,:,0])>.7*max(abs(local[:,0]))
            tint[ends]*=rng.uniform(.55,.85)
        elif layer==CEMENT:
            tint+=.071
        # Let the big slabs bridge a small patch of uneven ground, while
        # pebbles follow the exact elevation at the rigid body's center.
        damping=.79 if item['kind'] in ['slab','beam','panel'] else .92
        delay=.034+min(.39,pos[1]*.25)+rng.random()*.157
        add(pts@rot.T+pos,n@rot.T,uv,layer,tint.reshape(-1,3),pos,[delay,damping])
        count+=1
    values=np.vstack(rows)
    surface=top_surface(values[:,:3])
    grade=gaussian_filter(maximum_filter(surface,3),2.27)[::4,::4]
    pos=values[:,:3]
    # Estimate self-shadow where debris overhangs other pieces. Store in the
    # paint so the player can still use a single indexed draw and one shader.
    hood=gaussian_filter(maximum_filter(surface,7),1.94)
    points=[(pos[:,2]+5.)*(208/10.),(pos[:,0]+6.)*(256/12.)]
    above=map_coordinates(hood,points,order=1,mode='nearest')-pos[:,1]
    values[:,10:13]*=(.984-.443*np.clip(above/.362,0.,1.))[:,None]
    values[:,10:13]=np.clip(values[:,10:13],.053,1.)
    assert np.isfinite(grade).all() and np.isfinite(values).all()
    assert grade.shape==(53,65) and grade.min()>=0 and grade.max()<2.46
    if cfg['partial']: assert np.max(pos[:,2])<.44
    indices=np.arange(len(values),dtype='<i4')
    with (STAGE/(name+'.mesh')).open('wb') as f:
        f.write(pack('<III',len(values),len(indices),count))
        for a,b in [(0,3),(3,6),(6,8),(8,10),(10,14),(14,18)]: f.write(values[:,a:b].astype('<f4').tobytes())
        f.write(indices.tobytes())
        f.write(grade.astype('<f4').tobytes())
    print(name,'pieces',count,'points',len(values),'highest step',round(grade.max(),2),'mean',round(grade.mean(),2))
