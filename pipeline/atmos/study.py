"""[FICTIONAL] Review the live cloud packets against sampled game geometry.

First bake the building clip, then run pipeline/atmos/poses.gd headlessly.
The depth buffer here is rasterized from each posed triangle mesh. Lighting
and air color are offline approximations. No renderer or GPU is required.
"""
from pathlib import Path
import argparse, json, os, subprocess, zlib
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
import cv2 as cv
import numpy as np

cv.setNumThreads(1)
ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'.work/plumes38'
STAGE=ROOT/'.work/cards'
OUT=WORK/'review'
WIDTH,HEIGHT=1024,640
F=np.float32


def normalize(value):
    return value/np.maximum(np.linalg.norm(value,axis=-1,keepdims=True),.00001)


@lru_cache(maxsize=1)
def clouds():
    packet=json.loads((WORK/'dust.json').read_text())
    motion=np.frombuffer(zlib.decompress((ROOT/'assets/sky/billows.bin').read_bytes()),'u1').reshape(96,192,192,4)
    return packet,motion


def raster(points,faces,depth):
    # Pixel centers are integers. Z increases toward the eye. Reconstruct
    # the same orthographic view as pipeline/cards/studio.py for each frame.
    pos=points[faces].astype(F)
    lo=np.ceil(pos[:,:,:2].min(1)).astype(np.int32).clip([0,0],[WIDTH,HEIGHT])
    hi=np.floor(pos[:,:,:2].max(1)).astype(np.int32).clip([-1,-1],[WIDTH-1,HEIGHT-1])
    wh=hi-lo+1
    count=wh[:,0]*wh[:,1]
    valid=np.flatnonzero(count>0)
    if not len(valid): return
    sizes=count[valid]
    begin=np.cumsum(sizes)-sizes
    end=begin+sizes
    flat=depth.ravel()
    a=pos[:,0]
    b=pos[:,1]-a
    c=pos[:,2]-a
    det=b[:,0]*c[:,1]-b[:,1]*c[:,0]
    det[abs(det)<.00001]=np.nan
    start=0
    while start<len(valid):
        stop=np.searchsorted(end,begin[start]+180000,side='right')
        stop=max(start+1,stop)
        group=np.repeat(np.arange(start,stop,dtype=np.int32),sizes[start:stop])
        tri=valid[group]
        offset=np.arange(len(tri),dtype=np.int32)+begin[start]-begin[group]
        x=lo[tri,0]+offset%wh[tri,0]
        y=lo[tri,1]+offset//wh[tri,0]
        dx=x.astype(F)-a[tri,0]
        dy=y.astype(F)-a[tri,1]
        u=(dx*c[tri,1]-dy*c[tri,0])/det[tri]
        v=(dy*b[tri,0]-dx*b[tri,1])/det[tri]
        ok=(u>=-.00001)&(v>=-.00001)&(u+v<=1.00001)
        z=a[tri,2]+u*b[tri,2]+v*c[tri,2]
        np.maximum.at(flat,(x+y*WIDTH)[ok],z[ok])
        start=stop


def smooth(unit):
    t=np.clip(unit,0.,1.)
    return t*t*(3.-2.*t)


