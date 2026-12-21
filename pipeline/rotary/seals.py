"""[FICTIONAL] Gaskets following the boundaries of the actual cockpit glass."""
import numpy as np
from airframes import Panel, unit, rgb, DARK, BOOT, RIM, PIN
from metalwork import INK, FLAT, TYRE


def edges(p):
    # Weld UV and shading splits. Retain the original winding so the
    # rolling gasket profile can tell which side of the cut is glass.
    v,idx=np.unique(p.position.round(5),axis=0,return_inverse=True)
    ids=idx.ravel()
    f=ids[p.faces]
    e=np.stack([f,np.roll(f,-1,axis=1)],axis=2).reshape(-1,2)
    _,ix,count=np.unique(np.sort(e,axis=1),axis=0,return_index=True,return_counts=True)
    a,b=e[ix[count==1]].T
    span=v[b]-v[a]
    n=np.zeros_like(v)
    np.add.at(n,ids,p.normal)
    n=unit(n)
    tangent=unit(span)
    outward=unit(np.cross(tangent,n[a]+n[b]))
    average=np.zeros_like(v)
    for side in (a,b):
        np.add.at(average,side,outward)
    normal=unit(average)
    edge=normal/np.maximum(.662,np.sqrt(np.linalg.norm(average,axis=1,keepdims=True)*.5))
    return v,n,edge,a,b


def strip(sheet,verts,shade):
    grid=verts.reshape(-1,4,3).astype('f')
    g=np.cross(grid[:,1]-grid[:,0],grid[:,3]-grid[:,0])
    ok=np.linalg.norm(g,axis=1)>1.e-9
    n=unit(g[ok])
    points=grid[ok].reshape(-1,3)
    faces=np.arange(len(points)).reshape(-1,4)[:,[0,1,2,0,2,3]].reshape(-1,3)
    sheet.donor(Panel(points,np.repeat(n,4,axis=0),np.zeros((len(points),2),'f'),
                faces.astype('i'),0),shade)


def gasket(m,p,width):
    v,n,d,a,b=edges(p)
    # Dark liner, rubber bead, painted retaining frame, bright fastener lip.
    profile=[(-.29,-1.47,INK),(-.29,-.093,BOOT),(-.212,.126,TYRE),
             (-.071,.224,INK),(.196,.204,FLAT),(.261,.261,RIM),(.728,.259,m.base),
             (.793,.234,m.base*1.32),(.97,.127,m.base*.93),(1.181,-.372,BOOT),
             (1.19,-1.461,INK),(-.29,-1.47,INK)]
    prev=None
    for x,y,c in profile:
        cur=v+width*(n*y+d*x)
        if prev is not None:
            strip(m.trim,np.stack((prev[a],cur[a],cur[b],prev[b]),axis=1),c)
        prev=cur
    if width<.024:
        return
    rivet=.523*width
    ofs=.261*width
    # One flat six-sided head at each fastening, at an even physical
    # spacing. Do not stack bright beads on finely subdivided curves.
    placed=[]
    for i,j in zip(a,b):
        if not np.linalg.norm(v[j]-v[i])>.031:
            continue
        length=np.linalg.norm(v[j]-v[i])
        steps=max(1,round(length/.133))
        for frac in (np.arange(steps)+.5)/steps:
            point=v[i]+frac*(v[j]-v[i])
            normal=unit((1.-frac)*n[i]+frac*n[j])
            rim=(1.-frac)*d[i]+frac*d[j]
            bolt=point+normal*ofs+rim*rivet
            if placed and np.min(np.linalg.norm(np.array(placed)-bolt,axis=1))<.093:
                continue
            placed.append(bolt)
            m.trim.pin(bolt-normal*.002,bolt+normal*.0027,.0056,PIN,6)


def finish(m):
    for i,p in enumerate(m.glass.parts):
        width={'apache':.034,'hind':.021 if i==0 else .036,'cobra':.03}[m.name]
        gasket(m,p,width)
