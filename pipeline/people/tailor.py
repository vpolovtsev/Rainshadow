"""Blender 4.5 -b -t 3 --factory-startup -P tailor.py [-- [workwear] 0 1 2 3]."""
# [FICTIONAL] Fabric fit and deformation follow the game rig.
import sys
from pathlib import Path
from math import sin, cos, pi, sqrt
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0, str(Path(__file__).parent))
from rig import BIND, PARENT, OUT, WORK, point, smooth
from panels import head_panel, hand_panels
from trimmings import cap, front, rear, sleeve, belt_loops
from drape import collar, overshirt, sleeve_shell
import footwear
import cradle

SOURCE = np.load(WORK/'source.npz')


def raw(i):
    return [SOURCE['arr_'+str(i*3+j)] for j in range(3)]


def coords(vertices):
    p=point(vertices)
    return np.stack([p[...,0],-p[...,2],p[...,1]],axis=-1)


def armature():
    bones=bpy.data.armatures.new('Field')
    rig=bpy.data.objects.new('Field',bones)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for name, pos in BIND.items():
        b=bones.edit_bones.new(name)
        b.head=coords(pos)
        b.tail=b.head+Vector((0,0,.048))
        if PARENT[name]:
            b.parent=bones.edit_bones[PARENT[name]]
    bpy.ops.object.mode_set(mode='OBJECT')
    return rig


def mix(a,b,w):
    if w<=.001: return {a:1.}
    if w>=.999: return {b:1.}
    return {a:1.-w,b:w}


def weights(p):
    x,y,z=p
    side='L' if x>0 else 'R'
    x=abs(x)
    if y<1.077:
        if y>.882:
            return mix(side+'Hip','Hips',smooth((y-.882)/.177)+.35*smooth((.094-x)/.094))
        if y>.315:
            return mix(side+'Knee',side+'Hip',smooth((y-.447)/.207))
        if y<.115 and z>.006:
            return mix(side+'Boot',side+'Toe',smooth((z-.006)/.092))
        return mix(side+'Boot',side+'Knee',smooth((y-.084)/.102))
    if x>.182 and 1.085<y<1.685:
        d=x-.433-.70*(y-1.349)
        if d<-.198:
            return mix('Chest',side+'Arm',smooth((x-.183)/.092))
        if x<.543:
            return mix(side+'Arm',side+'Elbow',smooth((d+.099)/.198))
        return mix(side+'Elbow',side+'Hand',smooth((x-.566)/.089))
    if y>1.66: return mix('Neck','Head',smooth((y-1.668)/.103))
    if y>1.48: return mix('Chest','Neck',smooth((y-1.536)/.167)*smooth((.19-x)/.11))
    if y>1.166: return mix('Belt','Chest',smooth((y-1.166)/.22))
    return mix('Hips','Belt',smooth((y-1.078)/.09))


def band(mat,u,v):
    if mat==-3:
        return ((1030+338*v)/2048,(1743+295*u)/2048)
    if mat<0:
        return ((1032+355*(-1-mat)+333*v)/2048,(1745+292*u)/2048)
    return ((1730+mat*40+34*u)/2048,(1036+990*v)/2048)


