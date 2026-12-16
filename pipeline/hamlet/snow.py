"""Bake [FICTIONAL] snow, rim rolls and eave ice on the authored panel survey.

Use the current .panel files from pipeline/hamlet/pieces.py. Snow triangles
carry the very same .panel pivot, row, build stage and side used in play.
"""
from argparse import ArgumentParser
from pathlib import Path
from struct import pack, unpack
import hashlib
import os
import zlib
os.environ.setdefault("OPENBLAS_NUM_THREADS","1")
import numpy as np
from scipy import ndimage as ndi

ROOT=Path(__file__).resolve().parents[2]
SOURCE=ROOT/'.work/cards/loose'
DIST=ROOT/'assets/structures/winter'
KEYS='adobe birch byre chapel estate flats lime lodge pine plaza sand shop station0 station1 station2 station3 stone timber tin town works'.split()
STEP=.172


def panels(key):
    with (SOURCE/(key+'.panel')).open('rb') as source:
        n,m,_=unpack('<III',source.read(12))
        xyz,normals,tex,flags,col,carrier=[np.fromfile(source,'<f4',n*k).reshape(-1,k) for k in [3,3,2,2,4,4]]
        tri=np.fromfile(source,'<i4',m).reshape(-1,3)
        assert not source.read(1)
    assert np.isfinite(xyz).all() and np.isfinite(carrier).all()
    return xyz.astype(float),flags,col,carrier,tri


