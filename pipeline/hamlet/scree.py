"""[FICTIONAL] Compact the settled poses into a single surface per collapsed site."""
from struct import pack
import json
import cv2
import numpy as np
from scipy.ndimage import gaussian_filter,maximum_filter,map_coordinates
from scipy.spatial import ConvexHull
from scipy.spatial.transform import Rotation
from scrap_material import Detail
from settle import STAGE,BRICK,PLASTER,SLATE,TIN,CEMENT,STEEL,TIMBER,SOIL,TAR,TILE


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


def chippings(add,bank,cfg,surface):
    # [FICTIONAL] Cluster fine fragments directly on the surviving
    # sloped bed around the deposited material. Follow local height
    # edits with the bank. Never add a raised support for a small chip.
    rng=np.random.default_rng(cfg['seed']+47)
    center=bank.mean(axis=1)
    exposed=map_coordinates(surface,[(center[:,2]+5.)*20.8,(center[:,0]+6.)*256/12.],order=1)
    source=bank[(center[:,1]>-.005)&(exposed-center[:,1]<.14)]
    if not len(source): return
    n=59 if cfg['partial'] else 98
    groups=source[rng.integers(len(source),size=n)]
    anchor=groups.repeat(rng.integers(3,9,n),axis=0)
    count=len(anchor)
    p=(anchor*rng.dirichlet([1.,1.,1.],count)[:,:,None]).sum(axis=1)
    # Each asymmetrical triangular chip is let slightly into the bed.
    scale=.011+.068*rng.random(count)**1.94
    yaw=rng.random((count,1))*np.pi*2.
    theta=yaw+np.arange(4)*(np.pi*.5)+rng.uniform(-.29,.29,(count,4))
    v=np.stack([np.cos(theta),rng.uniform(-.53,.08,theta.shape),np.sin(theta)],axis=2)
    apex=rng.uniform([-.51,.45,-.36],[.51,1.16,.38],(count,1,3))
    v=np.concatenate([v,apex],axis=1)*scale[:,None,None]
    v+=p[:,None,:]
    f=np.array([[0,1,4],[1,2,4],[2,3,4],[3,0,4],[0,3,2],[0,2,1]])
    pts=v[:,f].reshape(-1,3,3)
    norm=np.cross(pts[:,2]-pts[:,0],pts[:,1]-pts[:,0])
    norm/=np.maximum(np.linalg.norm(norm,axis=1,keepdims=True),.0000001)
    colors=np.array([[.628,.572,.494],[.803,.736,.607],[.492,.469,.441],[.831,.484,.311],[.918,.871,.795]])
    tint=colors[rng.choice(len(colors),count,p=[.31,.21,.186,.108,.186])]
    tint*=rng.uniform(.79,1.,(count,1))
    add(pts,norm,pts[:,:,[0,2]]*2.91,CEMENT,np.repeat(tint,len(f)*3,axis=0),None,[.057,0.],24)


def assemble(name):
    cfg=json.loads((STAGE/(name+'.json')).read_text())
    poses=json.loads((STAGE/(name+'.rest')).read_text())
    rng=np.random.default_rng(231831+cfg['seed'])
    props=Detail(np.random.default_rng(cfg['seed']+391),cfg['partial'])
    details=[]
    rows=[]
    def add(points,normals,uv,material,color,center,timing,kind=23):
        pts=points.reshape(-1,3)
        n=len(pts)
        normals=np.repeat(normals,3,axis=0)
        marks=np.broadcast_to([material,kind],(n,2))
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
    soil=[.692,.687,.682]
    if cfg['key'] in ('sand','adobe','plaza'): soil=[.739,.631,.488]
    if cfg['skin']==TIMBER: soil=[.615,.569,.498]
    add(bank,normal,bank[:,:,[0,2]]*.491,SOIL,soil,None,[.024,0.],31)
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
        kind=item['kind']
        shader=23
        if kind=='brick' and layer==BRICK:
            # One actual loose brick has clay faces, no miniature walls
            # or mortar courses drawn on it. Retain courses on big slabs.
            layer=CEMENT
            shader=25
        elif layer==TIMBER: shader=26
        elif layer in (STEEL,TIN): shader=28
        elif layer==PLASTER: shader=30
        elif layer==CEMENT: shader=24
        y=np.argmax(abs(n),axis=1)
        u=np.where((y==0)[:,None],pts[:,:,2],pts[:,:,0])
        v=np.where((y==1)[:,None],pts[:,:,2],-pts[:,:,1])
        uv=np.stack([u,v],axis=2)/[1.49,1.36]+rng.random(2)
        tint=np.broadcast_to(np.array(item['tint']),(len(pts),3,3)).copy()
        tint*=.765+.214*np.clip(.5+(n@rot.T)[:,1,None,None],0.,1.)
        if layer in [TIMBER,STEEL]:
            ends=np.abs(pts[:,:,0])>.7*max(abs(local[:,0]))
            tint[ends]*=rng.uniform(.55,.85)
        elif layer==CEMENT and shader!=25:
            tint+=.039
        if kind=='panel' and layer==TILE:
            tint[:]=[.868,.683,.574]
        # Let the big slabs bridge a small patch of uneven ground, while
        # pebbles follow the exact elevation at the rigid body's center.
        damping=.79 if item['kind'] in ['slab','beam','panel'] else .92
        delay=.034+min(.39,pos[1]*.25)+rng.random()*.157
        features=props.build(item,local,pos,rot,[delay,damping])
        if props.replaced:
            # Include a torn sheet or both faces and the exposed core
            # of a broken panel in the height map in place of its box.
            parts=1 if layer==TIN else 2
            for entry in features[:parts]: add(*entry)
            features=features[parts:]
        else:
            add(pts@rot.T+pos,n@rot.T,uv,layer,tint.reshape(-1,3),pos,[delay,damping],shader)
        details.extend(features)
        count+=1
    # The narrow bent rods and wood fibres share their parent contact.
    # Walking heights follow the pieces that actually took part in the bake.
    surface=top_surface(np.vstack(rows)[:,:3])
    chippings(add,bank,cfg,surface)
    for entry in details: add(*entry)
    values=np.vstack(rows)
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
    assert grade.shape==(53,65) and grade.min()>=0 and .32<grade.max()<2.46,(name,grade.max())
    if cfg['partial']: assert np.max(pos[:,2])<.44,(name,pos[:,2].max())
    indices=np.arange(len(values),dtype='<i4')
    with (STAGE/(name+'.mesh')).open('wb') as f:
        f.write(pack('<III',len(values),len(indices),count))
        for a,b in [(0,3),(3,6),(6,8),(8,10),(10,14),(14,18)]: f.write(values[:,a:b].astype('<f4').tobytes())
        f.write(indices.tobytes())
        f.write(grade.astype('<f4').tobytes())
    print(name,'pieces',count,'points',len(values),'highest step',round(grade.max(),2),'mean',round(grade.mean(),2))