class Cut:
    def __init__(self):
        self.v=[]; self.t=[]; self.f=[]; self.w=[]; self.c=[]
        self.face=None
        self.domes=None
        self.crop=None
        self.gloves=None
        self.joiner=False

    def add(self,v,t,f,group=None,dye=1.):
        offset=len(self.v)
        self.v.extend(v); self.t.extend(t)
        self.f.extend((np.asarray(f)+offset).tolist())
        self.w.extend([({group:1.} if isinstance(group,str) else group) if group else weights(p) for p in v])
        self.c.extend([dye]*len(v))

    def loft(self,rings,group,mat,dye=1.,cap=True,run=None,sections=None,cut=None):
        # Closed cross sections; build winding from the centre of the first ring.
        rings=np.asarray(rings); h,w=rings.shape[:2]
        a,b,c=rings[0,0],rings[0,1],rings[1,0]
        if np.dot(np.cross(b-a,c-a),a-rings[0].mean(0)) < 0:
            rings=rings[:,::-1]
        v=np.concatenate((rings,rings[:,:1]),axis=1).reshape((-1,3))
        f=[];uv=[]
        for j in range(h):
            for i in range(w+1):
                if run is None:
                    uv.append(band(mat,cut[j] if cut is not None else j/(h-1),i/w))
                else:
                    # Across the webbing, not along it. The stitch pitch follows
                    # physical length rather than the number of control points.
                    uv.append(band(mat,(1,1,0,0,1)[i],run[j]))
                if j+1<h and i<w:
                    k=i+j*(w+1)
                    f.extend([(k,k+1,k+w+2),(k,k+w+2,k+w+1)])
        if cap:
            end=(h-1)*(w+1)
            for i in range(1,w-1):
                f.extend([(0,i+1,i),(end,end+i,end+i+1)])
        self.add(v,uv,f,group,dye)
        if sections is not None:
            self.w[-len(v):]=[section for section in sections for _ in range(w+1)]

    def pouch(self,center,extent,group,mat=1,angle=0.,tilt=0.,dye=1.):
        # Soft corners, an asymmetric belly and a tightly turned top hem.
        rings=[]
        for y,scale in [(-1,.80),(-.85,.98),(-.34,1.02),(.55,1.),(.91,.975),(1,.81)]:
            r=[]
            for i in range(16):
                def shape(u): return np.sign(u)*abs(u)**.38
                a=2*pi*i/16
                x=shape(cos(a))*extent[0]*scale
                z=shape(sin(a))*extent[2]*(scale+.038*sin(3*a+y))
                b=(y+.025*sin(2*a+y*3))*extent[1]
                x,b=x*cos(tilt)-b*sin(tilt),x*sin(tilt)+b*cos(tilt)
                r.append(np.array(center)+[x*cos(angle)+z*sin(angle),b,z*cos(angle)-x*sin(angle)])
            rings.append(r)
        self.loft(rings,group,mat,dye)

    def tape(self,path,width,group,mat=2,dye=1.,axis=(1,0,0)):
        path=np.asarray(path,dtype=float)
        rings=[]
        for i,pt in enumerate(path):
            tangent=path[min(i+1,len(path)-1)]-path[max(i-1,0)]
            tangent/=np.linalg.norm(tangent)
            normal=np.cross(axis,tangent)
            normal/=np.linalg.norm(normal)
            side=np.cross(tangent,normal)*width*.5
            normal*=min(.0022,width*.14)
            rings.append([pt+normal+side,pt-normal+side,pt-normal-side,pt+normal-side])
        lengths=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))]
        self.loft(rings,group,mat,dye,run=lengths/max(.94,lengths[-1]))

    def finish(self,name,rig):
        vertices=coords(self.v)
        m=bpy.data.meshes.new(name)
        m.from_pydata(vertices.tolist(),[],self.f)
        m.update()
        m.uv_layers.new(name='Cut')
        loops=np.asarray(self.f).ravel()
        t=np.asarray(self.t,dtype='f'); t[:,1]=1.-t[:,1]
        if self.face is not None:
            # UV2 distinguishes skin from cloth. Match the first UV set here
            # so generated tangents also follow the paint and relief projection.
            ids_head,xy,weight=self.face
            uv2=m.uv_layers.new(name='Portrait',do_init=False)
            t2=np.zeros((len(self.v),2),dtype='f')
            # [FICTIONAL] Keep the original height above each sole on
            # non-face vertices. The side and wet hem now travel with the
            # fabric through the swing, instead of following ground height.
            leg=np.where(np.asarray(self.v)[:,0]>0,1.,-1.)
            t2[:,1]=.5+leg*(.041+.55*np.clip(vertices[:,2],0.,.77))
            t2[ids_head]=xy
            t2[:,1]=1.-t2[:,1]
            t[ids_head]=t2[ids_head]
            # [FICTIONAL] The two disjoint domes have continuous skin UV2
            # and the same tangent projection one tile across in UV0.
            if self.domes is not None: t[self.domes,0]+=1.
            uv2.data.foreach_set('uv',t2[loops].ravel())
            # [FICTIONAL] An extra pair of UV channels enters Godot as
            # CUSTOM0. Keep real lengths across uneven pattern islands and
            # a second, open-hand projection under every curled fingertip.
            pattern=np.empty((len(vertices),4),dtype='f')
            pattern[:,:3]=point(self.v)
            pattern[:,3]=3.
            ids,flat=self.gloves
            pattern[ids,:3]=flat
            pattern[ids,3]=5.
            pattern[:,1::2]=1.-pattern[:,1::2]
            for name_uv,start in [('Warp',0),('Weft',2)]:
                layer=m.uv_layers.new(name=name_uv,do_init=False)
                layer.data.foreach_set('uv',pattern[loops,start:start+2].ravel())
            m.uv_layers.active_index=0
        m.uv_layers['Cut'].data.foreach_set('uv',t[loops].ravel())
        m.polygons.foreach_set('use_smooth',np.ones(len(self.f),dtype=bool))
        # Smooth across the imported UV splits without welding garment edges.
        unique,ids=np.unique(vertices.round(5),axis=0,return_inverse=True)
        ids=ids.reshape(-1)
        vi=ids[np.array(self.f)]
        tris=unique[vi]
        normals=np.zeros_like(unique)
        vec=np.cross(tris[:,1]-tris[:,0],tris[:,2]-tris[:,0])
        for i in range(3): np.add.at(normals,vi[:,i],vec)
        normals/=np.maximum(1e-12,np.linalg.norm(normals,axis=1,keepdims=True))
        m.normals_split_custom_set_from_vertices(normals[ids].tolist())
        # Short-range cosine-weighted occlusion under the brim and load. No
        # baked directional light: sunlight can come from either side at runtime.
        bvh=BVHTree.FromPolygons(unique.tolist(),vi.tolist(),all_triangles=True)
        dirs=[]
        for i in range(28):
            y=(i+.5)/14.-1.; r=sqrt(1.-y*y)
            dirs.append(Vector((r*cos(2.4*i),r*sin(2.4*i),y)))
        ao=[]
        for p,n in zip(unique.tolist(),normals.tolist()):
            n=Vector(n); start=Vector(p)+n*.0015
            shade=0.
            for d in dirs:
                cosine=d.dot(n)
                if cosine<.08: continue
                dist=bvh.ray_cast(start,d,.123)[3]
                if dist is not None: shade+=cosine*(1.-dist/.123)
            ao.append(max(.19,1.-.10*shade))
        color=m.color_attributes.new(name='Occlusion',type='FLOAT_COLOR',domain='POINT')
        rgb=np.full((len(self.v),4),1.,dtype='f');rgb[:,:3]=(np.asarray(ao)[ids]*np.asarray(self.c))[:,None]
        if self.face is not None:
            rgb[ids_head,3]=weight
            # Bounce from the cheek keeps the recesses warm and the sclera
            # legible. Don't bake the dark occlusion under the mobile lash twice.
            p=(xy-[.5,77./256.])*256.
            orbit=np.exp(-((np.abs(p[:,0])-35.)/16.)**2-(p[:,1]/7.)**2)
            bounce=np.array([.29,.21,.18])+orbit[:,None]*[.28,.31,.33]
            rgb[ids_head,:3]+=bounce*(1.-rgb[ids_head,:3])
            if self.crop is not None: rgb[ids_head,:3]*=self.crop
        color.data.foreach_set('color',rgb.ravel())
        ob=bpy.data.objects.new(name,m)
        bpy.context.collection.objects.link(ob)
        ob.parent=rig
        if self.joiner:
            bench_pose(ob,vertices,self.gloves)
        vg={k:ob.vertex_groups.new(name=k) for k in BIND}
        for i,ws in enumerate(self.w):
            for k,w in ws.items(): vg[k].add([i],w,'REPLACE')
        ob.modifiers.new(name='Field',type='ARMATURE').object=rig
        print(name,'vertices',len(vertices),'triangles',len(self.f))


