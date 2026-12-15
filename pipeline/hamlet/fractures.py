"""[FICTIONAL] Original split glass patterns and matching loose facets.
Run the headless windows.gd extract first. The PNG planes, facets.json and registration.json
are staging data. Run windows.gd -- pack to prepare the meshes and player data in .work/glass41/staged.
"""
from pathlib import Path
import json, math, random
import cv2
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'.work/glass41'
RES=512
COUNT=16
cv2.setNumThreads(1)


def crop(polygon):
    # Clip a sector to the frame. Keep each endpoint identical for the
    # surface appearance and the fragment that lets go.
    for dim,side in ((0,0),(0,1),(1,0),(1,1)):
        kept=[]
        for i,p in enumerate(polygon):
            q=polygon[i-1]
            a=(p[dim]-side)*(1 if not side else -1)
            b=(q[dim]-side)*(1 if not side else -1)
            if a*b<0.: kept.append(p+(q-p)*(a/(a-b)))
            if a>=0.: kept.append(p)
        polygon=kept
    return np.array(polygon)


def pattern(index):
    rng=random.Random(584937+index*964)
    state=np.random.default_rng(72878+index)
    n=rng.choice([17,22,26,34])
    center=np.array([rng.uniform(.162,.374),rng.uniform(.214,.81)])
    if index%2: center[0]=1.-center[0]
    if index%5==0: center+=np.array([.157*(1 if index==0 else -1),-.076])
    start=rng.uniform(-math.pi,math.pi)
    arcs=np.array([rng.uniform(.32,1.68) for i in range(n)])
    spokes=start+math.tau*np.cumsum(arcs)/arcs.sum()
    ext=state.uniform(.73,1.29,n)
    rings=[]
    levels=[0.,.018,.045,.076,.122,.19,.31,.535,.847,1.16,2.42]
    size=rng.uniform(.63,1.17)
    for k,r in enumerate(levels):
        bends=spokes+state.uniform(-.49,.49,n)*np.minimum(arcs,np.roll(arcs,-1))*2./n
        radii=r*ext*state.uniform(.83,1.16,n)*size
        rings.append(center+radii[:,None]*np.column_stack([np.cos(bends),np.sin(bends)]))
    # Supersample the hairline edges. The first channel records which
    # facets are missing, leaving a little glass attached to the putty.
    S=RES*3
    phase=np.full((S,S),255,'u1')
    plane=np.full((S,S),127,'u1')
    split=np.zeros_like(phase)
    trace=np.zeros_like(phase)
    pieces=[]
    power=rng.uniform(.56,.97)
    for i in range(n):
        direction=.059*math.sin(3.*spokes[i])+.095*math.cos(5.*spokes[i]+index)
        sector=rng.uniform(.96,1.19)
        for k in range(len(levels)-1):
            p0,p1=rings[k][i-1],rings[k][i]
            p2,p3=rings[k+1][i],rings[k+1][i-1]
            groups=[[p0,p2,p3]] if k==0 else [[p0,p1,p2,p3]]
            if k>0 and rng.random()<(.41 if k<4 else .12):
                groups=[[p0,p1,p2],[p2,p3,p0]]
            for polygon in groups:
                p=crop(polygon)
                if len(p)<3: continue
                a=p-p.mean(0)
                area=.5*abs(np.sum(a[:,0]*np.roll(a[:,1],-1)-a[:,1]*np.roll(a[:,0],-1)))
                if area<.000001: continue
                spot=p.mean(0)
                radius=np.linalg.norm(spot-center)
                border=min(spot[0],1.-spot[0],spot[1],1.-spot[1])
                hold=.156+power*(radius/.607)**.81*sector+direction+(.09 if border<.052 else 0.)
                hold+=rng.uniform(-.117,.146)
                if k==0: hold=rng.uniform(.117,.194)
                if radius<.12: hold=min(hold,.37)
                if border<.013: hold=1.
                hold=round(255*min(1.,max(.134,hold)))
                if hold>242: hold=255
                v=np.int32(np.round((S-1)*p))
                cv2.fillPoly(phase,[v],hold)
                cv2.fillPoly(plane,[v],int(127+rng.uniform(-1.,1.)*(88.-5*k)))
                high=rng.randint(159,255)
                width=2 if k<6 else 1
                if k<4 or rng.random()>.47:
                    cv2.polylines(split,[v],True,high,width,cv2.LINE_AA)
                if hold<237 and area>.00054 and area<.014 and k>=2 and len(p)<=6:
                    pieces.append([hold,round(area,6),np.round(p,6).tolist()])
        path=[ring[i] for ring in rings]
        pts=np.int32(np.round((S-1)*np.array(path)))
        cv2.polylines(trace,[pts],False,rng.randint(180,255),rng.choice((1,2,3,4)),cv2.LINE_AA)
        # Fine branches taper out before the strongest radial lines do.
        for j in range(rng.randrange(1,6)):
            origin=path[rng.randint(1,6)]
            angle=spokes[i]+rng.choice([-1,1])*rng.uniform(.15,1.24)
            size_b=rng.uniform(.044,.228)
            pts=[origin]
            for step in range(rng.randint(4,12)):
                angle+=rng.uniform(-.14,.14)
                pts.append(pts[-1]+size_b*.109*np.array([math.cos(angle),math.sin(angle)]))
            cv2.polylines(trace,[np.int32(np.array(pts)*S)],False,rng.randint(43,173),1,cv2.LINE_AA)
    # Thin shaded seam, one pale chipped edge and a small independent tilt.
    lines=np.maximum((split*.63).astype('u1'),trace)
    ribbon=cv2.dilate(lines,np.ones((4,4),'u1'))
    highlights=np.maximum(lines,np.roll(ribbon,(1,-2),axis=(0,1))*.85)
    crust=state.uniform(.02,1.02,phase.shape).astype('f')
    seam=np.maximum(lines,cv2.GaussianBlur(ribbon,(7,7),1.6)*.72)
    chips=np.maximum(highlights*(.37+crust*.59),ribbon*(crust>.935))
    bright=np.clip(chips,0.,255.).astype('u1')
    dark=seam.astype('u1')
    woven=cv2.resize(cv2.merge((phase,dark,bright,plane)),(RES,RES),interpolation=cv2.INTER_AREA)
    yy,xx=np.mgrid[:RES,:RES].astype('f')
    def ripple():
        result=np.zeros_like(xx)
        for freq,weight in [(14,.65),(61,.393),(179,.205)]:
            n=state.normal(size=(freq,freq)).astype('f')
            result+=cv2.resize(n,(RES,RES),interpolation=cv2.INTER_CUBIC)*weight
        return result
    data=cv2.remap(woven,xx+ripple(),yy+ripple(),cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
    data[:2,:,0]=data[-2:,:,0]=255
    data[:,:2,0]=data[:,-2:,0]=255
    # A game window sheds the most readable small pieces, not a cloud of
    # solid particles from every pixel. Keep a spread of release times.
    pieces.sort(key=lambda x:x[0])
    chunks=np.array_split(np.arange(len(pieces)),min(len(pieces),28))
    picked=[pieces[rng.choice(ids)] for ids in chunks]
    assert len(picked)>8
    return data,picked


def bake():
    WORK.mkdir(parents=True,exist_ok=True)
    shards=[]
    for k in range(COUNT):
        surface,pieces=pattern(k)
        shards.append(pieces)
        path=WORK/('glass%02d.png'%k)
        assert cv2.imwrite(str(path),cv2.cvtColor(surface,cv2.COLOR_RGBA2BGRA))
        print(k,len(pieces),*[round((surface[:,:,0]<q).mean(),3) for q in [70,137,210]])
    (WORK/'facets.json').write_text(json.dumps(shards,separators=(',',':')))


def matrix(a):
    t=(a[:,:,6:8]*[4,2])%1.
    return np.concatenate((t-.5,np.ones((*t.shape[:2],1))),axis=-1)
def groups(tris):
    a=np.asarray(tris)
    signed=matrix(a)
    sizes=abs(np.linalg.det(signed))
    centers=[]
    for i in np.argsort(-sizes):
        if sizes[i]<.0001: break
        fit=np.linalg.solve(signed[i],a[i,:,:3])
        if any(np.linalg.norm(x[0][2]-fit[2])<.008 for x in centers):continue
        centers.append((fit,int(a[i,0,9])))
    return sorted(centers,key=lambda x:tuple(np.round(x[0][2,[1,0,2]],3)))
def project(tris,frames):
    a=np.asarray(tris)
    total=matrix(a)
    errors=np.linalg.norm(total[:,None,:,:]@np.array([x[0] for x in frames])[None,:,:,:]-a[:,None,:,:3],axis=-1).max(axis=-1)
    choose=errors.argmin(axis=1)
    index={}
    conflicts=0
    for i,row in enumerate(a):
        for v in row:
            j=int(v[-1])
            if j in index and index[j]!=choose[i]:conflicts+=1
            index[j]=choose[i]
    return index,conflicts,np.min(errors,axis=1)

# q bounds in the original room atlas. Keep the five rectangles in sync
# with glass.gdshaderinc. The upper nibble of A selects the rectangle.
ATLAS=np.array([
    [.024,.018,.976,.982], [.004,.040,.996,.980], [.048,.024,.960,.960],
    [.000,.032,.960,.980], [.040,.036,.956,.980]])


def layout(name,i,fit,rect):
    origin=fit[2]+(ATLAS[rect,:2]-.5)@fit[:2]
    du,dv=(ATLAS[rect,2:]-ATLAS[rect,:2])[:,None]*fit[:2]
    w,h=np.linalg.norm(du),np.linalg.norm(dv)
    normal=np.cross(du,dv)/(w*h)
    target=np.array([0,1,0]) if rect in (3,4) else origin*np.array([1,0,1])
    if normal@target<0.: normal=-normal
    if rect==0:
        # Joinery from houses.py, including the fanlights on civic bays.
        wood=name in ('station1','pine','birch','timber','lodge')
        special=wood or name in ('stone','estate','plaza')
        ornate=name in ('station0','town','chapel')
        rail=1.-(.687 if ornate else .753 if special else .541)
        top=(4 if ornate else 2 if wood else 1) if w>1.04 else 1
        bottom=2 if w>1.04 else 1
        if h<1.: rail,top,bottom=(.978-.57)/.89,2,2
    elif rect==1:
        t=5.6 if name=='station3' else 4.78
        rail,top,bottom=((t+2.51)*.5-origin[1])/dv[1],2,2
    elif rect==2: rail,top,bottom=0.,1,1
    elif rect==3: rail,top,bottom=.5,max(2,round(w/.51)),max(2,round(w/.51))
    else: rail,top,bottom=0.,1,4
    assert 0<=rail<1 and 0<top<=4 and 0<bottom<=4
    tag=[i+1,round(rail*255),top,rect*16+bottom]
    return [tag]+[np.round(v,6).tolist() for v in (origin,du,dv,normal)]


def register():
    src=json.loads((WORK/'survey.json').read_text())
    save={}
    windows=panes=0
    for name,surfaces in src.items():
        frames=groups(surfaces[0])
        assert 0<len(frames)<256
        labels=[]
        fits=[]
        for n,tris in enumerate(surfaces):
            mapping,conflicts,errors=project(tris,frames)
            assert not conflicts and errors.max()<.00008, (name,n,conflicts,errors.max())
            labels.append([[j,int(key)] for j,key in sorted(mapping.items())])
            if n==1:
                t=matrix(np.asarray(tris))[:,:,:2]+.5
                for row,coords in zip(tris,t):
                    record=fits[mapping[row[0][-1]]]
                    q=ATLAS[record[0][3]//16]
                    record[5].extend(np.round((coords-q[:2])/(q[2:]-q[:2]),6).tolist())
            if n: continue
            uv=matrix(np.asarray(tris))[:,:,:2]+.5
            for i,(fit,group) in enumerate(frames):
                xy=uv[[mapping[row[0][-1]]==i for row in tris]].reshape((-1,2))
                bounds=np.r_[xy.min(axis=0),xy.max(axis=0)]
                errors=np.abs(ATLAS-bounds).max(axis=1)
                rect=int(errors.argmin())
                assert errors[rect]<.0001 and (group<15)==(rect==0), (name,i,group,bounds)
                record=layout(name,i,fit,rect)
                record.append([])
                fits.append(record)
                _,split,head,tail=record[0]
                panes+=(head+tail%16) if split else head*(tail%16)
        windows+=len(frames)
        print(name,len(fits),[len(a) for a in labels])
        save[name]=dict(frames=fits,tags=labels)
    (WORK/'registration.json').write_text(json.dumps(save,separators=(',',':')))
    print(len(src),'buildings',windows,'frames',panes,'individual panes')


if __name__=='__main__':
    register()
    bake()