class Survey:
    """Sample the upper surface in plan view, preserving the owner of each cell."""
    def __init__(self, key):
        self.key=key
        xyz,flags,col,tag,tri=panels(key)
        self.flags,self.col,self.tag=flags,col,tag
        pts=xyz[tri]
        fx=flags[tri[:,0],1]
        surface=fx>=64
        assert len(np.unique(fx[surface]))==1 and surface.sum()>220,key
        low=pts[surface].min(axis=(0,1))
        high=pts[surface].max(axis=(0,1))
        self.low=low
        self.high=high
        self.flat=high[1]-low[1]<.25
        w=int(np.ceil((high[0]-low[0])/STEP))
        h=2*int(np.ceil(max(abs(low[2]),abs(high[2]))/STEP))
        self.x=np.linspace(low[0],high[0],w+1)
        self.z=np.linspace(-1.,1.,h+1)*max(abs(low[2]),abs(high[2]))
        self.X,self.Z=np.meshgrid(self.x,self.z)
        self.dx=self.x[1]-self.x[0]
        self.dz=self.z[1]-self.z[0]
        self.shape=(h,w)
        pts2=pts[:,:,[0,2]]
        a,b,c=pts2[:,0],pts2[:,1],pts2[:,2]
        u,v=b-a,c-a
        area=u[:,0]*v[:,1]-u[:,1]*v[:,0]
        delta=pts[:,:,1]-pts[:,0:1,1]
        good=np.abs(area)>1.e-6
        safe=np.where(good,area,1.)
        slope=np.c_[(delta[:,1]*v[:,1]-delta[:,2]*u[:,1])/safe,(delta[:,2]*u[:,0]-delta[:,1]*v[:,0])/safe]
        good&=(slope*slope).sum(1)<2.62
        self.planes=np.c_[slope,pts[:,0,1]-(slope*a).sum(1)]
        self.model=(pts2,area,tri)
        y,ids=self._raster(good & surface)
        # The remaining buildings have small cuts alongside skylights.
        # Preserve intended holes, fill only sub-cell seams in a course.
        self.mask=ndi.binary_fill_holes(ids>=0)
        top_h,top_id=self._raster(good & ~surface & (pts[:,:,1].max(1)>low[1]-.1)
            & ~np.isin(fx,[7,11,12,26,27,28,29,30]))
        light_h,light_id=self._raster(good & (fx==15))
        self.glass=(light_h>y-.088) & (light_id>=0)
        close=ndi.distance_transform_edt(ids<0,return_distances=False,return_indices=True)
        self.ids=ids[tuple(close)]
        # Separate roof structures protrude through the blanket. Survey
        # those horizontal surfaces again for the upper, rounded cap.
        cap=(top_h>y+.335) & (top_id>=0) & self.mask & (np.abs(slope[top_id,0])+np.abs(slope[top_id,1])<1.34)
        self.material=flags[tri[:,0],0]%16
        self.tops=[]
        labels,count=ndi.label(cap,np.array([[0,1,0],[1,1,1],[0,1,0]]))
        rectangles=ndi.find_objects(labels)
        for j,sl in enumerate(rectangles,1):
            sub=labels[sl]==j
            if sub.sum()<5: continue
            z,x=np.nonzero(labels==j)
            heights=top_h[z,x]
            # Split adjacent steps before interpolating. Small open pots,
            # pipes and aerials must not acquire a roof-sized snow bridge.
            levels=np.argsort(heights)
            for family in np.split(levels,np.flatnonzero(np.diff(heights[levels])>.25)+1):
                if len(family)<5: continue
                zz,xx=z[family],x[family]
                if min(np.ptp(zz),np.ptp(xx))<1: continue
                patch=np.zeros_like(cap)
                patch[zz,xx]=True
                patch&=~self.glass
                self.tops.append((patch,top_id))
        self.tri=tri
        self.owner=tri[self.ids,0]
        self.roof_area=self.mask.sum()*self.dx*self.dz
        assert self.mask.mean()>.68 and self.roof_area>26,key

    def _raster(self, active):
        pts,area,tri=self.model
        y=np.full(self.shape,-1.e3)
        ids=np.full(self.shape,-1,dtype=np.int32)
        coord=(pts-[self.x[0],self.z[0]])/[self.dx,self.dz]-.5
        low=np.ceil(coord.min(1)-1.e-5).astype(int).clip(0,self.shape[::-1])
        high=(np.floor(coord.max(1)+1.e-5).astype(int)+1).clip(0,self.shape[::-1])
        for row in np.flatnonzero(active & (high>low).all(1)):
            x0,z0=low[row]
            x1,z1=high[row]
            a,b,c=pts[row]
            u,v=b-a,c-a
            xx=self.x[x0:x1]+self.dx*.5
            zz=self.z[z0:z1,None]+self.dz*.5
            x,z=xx-a[0],zz-a[1]
            b1=(x*v[1]-z*v[0])/area[row]
            b2=(z*u[0]-x*u[1])/area[row]
            inside=(b1>=-.00001)&(b2>=-.00001)&(b1+b2<1.00001)
            px,pz,bias=self.planes[row]
            height=xx*px+zz*pz+bias
            take=inside & (height>y[z0:z1,x0:x1])
            y[z0:z1,x0:x1][take]=height[take]
            ids[z0:z1,x0:x1][take]=row
        return y,ids

    def surface(self,keep,ids):
        # Average the extrapolated planes at shared corners instead of
        # stepping from cell-centre heights. The ridge remains a peak.
        out=np.zeros_like(self.X)
        count=np.zeros_like(out)
        z,x=np.nonzero(keep)
        px,pz,b=self.planes[ids[z,x]].T
        for i,j in ((0,0),(0,1),(1,1),(1,0)):
            ii,jj=z+i,x+j
            out[ii,jj]+=self.x[jj]*px+self.z[ii]*pz+b
            count[ii,jj]+=1
        near=ndi.distance_transform_edt(count==0,return_distances=False,return_indices=True)
        out[~(count>0)]=0.
        return (out/np.maximum(1.,count))[tuple(near)],count

    def vertices(self,keep,ids):
        h,count=self.surface(keep,ids)
        halo=np.pad(count>0,1)
        d=ndi.distance_transform_edt(halo)[1:-1,1:-1]-1.
        return h,d,count


def unit(q):
    return q/np.maximum(1.e-8,np.linalg.norm(q,axis=-1,keepdims=True))


def ramp(lo,hi,x):
    v=np.clip((x-lo)/(hi-lo),0.,1.)
    return v*v*(3.-2.*v)