def layer(rgb,z,cloud,library,project,px):
    x,y,d=project(np.array(cloud[:3],F))
    w,h,frame,strength,turn,dye=cloud[3:]
    a,b=F(np.cos(turn)),F(np.sin(turn))
    halfx=.5*(w*abs(a)+h*abs(b))*px
    halfy=.5*(w*abs(b)+h*abs(a))*px
    l,r=max(0,int(x-halfx)),min(WIDTH,int(x+halfx)+1)
    t,u=max(0,int(y-halfy)),min(HEIGHT,int(y+halfy)+1)
    if r<=l or u<=t: return
    xx=(np.arange(l,r,dtype=F)[None,:]-x)/px
    yy=(y-np.arange(t,u,dtype=F)[:,None])/px
    mirror=np.sign(F(dye))
    sx=95.5+192.*(a*xx+b*yy)*mirror/w
    sy=95.5+192.*(b*xx-a*yy)/h
    k=int(frame)
    tile=cv.addWeighted(library[k],1.+k-frame,library[k+1],frame-k,0)
    s=cv.remap(tile,sx.astype(F),sy.astype(F),cv.INTER_LINEAR).astype(F)/255.
    coverage=s[:,:,0]
    edge=np.clip(w*.195,.08,1.)
    fade=smooth((d-z[t:u,l:r])/(edge*(.52+.48*coverage)))
    alpha=np.minimum(.984,strength*fade*coverage*(1.27-.27*coverage))
    dx=(s[:,:,1]-.5)*2.*mirror
    dy=(s[:,:,2]-.5)*2.
    lit=np.clip(.48+.41*((b-a)*dx+(a+b)*dy),.12,1.1)*(.40+.92*s[:,:,3])
    shade=np.array([.64,.508,.395],F)+(abs(dye)-1.)*np.array([.159,.246,.284],F)
    piece=rgb[t:u,l:r]
    piece+=alpha[...,None]*(shade*lit[...,None]-piece)


def paint(frame):
    name='1-f%03d'%frame
    path=STAGE/'decay'
    shots,library=clouds()
    rgb=cv.imread(str(path/(name+'.png')),cv.IMREAD_COLOR_RGB)
    assert rgb.shape==(HEIGHT,WIDTH,3)
    sample=shots[frame]
    if sample:
        time=frame/24.
        axis=normalize(np.array([.65-.097*time,-1.,.37+.019*time],F))
        right=normalize(np.cross([0.,0.,1.],axis)).astype(F)
        up=np.cross(axis,right)
        basis=np.stack([right,up,axis],axis=1)
        center=np.array([0.,-.33,2.32-1.51*np.clip((time-3.83)/1.51,0.,1.)],F)
        px=F(WIDTH/(17.8-.19*time))
        def project(q):
            return (q-center)@basis*np.array([px,-px,1.],F)+np.array([511.5,319.5,0.],F)
        plane=(-.003*4.**-1*WIDTH/px-center[2])
        dy=(319.5-np.arange(HEIGHT,dtype=F)[:,None])/px
        z=np.broadcast_to((plane-dy*up[2])/axis[2],(HEIGHT,WIDTH)).copy()
        with np.load(path/(name+'.npz')) as mesh:
            raster(project(mesh['pos']),mesh['tri'],z)
        rgb=(rgb.astype(F)/255.)**2.2
        for puff in sample:
            layer(rgb,z,puff,library,project,px)
        rgb=np.rint(255.*np.clip(rgb,0.,1.)**(1./2.2)).astype('u1')
    cv.imwrite(str(OUT/('dust%03d.png'%frame)),rgb[:,:,::-1],[cv.IMWRITE_PNG_COMPRESSION,1])
    return frame,len(sample)


def film():
    ffmpeg=next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    result=STAGE/'Dust-study.mp4'
    tmp=STAGE/'pending-Dust.mp4'
    subprocess.run([str(ffmpeg),'-v','error','-y','-framerate','24','-i',str(OUT/'dust%03d.png'),
                    '-frames:v','168','-vf','format=yuv420p','-c:v','libx264','-crf','16','-preset','slow',
                    '-threads','8','-movflags','faststart',str(tmp)],check=True,creationflags=subprocess.CREATE_NO_WINDOW)
    tmp.replace(result)
    print('Completed',result)


if __name__=='__main__':
    args=argparse.ArgumentParser()
    args.add_argument('frames',nargs='*',type=int)
    args.add_argument('--film',action='store_true')
    args.add_argument('--threads',type=int,default=5)
    flags=args.parse_args()
    assert flags.film or flags.frames,'Select frame numbers or --film'
    OUT.mkdir(exist_ok=True,parents=True)
    with ProcessPoolExecutor(max_workers=flags.threads) as pool:
        for i,n in pool.map(paint,range(168) if flags.film else flags.frames):
            print('Frame',i,'clouds',n,flush=True)
    if flags.film: film()