def close_fingers(q,flat):
    # The grip stays oval as the last two joints close towards the palm.
    # Fit each finger pad independently. Preserve the base of the thumb.
    fan,along,pad=flat.T
    x,y,z=q.T
    radius=np.hypot(x,z)
    angle=np.arctan2(z,x)
    close=smooth((along-69.)/69.)*(1.-smooth((fan-54.)/14.))
    fold=smooth((along-77.)/57.)
    tip=np.maximum(0.,along-94.)
    theta=angle-fold*(tip*.00846-.0042*fan)*(1.-smooth((fan-54.)/14.))
    support=1./np.hypot(np.cos(theta)/17.,np.sin(theta)/20.)
    # Use the inner leather surface as the contact, reserving the full
    # thickness of the glove for the back. Ease through the knuckle.
    lining=np.interp(fan,[-85.,-64.,-39.,-18.,0.,25.,45.,60.],[14.,15.,8.,5.,9.,8.,12.,12.])
    height=lining-pad
    extra=1.39+np.maximum(.0,height)*.9
    target=support+extra
    fit=radius+(target-radius)*close
    y2=y+close*(.642*fan+5.-y)*.51
    return np.stack([np.cos(theta)*fit,y2,np.sin(theta)*fit],1)


def bench_pose(ob,coords_local,gloves):
    # [FICTIONAL] One local pose for the right hand of the joiner. Pair
    # these two transforms with Joinery.PALMS[3] and Joinery.FRAMES[3].
    from mathutils import Quaternion
    ids,flat=gloves
    keep=coords_local[ids,0]>0.
    right=ids[keep]
    wrist=point(BIND['RHand'])
    grip=np.array([24.804,-47.773,68.867])
    turn=Quaternion((.680246,.629265,.365190,-.089039))
    axes=np.array(turn.normalized().to_matrix())
    source=coords_local[right][:,[0,2,1]]*[1.,1.,-1.]
    around=(source-wrist)@axes.T*1000.+grip
    folded=close_fingers(around,flat[keep]*1000.)
    target=(folded-grip)@axes*.001+wrist
    new=coords_local.copy()
    new[right]=target[:,[0,2,1]]*[1.,-1.,1.]
    ob.shape_key_add(name='Basis',from_mix=False)
    key=ob.shape_key_add(name='BenchGrip',from_mix=False)
    key.data.foreach_set('co',new.astype('f').ravel())
    key.value=0.

    # [FICTIONAL] Both hands fold around the board on pickup. Blend this
    # pose separately so the empty hands can relax for the return trip.
    new=coords_local.copy()
    for k in range(2):
        include=keep if k else ~keep
        glove=ids[include]
        wrist=point(BIND[['LHand','RHand'][k]])
        grip=np.asarray(cradle.WRISTS[k])
        q=cradle.TURNS[k]
        axes=np.asarray(Quaternion((q[3],*q[:3])).normalized().to_matrix())
        source=coords_local[glove][:,[0,2,1]]*[1.,1.,-1.]
        local=(source-wrist)@axes.T*1000.+grip
        held=cradle.cradle(local,flat[include]*1000.,grip,2*k-1)
        target=(held-grip)@axes*.001+wrist
        new[glove]=target[:,[0,2,1]]*[1.,-1.,1.]
    key=ob.shape_key_add(name='TimberGrip',from_mix=False)
    key.data.foreach_set('co',new.astype('f').ravel())
    key.value=0.


