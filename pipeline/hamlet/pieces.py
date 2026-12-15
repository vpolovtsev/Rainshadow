"""[FICTIONAL] Offline building break-up for the game.

Run pieces.gd headlessly, this script, then pieces.gd -- pack. Each retained
polygon belongs to exactly one side of the existing breach plane. The
unexposed packing cases give way to fitted interiors in the open models. Cutting in
oblique planes preserves the painted surface area, UVs and construction flags.
The same sampled turns and offsets drive the field shader and the studio check.
"""
from pathlib import Path
import json
import sys
from struct import pack
from concurrent.futures import ProcessPoolExecutor
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'pipeline/cards'))
from prepare import single_sheet

STAGE=ROOT/'.work/cards/loose'
DIST=ROOT/'assets/structures/loose'
FRAMES=141
COUNT=32
LEVELS=16


def palette():
    # [FICTIONAL] Local game animation. Adjacent sections use nearby phase
    # indices. They move as a bent strip until the gaps begin to open.
    rng=np.random.default_rng(312109)
    film=np.empty((LEVELS*COUNT,2,FRAMES,4))
    x=np.arange(FRAMES)/50.
    def smooth(z):
        v=np.clip(z,0,1)
        return v*v*(3.-2.*v)
    for j in range(LEVELS*COUNT):
        h=j//COUNT
        # Unequal strips give way in separate groups. A continuous
        # gradient would shear every row of windows into the same curve.
        lane=(j%COUNT)
        segment=np.searchsorted([3,8,10,15,19,22,27,30],lane,side='right')
        edge=[.716,.06,.827,.255,.191,.936,.44,.638,.206][segment]
        tilt=[-.39,.884,.137,-.518,.137,-.739,.96,-.207,.812][segment]
        stream=np.sin(segment*3.219+.83+h*.31)
        # A floor starts giving way in one area first. Keep the sections
        # above it lined up for a short time before they settle and tip.
        delay=.016+.236*edge+.009*h+rng.uniform(.0,.105)
        t=np.maximum(0.,x-delay)
        v0=rng.uniform(.08,.36)
        g=rng.uniform(9.36,10.35)
        d=max(.113,h-.351+rng.uniform(-.096,.128))
        touch=(np.sqrt(v0*v0+2*g*d)-v0)/g
        free=np.minimum(t,touch)
        after=np.maximum(0.,t-touch)
        ease=smooth(free/.443)
        turn=free*(.104+.14*edge)+free**2*rng.uniform(.214,1.12)
        turn+=rng.uniform(-.338,.331)*smooth(after/.173)
        axis=np.array([.58+.39*stream,-.233*tilt,.722*tilt])
        axis+=rng.normal(size=3)*[.313,.218,.395]
        axis/=np.linalg.norm(axis)
        spin=film[j,0]
        spin[:,:3]=axis*np.sin(.5*turn)[:,None]
        spin[:,3]=np.cos(.5*turn)
        # Small lateral spread, with a low secondary pivot on contact.
        # Debris moves into the authored ground pile while dust is active.
        v=film[j,1]
        move=free*(.24+.24*free)*(.53+.47*ease)+.156*smooth(after/.264)
        v[:,0]=(.355*tilt+rng.uniform(-.462,.51))*move
        v[:,2]=(-.376+.219*stream+rng.uniform(-.384,.364))*move
        rebound=rng.uniform(.018,.112)*np.sin(np.minimum(1.,after/.181)*np.pi)
        v[:,1]=-v0*free-.5*g*free**2+rebound
        settle=smooth(after/rng.uniform(.348,.472))
        v[:,1]-=2.983*settle
        v[:,3]=1.-settle
        assert touch+delay<2.31 and np.isclose(v[-1,3],0.),(h,delay,touch)
    assert np.allclose(film[:,0,0],[0.,0.,0.,1.])
    assert np.allclose(film[:,1,0],[0.,0.,0.,1.])
    assert not film[:,1,-1,3].any()
    assert np.isfinite(film).all()
    DIST.mkdir(exist_ok=True)
    (DIST/'motion.bin').write_bytes(film.astype('<f2').tobytes())


def bisect(sequence,n,offset):
    out=[]
    for p in sequence:
        d=p[:,:3]@n+offset
        low,high=int(np.floor(d.min()+1e-6)),int(np.floor(d.max()-1e-6))
        for cut in range(low+1,high+1):
            before=[]
            after=[]
            for k,v in enumerate(p):
                d0=d[k-1]-cut
                d1=d[k]-cut
                if d0*d1<0.:
                    q=p[k-1]+(v-p[k-1])*(-d0/(d1-d0))
                    before.append(q)
                    after.append(q)
                if d1<=0: before.append(v)
                if d1>=0: after.append(v)
            if len(before)>=3: out.append(np.array(before))
            if len(after)<3:
                p=()
                break
            p=np.array(after)
            d=p[:,:3]@n+offset
        if len(p)>=3: out.append(p)
    return out