def simplify_sheet(quads,base,grid,width,vertices):
    """Drop isolated centres. Keep every edge, fork, opening and panel boundary."""
    # Every quad retains its installation threshold, pivot and motion row.
    # Four incident cells imply this point is inside the same moving panel.
    q=quads-base
    z,x=grid//width,grid%width
    count=np.bincount(q.ravel(),minlength=len(grid))
    parity=(x+z)&1
    drop=np.nonzero((count==4)&(parity==0))[0]
    neighbor=np.zeros((len(grid),4),dtype=int)
    for i in range(4):
        neighbor[q[:,i],i]=q[:,(i+1)%4]
    # The next corner from the top left is east, then south, west, north.
    ring=neighbor[drop]
    assert np.all(grid[ring]-grid[drop,None]==np.array([1,width,-1,-width]))
    def height_error(points):
        mid=.5*(points[ring[:,:2]]+points[ring[:,2:]])
        return np.linalg.norm(mid-points[drop,None],axis=2)
    support=vertices[:,:3]-vertices[:,18:21]
    worst=height_error(vertices[:,:3])
    for packing,scour in ((.34,.371),(1.44,.155)):
        changed=support+vertices[:,18:21]*packing
        changed[:,1]-=vertices[:,21]*scour
        worst=np.maximum(worst,height_error(changed))
    horizontal=worst[:,0]<worst[:,1]
    # The new diagonal goes through the better of the two midpoints.
    ring[~horizontal]=np.roll(ring[~horizontal],1,axis=1)
    outputs=[]
    for limit in (.018,.068):
        choice=worst.min(axis=1)<=limit
        absent=np.zeros(len(grid),dtype=bool)
        absent[drop[choice]]=True
        remove=absent[q]
        touched=remove.any(axis=1)
        intact=q[~touched][:,[0,1,2,2,3,0]].reshape(-1,3)
        face=q[touched].copy()
        second=parity[face[:,0]]!=0
        face[second]=np.roll(face[second],1,axis=1)
        left=face[~absent[face[:,0]]][:,[0,1,3]]
        right=face[~absent[face[:,2]]][:,[2,3,1]]
        bridge=ring[choice][:,[0,1,2,2,3,0]].reshape(-1,3)
        tri=np.vstack([intact,left,right,bridge])
        # The oriented double area and boundary do not change. Each missing
        # interior vertex removes exactly two triangles, without T-junctions.
        dx,dz=(arr[tri[:,1:]]-arr[tri[:,0,None]] for arr in (x,z))
        area=dx[:,0]*dz[:,1]-dx[:,1]*dz[:,0]
        assert (area>0).all() and area.sum()==len(q)*2
        assert not absent[tri].any() and len(tri)==len(q)*2-2*choice.sum()
        outputs.append(tri+base)
    return outputs