def round_gloves(v,t,faces,head,gloves,flat):
    # [FICTIONAL] Round the silhouette between measured contact points.
    # Keep every original vertex, splitting just the glove triangles.
    # Smooth normals across UV seams while calculating curved edge midpoints.
    mask=np.zeros(len(v),bool)
    mask[gloves]=True
    cut=mask[faces].all(1)
    tris=faces[cut]
    _,index=np.unique(v.round(5),axis=0,return_inverse=True)
    index=index.reshape(-1)
    ids=index[tris]
    a,b,c=v[tris].transpose(1,0,2)
    normals=np.zeros_like(v)
    n=np.cross(b-a,c-a)
    n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
    for k in ids.T: np.add.at(normals,k,n)
    normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-9)
    edges=np.stack([tris,np.roll(tris,-1,1)],axis=2).reshape(-1,2)
    unique,mid=np.unique(np.sort(edges,axis=1),axis=0,return_inverse=True)
    l,r=unique.T
    na,nb=normals[index[l]],normals[index[r]]
    edge=v[r]-v[l]
    bias=.125*((edge*nb).sum(1,keepdims=True)*nb-(edge*na).sum(1,keepdims=True)*na)
    bias/=np.maximum(1.,np.linalg.norm(bias,axis=1,keepdims=True)/.00066)
    verts=(v[l]+v[r])*.5+bias
    m,n,o=mid.reshape(-1,3).T+len(v)
    a,b,c=tris.T
    chain=np.concatenate([faces[~cut],np.stack([a,m,o],1),np.stack([b,n,m],1),
                          np.stack([c,o,n],1),np.stack([m,n,o],1)])
    lookup=np.cumsum(mask)-1
    glove_mid=(flat[lookup[l]]+flat[lookup[r]])*.5
    skin=(np.r_[gloves,np.arange(len(v),len(v)+len(verts))],np.vstack((flat,glove_mid)))
    return np.vstack([v,verts]),np.vstack([t,(t[l]+t[r])*.5]),chain,np.r_[head,np.zeros(len(verts),bool)],skin