def area(p,tri):
    a,b,c=p[tri,:3].transpose(1,0,2)
    return np.linalg.norm(np.cross(b-a,c-a),axis=1)


def bake(key):
    stem=STAGE/key
    cfg=json.loads(stem.with_suffix('.json').read_text())
    part=cfg['parts'][0]
    blob=stem.with_suffix('.raw').read_bytes()
    def read(k,n,t='<f4'):
        start,length=cfg['arrays'][part[k]]
        return np.frombuffer(blob,t,count=length//4,offset=start).reshape(-1,n)
    data=np.hstack([read(k,n) for k,n in [('vertices',3),('normal',3),('uv',2),('uv2',2),('c',4)]]).astype('d')
    tri=read('i',3,'<i4')
    from sever import reduce_shell
    data,tri=reduce_shell(key,data,tri,STAGE)
    keep=single_sheet(data[:,:3],tri[:,::-1])
    anchors,first,counts=np.unique(tri[:,0],return_index=True,return_counts=True)
    # Each side already carries the correct room, finish, build and damage keys.
    matrix=np.array([[.632,.087,-.128],[-.141,.86,.098],[.074,-.103,.643]])
    offset=np.array([.484,.391,.229])
    blocks=[]
    faces=[]
    cursor=0
    for v,i,count in zip(anchors,first,counts):
        if not keep[i]: continue
        poly=data[v:v+count+2]
        chunks=[poly]
        if np.ptp(poly[:,:3],axis=0).max()>.745:
            # Some berms span a bent quad. Start on the original diagonal
            # so every cut also preserves the silhouette and UV gradient.
            chunks=[data[[a,c,b]] for a,b,c in tri[i:i+count]]
            for normal,bias in zip(matrix.T,offset):
                chunks=bisect(chunks,normal,bias)
        for piece in chunks:
            blocks.append(piece)
            for j in range(1,len(piece)-1):
                faces.append([cursor,cursor+j+1,cursor+j])
            cursor+=len(piece)
    values=np.vstack(blocks)
    output=np.array(faces,dtype='i')
    sizes=np.array([len(b) for b in blocks])
    starts=np.cumsum(sizes)-sizes
    centers=np.add.reduceat(values[:,:3],starts,axis=0)/sizes[:,None]
    cells=np.floor(centers@matrix+offset+.00001).astype('i')
    flag=values[starts,9]==12
    cells[flag]=[0,99,0]
    exterior=(values[starts,8]>=16.) | flag
    # A room on the far side of the cut never joins a front panel.
    _,ownership=np.unique(np.c_[cells,exterior],axis=0,return_inverse=True)
    owners=np.repeat(ownership,sizes)
    groups=owners.max()+1
    lo=np.full((groups,3),np.inf)
    hi=-lo
    np.minimum.at(lo,owners,values[:,:3])
    np.maximum.at(hi,owners,values[:,:3])
    pivots=(lo+hi)*.5
    rng=np.random.default_rng(98413+sum(ord(c)*(i+3) for i,c in enumerate(key)))
    # Continuous phase around the 32-column loop. The instance's phase
    # offset moves the first visible sag without changing the geometry.
    channel=(pivots[:,0]*1.487+pivots[:,2]*.923+rng.uniform(-1.49,1.49,groups))
    slot=np.rint(channel).astype('i')%COUNT
    motion=slot+COUNT*np.rint(pivots[:,1]).clip(0,LEVELS-1)
    tag=np.c_[pivots,motion][owners]
    source=area(data,tri[keep])
    after=area(values,output)
    assert np.isclose(source.sum(),after.sum(),rtol=.00003),(key,source.sum(),after.sum())
    assert np.array_equal(owners[output[:,0]],owners[output[:,1]]) and np.array_equal(owners[output[:,0]],owners[output[:,2]])
    assert np.allclose(values[output[:,0],8:10],values[output[:,1],8:10])
    assert np.allclose(values[output[:,0],8:10],values[output[:,2],8:10])
    output=output[after>1.e-9]
    assert np.isfinite(values).all() and np.isfinite(tag).all()
    assert hi[:,1].max()<LEVELS+1
    with stem.with_suffix('.panel').open('wb') as result:
        result.write(pack('<III',len(values),output.size,groups))
        for block in (values[:,:3],values[:,3:6],values[:,6:8],values[:,8:10],values[:,10:14],tag):
            result.write(block.astype('<f4').tobytes())
        result.write(output.astype('<i4').tobytes())
    print(key,groups,'pieces',len(output),'triangles  max y',round(hi[:,1].max(),2),flush=True)


if __name__=='__main__':
    palette()
    names=sys.argv[1:] or sorted(p.stem for p in STAGE.glob('*.json'))
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(bake,names))
    import shadows
    shadows.build()
    print('END',len(names),'cuts')