class Blanket:
    def __init__(self,survey):
        self.s=survey
        self.rng=np.random.default_rng(133902+sum((i+3)*ord(c) for i,c in enumerate(survey.key)))
        self.vertices=[]
        self.faces=[]
        self.middle=[]
        self.distant=[]
        self._count=0
        self.icicles=0
        self.seams=0
        self.kind=[]
        self.depth=[]
        self.lip=0

    def _put(self,coords,normals,stretch,owner,face,shadow,freeze,exposed,mode):
        # Base mesh XYZ and normals are the nominal, unthawed positions.
        # Encode the excursion back to the support separately so the same
        # asset can take light, settled or wet snow with different wind.
        f=self.s.flags[owner]
        data=np.column_stack((coords,normals,face,shadow,f[:,0]>=16,mode+np.zeros_like(shadow),
                freeze,exposed,np.ones_like(exposed),self.s.col[owner,3],
                self.s.tag[owner],stretch))
        assert data.shape[1]==22 and np.isfinite(data).all()
        self.vertices.append(data.astype('<f4'))
        self._count+=len(data)
        self.kind.append((mode,len(data)))

    def _surface(self,mask,ids,cap):
        s=self.s
        y,border,weight=s.vertices(mask,ids)
        X,Z=s.X,s.Z
        rng=self.rng
        count=X.size
        def noise(sig):
            q=ndi.gaussian_filter(rng.normal(size=X.shape),sig)
            return np.clip((q-q.mean())/max(q.std(),1.e-4),-2.3,2.3)
        # Larger mounds build up behind a crest. The finer map pins the lip
        # to irregular edges around vents, chimney caps and the wired glass.
        high=noise(3.87)
        small=noise(.91)
        angle=rng.uniform(0.,6.)
        lee=.5+.37*np.sin(.97*X+.77*Z+angle)+.11*high
        damp=np.clip(.53+.265*high+.116*small,.0,1.)
        sides=ramp(.0,2.1,border)
        rim=1.-sides
        y0=y.copy()
        x=X.copy()
        z=Z.copy()
        if cap:
            depth=.097+.132*ramp(-.61,1.6,border)+.026*small+.045*high
            depth=np.clip(depth,.057,.346)
            active=np.zeros_like(X)
            # Shrink tiny overhangs above a dormer instead of extending
            # a one-cell step into free space. Smooth only the top cap.
            y=ndi.gaussian_filter(y,.487)
            x=.683*X+.317*ndi.gaussian_filter(X*(weight>0),.86)/np.maximum(.015,ndi.gaussian_filter((weight>0)*1.,.86))
            z=.683*Z+.317*ndi.gaussian_filter(Z*(weight>0),.86)/np.maximum(.015,ndi.gaussian_filter((weight>0)*1.,.86))
        else:
            hollow=ndi.zoom(s.glass.astype(float),(X.shape[0]/mask.shape[0],X.shape[1]/mask.shape[1]),order=1)
            pane=ndi.gaussian_filter(hollow,.55)
            crest=.093*ramp(.0,1.,lee)
            depth=.156+crest+.043*high+.014*small
            if s.flat:
                depth=.112+.033*high+.019*small+.082*rim+.051*lee
            # An exposed ridge and the warm band around roof windows
            # interrupt a continuous surface even from across the road.
            escape=.5+.18*np.sin(2.82*X+.26*Z+angle)+.58*noise((6.,1.21))
            active=sides*ramp(.14,.69,escape)
            depth+=.086*ramp(.53,1.,lee)*rim-.028*rim
            depth+=.047*np.cos(2.11*X+angle+.2*Z)*ramp(.16,.91,lee)
            depth=(np.clip(depth,.092,.416)-.307*ramp(.04,.94,pane))*np.where(pane>.1,.87,1.)
            depth=np.maximum(-.018,depth)
            active*=1.-ramp(.05,.65,pane)
        # A continuous rounded curl meets a return underneath the eave.
        # The border normals come from the silhouette, including around
        # an individual dormer. No return runs across a flat roof.
        if cap:
            raw=ndi.gaussian_filter((weight>0)*1.,.86)
        else:
            raw=(weight>0)*1.
        zz,xx=np.gradient(np.pad(raw,1))
        horizontal=unit(-np.stack([xx[1:-1,1:-1],np.zeros_like(y),zz[1:-1,1:-1]],axis=-1))
        inward=np.stack([x,y0,z],axis=-1)
        overhang=np.clip(.049+.081*lee+.018*small,.028,.216)*rim
        if cap: overhang*=.67
        elif s.flat: overhang*=.12
        else: overhang*=1.+.61*np.abs(horizontal[:,:,2])
        positions=inward+horizontal*overhang[...,None]
        positions[:,:,1]=y+depth
        grad_z,grad_x=np.gradient(positions[:,:,1],s.dz,s.dx)
        normals=unit(np.stack([-grad_x,np.ones_like(y),-grad_z],axis=-1)+.34*horizontal)
        diff=positions-inward
        amount=np.clip(.67+.197*high+.146*small,.04,.95)
        ice=np.clip(.66+.19*high,.14,1.)
        color=.972-.052*damp-.074*rim
        level=s.tri[ids,0]
        r,c=np.nonzero(mask)
        ids4=np.stack([r*(s.shape[1]+1)+c,r*(s.shape[1]+1)+c+1,
            (r+1)*(s.shape[1]+1)+c+1,(r+1)*(s.shape[1]+1)+c],axis=1)
        # Consolidate only vertices shared by the same carrier, side
        # and installation time. A torn front can never tug on the back.
        ref=level[r,c]
        unique,lookup=np.unique(np.c_[s.tag[ref],s.flags[ref,0]>=16,np.rint(s.col[ref,3]*255)],
                                 axis=0,return_inverse=True)
        codes=ids4+count*lookup.reshape(-1,1)
        _,first,order=np.unique(codes.ravel(),return_index=True,return_inverse=True)
        owners=ref[first//4]
        basis=ids4.ravel()[first]
        quads=order.reshape(-1,4)+self._count
        self.faces.append(quads[:,[0,1,2,2,3,0]].reshape(-1,3))
        z0,x0=np.unravel_index(basis,y.shape)
        select=(z0,x0)
        self._put(positions[select],normals[select],np.c_[diff[select],active[select]],
            owners,rim[select],color[select],ice[select],amount[select],1 if cap else 0)
        mid,far=simplify_sheet(quads,self._count-len(owners),basis,X.shape[1],self.vertices[-1])
        self.middle.append(mid)
        self.distant.append(far)
        self.depth.append(depth[weight>0])
        self.seams+=len(first)-len(np.unique(ids4))
        # Curled perimeter, along both open sides of an eave. The return
        # is anchored in the edge boards and tucks below a bent lip.
        filt=np.pad(mask,1)
        for side,(vz,vx) in enumerate([(-1,0),(0,1),(1,0),(0,-1)]):
            m=~filt[r+1+vz,c+1+vx]
            if not m.any(): continue
            a=ids4[m,side]
            b=ids4[m,(side+1)%4]
            owners=ref[m]
            pick=np.column_stack([a,b]).ravel()
            where=np.unravel_index(pick,y.shape)
            pos=positions[where]
            off=horizontal[where]
            up=normals[where]
            foot=inward[where]
            span=overhang[where][:,None]
            depth0=np.maximum(.02,depth[where][:,None])
            roll=foot+off*(span*1.63+.016)
            roll[:,1]+=(depth0*.48)[:,0]
            lip=foot+off*(span*1.39+.025)
            lip[:,1]-=.031+.052*damp[where]
            bottom=foot-off*.026
            bottom[:,1]-=.036
            if cap or s.flat:
                lip=foot+off*span
                lip[:,1]-=.013
            down=np.array([.0,-1.,.0])
            points=np.stack([pos,roll,lip,bottom],axis=1)
            vectors=np.stack([up,unit(off-down*.116),unit(off*.91+down*.721),unit(.114*off+down)],axis=1)
            base=self._count
            index=np.arange(len(a))[:,None,None]*8+base+np.array([0,4,1,1,4,5])[None,None,:]+np.arange(3)[None,:,None]
            self.faces.append(index.reshape(-1,3))
            self.middle.append(self.faces[-1])
            # Keep the upper roll and the return on a distant fascia.
            band=np.array([0,4,1,1,4,5,1,5,3,3,5,7])
            self.distant.append((base+np.arange(len(a))[:,None]*8+band).reshape(-1,3))
            shadow=color[where][:,None]*np.array([1.,.86,.62,.47])
            delta=points-foot[:,None,:]
            self._put(points.reshape(-1,3),vectors.reshape(-1,3),np.c_[delta.reshape(-1,3),np.zeros(shadow.size)],
                np.repeat(owners,8),np.ones(shadow.size),shadow.ravel(),np.repeat(ice[where],4),
                np.repeat(amount[where],4),1)
            self.lip+=len(owners)
            if not cap and side in (0,2) and not s.flat:
                unroll=lip.reshape(-1,2,3)
                here=foot.reshape(-1,2,3)
                for hh,(anchor,rimpts) in enumerate(zip(here,unroll)):
                    phase=np.sin(anchor[0,0]*2.23+angle)*.5+.5
                    if rng.random()>.096+phase*.427: continue
                    self._spikes(anchor,rimpts,owners[hh],phase)


    def _spikes(self,foot,eave,owner,phase):
        # Icicles grow in small, unequal families with a narrow neck
        # and an asymmetric taper. Keep their starts inside the lip.
        rng=self.rng
        cluster=int(rng.integers(1,4))
        base_length=(.077+phase*.32)*rng.uniform(.59,1.53)
        sides=6
        for num in range(cluster):
            t=(num+rng.uniform(.17,.89))/cluster
            pivot=foot[0]+(foot[1]-foot[0])*t
            start=eave[0]+(eave[1]-eave[0])*t
            start+=.18*(pivot-start)
            start[1]+=.039
            length=base_length*(1. if num==0 else rng.uniform(.16,.81))
            radius=.007+.036*length+.009*rng.random()
            skew=np.array([rng.normal()*.023,-1.,rng.normal()*.031])
            angle=rng.random()*6.28+np.arange(sides)*(2.*np.pi/sides)
            roll=np.stack([np.cos(angle),np.zeros(sides),np.sin(angle)],axis=1)
            levels=np.array([.0,.19,.32,.67,.87,1.])
            ratio=np.array([1.29,.88,.934,.447,.297,.071])
            wave=rng.uniform(.91,1.08,(len(levels),sides))
            coords=start+levels[:,None,None]*skew*length+(ratio[:,None]*wave*radius)[...,None]*roll
            normal=unit(roll[None,:,:]+.103*skew+rng.normal(size=coords.shape)*.066)
            seq=np.arange(sides)
            ring=np.c_[seq,seq+sides,(seq+1)%sides,(seq+1)%sides,seq+sides,(seq+1)%sides+sides]
            self.faces.append((ring[None,:,:]+np.arange(len(levels)-1)[:,None,None]*sides+self._count).reshape(-1,3))
            # At medium distance three sparse rings use the same end
            # points as the near mesh. Never draw a screen-facing sprite.
            shape=np.array([[0,2,4],[18,20,22],[30,32,34]])
            ring3=np.c_[[0,1,2],[3,4,5],[1,2,0],[1,2,0],[3,4,5],[4,5,3]]
            outline=np.stack((shape[:2].ravel(),shape[1:].ravel()))
            self.middle.append((self._count+outline[:,ring3]).reshape(-1,3))
            f=coords.reshape(-1,3)
            n=len(f)
            self._put(f,normal.reshape(-1,3),np.c_[f-pivot,np.zeros(n)],
                np.repeat(owner,n),np.repeat(levels,sides),np.repeat(.58+.42*levels,sides),
                np.full(n,rng.uniform(.11,.95)),np.full(n,phase),2)
            self.icicles+=1

    def write(self,destination):
        s=self.s
        self._surface(s.mask,s.ids,False)
        for keep,ids in s.tops:
            self._surface(keep,ids,True)
        v=np.vstack(self.vertices)
        tris=np.vstack(self.faces).astype('<i4')
        assert tris.min()==0 and tris.max()==len(v)-1
        assert np.isfinite(v).all()
        assert np.abs(v[:,3:6]).max()<=1.00001
        assert np.all(np.ptp(v[tris,14:18],axis=1)==0)
        assert np.all(np.ptp(v[tris,8],axis=1)==0)
        assert set(np.unique(v[:,8]))=={0.,1.}
        assert np.all(v[:,17]>=0.) and np.all(v[:,17]<512.)
        heights=np.concatenate(self.depth)
        assert heights.min()>-.02 and heights.max()<.444
        edges=np.linalg.norm(v[tris[:,:,None],:3]-v[tris[:,None,:],:3],axis=-1)
        if np.max(edges)>1.36: raise ValueError((s.key,'large span',edges.max()))
        # A cast from either side must never launch the same snow plate
        # twice. Exact float pivots match the associated structural draw.
        fields=[v[:,a:b] for a,b in ((0,3),(3,6),(6,8),(8,10),(10,14),(14,18),(18,22))]
        raw=b''.join(d.astype('<f4').tobytes() for d in fields)+tris.tobytes()
        mid=np.vstack(self.middle).astype('<i4')
        far=np.vstack(self.distant).astype('<i4')
        assert 0<len(far)<len(mid)<len(tris)
        for level in (tris,mid,far):
            assert level.min()>=0 and level.max()<len(v)
            assert np.all(np.ptp(v[level,14:18],axis=1)==0)
            assert np.all(np.ptp(v[level,8:10],axis=1)==0)
            assert np.all(np.ptp(np.rint(v[level,13]*255),axis=1)==0)
        raw+=mid.tobytes()+far.tobytes()
        coded=zlib.compress(raw,8)
        name=destination/(s.key+'.bin')
        name.write_bytes(pack('<4sIIIII',b'ICE2',len(v),tris.size,mid.size,far.size,len(raw))+coded)
        assert zlib.decompress(coded)==raw
        roof=len(tris)
        return len(v),roof,len(mid),len(far),len(coded),self.icicles,len(s.tops),hashlib.sha256(name.read_bytes()).hexdigest()[:10]


def main():
    parser=ArgumentParser(description=__doc__)
    parser.add_argument('models',nargs='*')
    parser.add_argument('--out',type=Path,default=DIST)
    args=parser.parse_args()
    args.out.mkdir(exist_ok=True,parents=True)
    totals=np.zeros(7,dtype='i8')
    for key in args.models or KEYS:
        assert key in KEYS
        slab=Survey(key)
        data=Blanket(slab).write(args.out)
        totals+=data[:7]
        print(key,*data,flush=True)
    print('Vertices, near, middle, distant triangles, compressed bytes, icicles and caps',*totals)


if __name__=='__main__':
    main()