def glove_cut(v,mask,faces):
    # Both hands share a pattern. Measure in the plane of the extended
    # fingers before the sculpt curls them around the working grip.
    assert not (mask[faces].any(1) & ~mask[faces].all(1)).any()
    p=v[mask].copy()
    p[:,0]=np.abs(p[:,0])
    p-=BIND['LHand']
    length=np.array([.8033,-.4642,.3731])
    across=np.array([-.4213,0.,.9069])
    depth=np.cross(length,across)
    return p@np.stack([across*.88-depth*.48,length,across*.48+depth*.88],1)


def corneas(v,t,f,head,hands):
    # The inherited full spheres hide thousands of vertices inside the head.
    # Retain the lid topology, replace only the two disjoint ocular shells by
    # inset domes extending past the canthi. Projection stays continuous across
    # the entire orbit, including when the moving lid covers the iris.
    x,y,z=v.T
    eye=head&(np.abs(x+.003)<.054)&(y>1.85)&(y<1.888)&(z>.068)
    while True:
        partial=eye[f].any(1)&~eye[f].all(1)
        if not partial.any(): break
        eye[f[partial]]=False
    gloves=np.flatnonzero(hands[~eye])
    faces=[(np.cumsum(~eye)-1)[f[~eye[f[:,0]]]]]
    v=v[~eye]; t=t[~eye]; head=head[~eye]
    count=24
    angles=np.arange(count)*2.*pi/count
    start=len(v)
    for side in (-1,1):
        center=np.array([side*.0356-.003,1.8672+side*.0004,.08655])
        dome=[[0.,0.,.016]]
        tri=[]
        for j in range(7):
            arc=(j+1)*.194
            k=len(dome)
            for i,a in enumerate(angles):
                dome.append([.016*sin(arc)*cos(a),.016*sin(arc)*sin(a),.016*cos(arc)])
                p=k+i; q=k+(i+1)%count
                if j:
                    tri.extend([(p-count,p,q),(p-count,q,q-count)])
                else:
                    tri.append((0,p,q))
        faces.append(np.asarray(tri)+len(v))
        v=np.vstack((v,center+dome))
        t=np.vstack((t,np.zeros((len(dome),2))))
        head=np.r_[head,np.ones(len(dome),bool)]
    return v,t,np.vstack(faces),head,slice(start,len(v)),gloves


