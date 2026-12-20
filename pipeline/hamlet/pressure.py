"""Build the contact meshes from the same indexed parts as parked.py."""
# [FICTIONAL] The dense mesh follows the changing stress map. Intact
# cars keep their cheaper models and existing LOD chains.
from pathlib import Path
import struct
import numpy as np

ROOT=Path(__file__).resolve().parents[2]/'.work/kerb'
TAGS=[3,3,2,2,4]


def subdivide(buffer, tri, maximum=.127):
    # Split all overlong edges, including the internal faces. Reuse the
    # exact edge point in every incident face. Material seams are separate.
    for _ in range(14):
        pairs=np.stack((tri,np.roll(tri,-1,axis=1)),axis=2)
        d=buffer[pairs[:,:,1],:3]-buffer[pairs[:,:,0],:3]
        mark=np.sum(d*d,axis=2)>maximum**2
        if not mark.any():
            return buffer,tri
        edges,slot=np.unique(np.sort(pairs[mark],axis=1),axis=0,return_inverse=True)
        center=(buffer[edges[:,0]]+buffer[edges[:,1]])*.5
        center[:,3:6]/=np.maximum(1.e-6,np.linalg.norm(center[:,3:6],axis=1,keepdims=True))
        assert np.allclose(center[:,8:10],buffer[edges[:,0],8:10])
        middle=np.full_like(tri,-1)
        middle[mark]=len(buffer)+slot.ravel()
        buffer=np.concatenate((buffer,center))
        count=mark.sum(axis=1)
        pieces=[tri[count==0]]
        for degree in (1,2,3):
            flagged=count==degree
            if not flagged.any(): continue
            # Rotate the triple to put the marked run first.
            mask=mark[flagged]
            start=(mask & ~np.roll(mask,1,axis=1)).argmax(axis=1)
            order=(np.arange(3)[None,:]+start[:,None])%3
            a,b,c=np.take_along_axis(tri[flagged],order,axis=1).T
            e,f,g=np.take_along_axis(middle[flagged],order,axis=1).T
            if degree==1:
                pieces.extend((np.c_[a,e,c],np.c_[e,b,c]))
            elif degree==2:
                pieces.append(np.c_[e,b,f])
                # Shorter of the two remaining diagonals.
                l=np.sum((buffer[a,:3]-buffer[f,:3])**2,axis=1)
                r=np.sum((buffer[c,:3]-buffer[e,:3])**2,axis=1)
                use=l<r
                pieces.extend((np.c_[a,e,f][use],np.c_[a,f,c][use],
                               np.c_[a,e,c][~use],np.c_[e,f,c][~use]))
            else:
                pieces.extend((np.c_[a,e,g],np.c_[e,b,f],np.c_[g,f,c],np.c_[e,f,g]))
        tri=np.vstack(pieces)
    raise ValueError("Unresolved edges")


def area(v,t):
    a,b,c=v[t.T,:3]
    return np.linalg.norm(np.cross(b-a,c-a),axis=1).sum(dtype='d')*.5


def build(name):
    target=ROOT/'pressure'
    target.mkdir(parents=True,exist_ok=True)
    with (ROOT/'objects'/name).open('rb') as src,(target/name).open('wb') as out:
        out.write(src.read(8))
        for _ in range(2):
            n,m=struct.unpack('<II',src.read(8))
            v=np.hstack([np.fromfile(src,dtype='<f4',count=n*k).reshape(n,k) for k in TAGS])
            faces=np.fromfile(src,dtype='<i4',count=m).reshape(-1,3)
            data,tri=subdivide(v,faces)
            assert abs(area(data,tri)-area(v,faces))<.0003
            assert np.isfinite(data).all() and tri.min()>=0 and tri.max()<len(data)
            out.write(struct.pack('<II',len(data),tri.size))
            for channel in np.split(data,np.cumsum(TAGS)[:-1],axis=1):
                out.write(channel.astype('<f4').tobytes())
            out.write(tri.astype('<i4').tobytes())
            print(name,len(faces),'to',len(tri),'triangles')
        assert not src.read()


if __name__=='__main__':
    for vehicle in ('saloon','wagon','van'): build(vehicle+'.coach')