def reshape(v,n):
    x,y,z=v.T; side=np.sign(x); a=np.abs(x)
    throat=smooth((1.785-y)/.076)*smooth((y-1.618)/.046)*smooth((.136-a)/.04)
    x*=1.+.15*throat
    z+=.012*throat
    # Curl around the metacarpal axis, close the thumb separately. Keep the
    # knuckles full: moving just the tips toward the wrist flattens the glove.
    glove=a>.594
    wrist=BIND['LHand']
    tangent=np.array([.8033,-.4642,.3731])
    across=np.array([-.4213,0,.9069])
    inside=np.cross(tangent,across)
    hand=v[glove].copy()
    hand[:,0]=np.abs(hand[:,0])
    length=(hand-wrist)@tangent
    width=(hand-wrist)@across
    depth=(hand-wrist)@inside
    # The fingers fan out on a slant across the back of this glove. Bend in
    # that plane, transporting both sides of each finger around its own arc;
    # just pulling the tips in collapses their thickness into hooked points.
    fan=.88*width-.48*depth
    pad=.48*width+.88*depth
    thumb=smooth((fan-.036)/.022)*smooth((.144-length)/.042)
    # Individual curled fingers project different distances from the palm.
    digit=smooth((length-.105)/.023)
    bend=np.maximum(length-.081-.095*fan+.004*side[glove],0.)*(1.-thumb)
    radius=.052+.134*fan+.004*np.sin(95.*fan+side[glove]+n)
    arc=bend/radius
    mid=-.009+.007*smooth((length-.128)/.071)
    l=length-bend+(radius+mid-pad)*np.sin(arc)
    pad=mid+radius-(radius+mid-pad)*np.cos(arc)
    fan*=1.-.17*smooth((length-.072)/.112)
    fan-=thumb*.023
    pad+=thumb*.017+digit*.003*np.sin(92.*fan+n)
    hand=wrist+np.outer(l,tangent)+np.outer(.88*fan+.48*pad,across)+np.outer(.88*pad-.48*fan,inside)
    hand[:,0]*=side[glove]
    v[glove]=hand
    # Cinch both halves into the same curved waist seam. The wider corner
    # of the trousers otherwise cuts through the lower edge of the webbing.
    waist=(y>.972)&(y<1.103)
    radius=np.hypot(x[waist]/.219,(z[waist]+.013)/.186)
    fit=smooth((y[waist]-.972)/.04)*smooth((1.103-y[waist])/.035)
    scale=1.+fit*(.948/radius-1.)
    x[waist]*=scale
    z[waist]=-.013+(z[waist]+.013)*scale
    # Cloth hangs away from the shin, bunches over the boot and knee. Retain
    # the original full crotch mesh so all three neighbouring bones share it.
    leg=(y>.1)&(y<.87)
    t=y[leg]; s=side[leg]
    axis=np.interp(t,[.12,.52,.9],[.179,.16,.122])*s
    cz=np.interp(t,[.12,.32,.56,.91],[-.114,-.103,-.043,-.026])
    theta=np.arctan2(z[leg]-cz,x[leg]-axis)
    # Gravity pulls a long bias off the pocket. The shorter crushes sit at
    # the inside knee and above the boot, leaving the straighter thigh quiet.
    pinch=np.exp(-((t-.516)/.11)**2)*(.69-.31*np.sin(theta))
    pinch+=np.exp(-((t-.274)/.097)**2)
    bias=t+.018*np.cos(theta)*s+.011*np.sin(2.*theta+19.*t+n)
    folds=np.sin(bias*93.+s)+.57*np.sin(bias*157.-theta*3+n)
    cuff=smooth((t-.114)/.056)*smooth((.856-t)/.24)
    k=1.+cuff*(.077+(.019+.071*pinch)*folds+.066*np.sin(t*26.+theta))
    x[leg]=axis+(x[leg]-axis)*k;z[leg]=cz+(z[leg]-cz)*k
    jaw=smooth((1.86-y)/.09)*smooth((y-1.69)/.061)*(a<.111)
    x*=1.+jaw*[-.04,.025,.062,-.011][n]
    z+=jaw*[.004,-.004,.001,.009][n]
    # Lift the downturned corners of the fixed sculpt into a neutral resting
    # mouth. Use the same field on both lips and the recessed inner surfaces.
    lip=np.abs(x+.003)
    lift=smooth((lip-.005)/.022)*smooth((.053-lip)/.023)
    lift*=np.exp(-((y-1.786)/.021)**2)*smooth((z-.047)/.034)
    y+=lift*(.0041+.0008*np.tanh((x+.003)/.015))
    z-=smooth((.051-lip)/.03)*np.exp(-((y-1.792)/.021)**2)*smooth((z-.077)/.028)*.004
    # Slightly hollow the wide lower cheek into the masseter and bring
    # forward the malar pad, rather than a single flat plane from eye to jaw.
    front=smooth((z-.035)/.047)
    z+=front*(.003*np.exp(-((lip-.046)/.024)**2-((y-1.839)/.018)**2)
             -.004*np.exp(-((lip-.053)/.018)**2-((y-1.801)/.029)**2))


def seat(v,n):
    # [FICTIONAL] Roll the lower edge of the chin cup under the jaw.
    # Each fit follows the base sculpt, leaving room for the atlas relief
    # and the small breathing motion of the lower lip and chin.
    x,y,z=v.T
    center=smooth((.063-np.abs(x+.003))/.034)
    trim=smooth((1.779-y)/.021)*smooth((z-.032)/.034)
    under=smooth((1.750-y)/.012)
    tip=smooth((1.764-y)/.019)
    profile=[.004,-.004,.001,.009][n]
    z+=center*trim*(.001+profile+.0042*tip-.0016*under)
    y-=trim*under*(.0053+.0059*center)
    x*=1.+trim*(.018+.017*tip+.019*under)


def jacket(n, workwear=False):
    c=Cut()
    c.joiner=workwear
    for i,cell in [(3,(0,1)),(0,(0,0)),(2,(1,0))]:
        # [FICTIONAL] The worksite wardrobe has its own crown, straps and
        # vest. Leave the cap and load-bearing canvas on the field cut.
        if workwear and i!=3: continue
        v,t,f=raw(i);v[:,1]+=1.874
        group=None
        if i==3:
            head=head_panel(v,f)
            hands=hand_panels(v,t)
            flat=glove_cut(v,hands,f)
            v,t,f,head,c.domes,gloves=corneas(v,t,f,head,hands)
            assert not c.v  # The face and lids are the first panel.
            reshape(v,n)
            v,t,f,head,c.gloves=round_gloves(v,t,f,head,gloves,flat)
            footwear.tuck(v)
            x,y,z=v[head].T
            xy=np.column_stack((.5+(x+.003)/.256,(1.944-y)/.256))
            fade=smooth((z-.005)/.049)*smooth((y-1.699)/.032)*smooth((1.946-y)/.036)
            c.face=np.flatnonzero(head),xy,fade
            if workwear:
                # A close crop above the nape visible under the shallow
                # suspension band. Leave the ears and face UVs untouched.
                hairline=1.746+[.006,-.004,.012,.021][n]+.038*smooth((z+.094)/.077)
                hairline+=.042*smooth((z+.021)/.041)+.005*np.sin(101.*x+41.*z)
                ear=smooth((np.abs(x+.004)-.076)/.012)*smooth((1.907-y)/.025)
                coverage=smooth((y-hairline)/.044)*smooth((.062-z)/.053)*(1.-ear)
                tone=np.array([[.18,.21,.216],[.092,.121,.137],[.29,.259,.195],[.132,.166,.192]])[n]
                c.crop=1.-coverage[:,None]*(1.-tone)
        if i==0:
            group='Head'
            v[:,0]*=[1.,1.042,1.026,.99][n]
            v[:,1]+=smooth((v[:,1]-1.892)/.1)*[0,.018,.011,.003][n]
            brim=smooth((v[:,1]-1.848)/.043)
            v[:,1]+=brim*(.006+v[:,2]*.054)
            v[:,2]-=brim*.004
            chin=smooth((1.8-v[:,1])/.035)*smooth((v[:,2]-.035)/.055)
            v[:,2]+=.005*chin
            v[:,0]*=1.+.044*chin
            seat(v,n)
            cap(c,v,f,n)
        if i==2:
            group='Chest'
            # Draw in the heavy front canvas to make room for separate flaps.
            v[:,2]*=.91-.094*smooth((v[:,2]-.193)/.056)
        c.add(v,(np.clip(t,.002,.998)+cell)*.5,f,group)
    collar(c,n, workwear)
    overshirt(c,n)
    # Raised tapes sit on the vest. Ragged edges, asymmetry and uneven dye
    # matter when reading the five people from above and behind.
    for side,s in [('L',1),('R',-1)]:
        if not workwear: shoulder_tape(c,s)
        c.pouch((s*.224,.787,-.016),(.036,.102,.078),side+'Hip',-1,tilt=-s*.084)
        c.pouch((s*.248,.851,-.012),(.024,.028,.082),side+'Hip',1,tilt=-s*.124)
        c.tape([(s*.266,.87,-.068),(s*.276,.86,-.006),(s*.269,.851,.056)],.021,side+'Hip',5,axis=(0,1,0))
        c.tape([(s*.271,.844,.027),(s*.268,.803,.026),(s*.263,.773,.034)],.019,side+'Hip',2,axis=(0,0,1))
        if workwear: sleeve_shell(c,side,s,n)
        else: sleeve(c,n,side,s)
        footwear.fit(c,s)
        if (s>0)==(n in (0,3)):
            c.pouch((s*.209,1.077,-.091),(.045,.064,.073),'Belt',1,tilt=-s*.077)
            c.pouch((s*.228,1.108,-.092),(.031,.024,.076),'Belt',5)
            c.tape([(s*.26,1.123,-.088),(s*.262,1.092,-.092),(s*.25,1.04,-.093)],.03,'Belt',0,axis=(0,0,1))
        if n in (1,2):
            # Centre the cap on the deforming crease instead of sticking a
            # rigid pad to the thigh where it juts out on a deep knee bend.
            c.pouch((s*.160,.557,.053),(.070,.085,.024),None,5,angle=s*.10)
            c.pouch((s*.160,.555,.072),(.045,.053,.011),None,3,angle=s*.10)
    if not workwear: front(c,n)
    belt_loops(c)
    return c


def shoulder_tape(c,s):
    c.tape([(s*x,y,z) for x,y,z in [(.13,1.323,-.263),(.14,1.535,-.224),(.14,1.636,-.157),(.147,1.682,-.068),(.144,1.679,.037),(.132,1.646,.094),(.116,1.602,.148),(.115,1.568,.164),(.118,1.519,.177)]],.051,'Chest',1)
    c.pouch((s*.115,1.566,.153),(.029,.03,.015),'Chest',3)
    c.tape([(s*.115,1.588,.166),(s*.115,1.565,.175),(s*.115,1.542,.167)],.034,'Chest',2)


def goggles():
    c=Cut()
    for s in (-1,1):
        # Swept, curved lenses; the lower outside corners taper off the cheek.
        for rim,mat in [(1.,3),(.84,6)]:
            layers=[]
            for dz,k in [(-.006,.88),(-.003,1.),(.003,.99),(.005,.88)]:
                ring=[]
                for a in np.linspace(0,2*pi,17)[:-1]:
                    u=np.sign(cos(a))*abs(cos(a))**.61
                    v=np.sign(sin(a))*abs(sin(a))**.74
                    x=.045+.042*rim*k*u
                    y=1.867+.024*rim*k*v+.004*u
                    z=.127-4.8*x*x+dz+(.004 if mat==6 else 0.)
                    ring.append((s*x,y,z))
                layers.append(ring)
            c.loft(layers,'Head',mat)
        c.tape([(s*.068,1.881,.108),(s*.094,1.876,.071),(s*.093,1.869,.018)],.011,'Head',3,axis=(0,1,0))
    c.pouch((0,1.875,.126),(.013,.006,.005),'Head',3)
    return c


def pack(n,size):
    c=Cut();v,t,f=raw(4)
    w,h,d=[(.39,.48,.211),(.448,.565,.264),(.467,.639,.279)][size]
    origin=1.373+size*.024
    pos=np.stack([v[:,0]*w/8.62,(v[:,2]-.897)*h/9.78+origin,(v[:,1]-1.76)*d/6.03-.22],axis=1)
    c.add(pos,.5+.3437*t,f,'Load',.92)
    for s in [-1,1]:
        c.tape([(s*w*x,origin+y*h,-.22-z*d) for x,y,z in [(.26,-.4,.15),(.23,-.43,.72),(.214,-.34,.875),(.23,-.1,1.006),(.23,.08,.927),(.235,.2,.799),(.23,.39,.795),(.24,.435,.51),(.213,.37,.16)]],.026,'Load',5)
        c.pouch((s*w*.22,origin+.181*h,-.219-d*.817),(.017,.023,.008),'Load',3)
    c.pouch((.016,origin-.042,-.208-d),(.105,.106,.042),'Load',1,dye=.89)
    c.pouch((.016,origin+.024,-.243-d),(.104,.034,.018),'Load',-1)
    c.pouch((.014,origin-.002,-.263-d),(.029,.014,.008),'Load',5)
    rear(c,n,w,h,d,origin,size)
    if size:
        # Sewn sleeping roll and two compression loops, carried across or down.
        vertical=size==2 and n!=3
        def roll(r,steps,mat):
            rings=[]
            for t,scale in steps:
                ring=[]
                for j in range(20):
                    a=j*2*pi/20
                    rad=r*scale*(1.+.04*cos(5*a+t*12))
                    if vertical:
                        p=(w*.49+rad*cos(a),origin+t*1.13,-.339+rad*sin(a))
                    else:
                        p=(t,origin+h*.447+rad*cos(a),-.386+rad*sin(a))
                    ring.append(p)
                rings.append(ring)
            c.loft(rings,'Load',mat)
        roll(.081,[(-.26,.83),(-.25,1.),(-.195,1.04),(-.138,.9),(-.08,.988),(.009,1.03),(.149,.91),(.214,1.04),(.251,1.),(.258,.79)],-1)
        for t in (-.138,.149):
            roll(.083,[(t-.018,1.),(t+.018,1.)],5)
        if size==2:
            c.pouch((-.178,origin-.073,-.416),(.06,.143,.048),'Load',5,tilt=.05)
            c.pouch((-.181,origin+.021,-.436),(.067,.042,.037),'Load',1)
    return c


def make(n, workwear=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    r=armature()
    jacket(n,workwear).finish('Walker',r)
    goggles().finish('Shades',r)
    if not workwear:
        for i,name in enumerate(['Day','Haul','Expedition']):
            pack(n,i).finish(name,r)
    actor='builder' if workwear else 'crew'
    bpy.ops.wm.save_as_mainfile(filepath=str(WORK/f'{actor}_{n}.blend'),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/f'{actor}_{n}.glb'),export_format='GLB',export_yup=True,
        export_materials='NONE',export_vertex_color='ACTIVE',export_active_vertex_color_when_no_material=True,
        export_animations=False,export_skins=True,export_normals=True,export_texcoords=True,
        export_morph=True,export_morph_normal=True,
        export_cameras=False,export_lights=False)


if __name__=='__main__':
    ids=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    workwear=bool(ids and ids[0]=='workwear')
    if workwear: ids=ids[1:]
    for i in map(int,ids or range(4)): make(i, workwear)
