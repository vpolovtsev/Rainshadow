"""[FICTIONAL] Bake a clear-air table for the Rainshadow valley camera.

The axes are relative bearing, elevation of the ray and height of the sun.
Only the first scattering event is integrated. The sky shader adds diffuse
fill, the cloud layers, the solar disc and the low-light response.
"""
import argparse
from pathlib import Path

import cv2
import numpy as np

OUT = Path(__file__).resolve().parents[2]/'assets/sky'
W, H, S = 96, 64, 96
# [FICTIONAL] Artistic scale, colours and optical coefficients in kilometres.
R = 6360.
TOP = 96.
RAY = np.array([.00563, .01311, .03191], 'f')
DUST = np.array([.00387, .00374, .00359], 'f')
BAND = np.array([.00077, .00208, .00015], 'f')
STAR = np.array([19.81, 19.19, 18.06], 'f')


def smooth(t):
    x=np.clip(t,0.,1.)
    return x*x*(3.-2.*x)


def span(base, mu):
    c=base*mu
    return np.sqrt(c*c+(R+TOP-base)*(R+TOP+base))-c


def layers(height):
    h=np.maximum(.0,height)
    return np.stack((np.exp(h/-8.05),np.exp(h/-1.36),
                     np.exp(-.5*((h-24.9)/7.79)**2)),axis=-1).astype('f')


def sunlight():
    # Intersections tangent to the lower surface have the longest path.
    # Sample them densely and resolve a short transition at the shadow edge.
    h=(np.linspace(0.,1.,320)**2*TOP)[:,None]
    a=np.linspace(-.5,1.,640)
    y=(a*abs(a))[None]
    q=R+h
    step=span(q,y)
    k=np.linspace(.0,1.,141)**2
    column=np.empty((*step.shape,3),'f')
    for j in range(0,len(q),16):
        row=slice(j,j+16)
        dist=step[row,:,None]*((k[1:]+k[:-1])*.5)
        alt=np.sqrt(q[row,:,None]**2+dist*(2.*(q[row]*y)[...,None]+dist))-R
        column[row]=(layers(alt)*(step[row,:,None]*np.diff(k))[...,None]).sum(axis=-2)
    air=column@np.stack((RAY,DUST,BAND))
    below=-np.sqrt(1.-(R/q)**2)
    split=smooth((y-below+.0046)/.0092)
    return (np.exp(-air)*split[...,None]).astype('f')


def lightfield():
    lut=sunlight()
    def trans(h,mu):
        x=(np.sign(mu)*np.sqrt(abs(mu))+.5)*((lut.shape[1]-1)/1.5)
        y=np.sqrt(np.maximum(h,.0)/TOP)*(lut.shape[0]-1)
        return cv2.remap(lut,np.float32(x),np.broadcast_to(y,x.shape).copy().astype('f'),
                         cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
    # The observer is just above the valley floor. Each row shares a
    # path through the local layers for all relative bearings.
    q=R+.13
    mu=np.linspace(0.,1.,H)**2
    edge=span(q,mu)[:,None]*(np.linspace(.0,1.,85)**2)[None]
    step=np.diff(edge,axis=1)
    dist=.5*(edge[:,1:]+edge[:,:-1])
    h=np.sqrt(q*q+dist*(2.*q*mu[:,None]+dist))-R
    density=layers(h)*step[:,:,None]
    tau=density@np.stack((RAY,DUST,BAND))
    transmission=np.exp(-np.cumsum(tau,axis=1)+tau*.5)
    gas=(transmission*density[:,:,:1]*RAY).astype('f')
    mist=(transmission*density[:,:,1:2]*DUST*.919).astype('f')
    cosine=np.cos(np.linspace(.0,np.pi,W))[None,:]
    # The last component is sunlight reaching the lower cloud shelf.
    field=np.zeros((S,H,W,4),'f')
    for row,a in enumerate(np.linspace(-.5,1.,S)):
        solar=a*abs(a)
        aligned=solar*mu[:,None]+np.sqrt((1.-solar**2)*(1.-mu[:,None]**2))*cosine
        sky_y=(q*solar+dist[:,None,:]*aligned[...,None])/(R+h[:,None,:])
        through=trans(h.reshape(-1,1),sky_y.transpose(0,2,1).reshape(-1,W)).reshape(H,-1,W,3)
        molecular=.0596831*(1.+aligned**2)
        g=.764
        forward=(1.-g*g)*.07957747/(1.+g*g-2.*g*aligned)**1.5
        scatter=np.einsum('hjwc,hjc->hwc',through,gas)*molecular[...,None]
        scatter+=np.einsum('hjwc,hjc->hwc',through,mist)*forward[...,None]
        field[row,:,:,:3]=scatter*STAR
        beam=trans(np.array([[1.83]]),np.array([[solar]]))[0,0]
        field[row,:,:,3]=beam@[.39,.48,.13]
    if not np.all(np.isfinite(field)) or np.min(field)<.0: raise ValueError('Invalid radiance')
    return field.astype('<f2')


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--out',type=Path,default=OUT)
    dest=p.parse_args().out
    dest.mkdir(parents=True,exist_ok=True)
    cv2.setNumThreads(1)
    field=lightfield()
    field.tofile(dest/'air.bin')
    for idx in [9,14,19,23,26,31,36,41,48,56,72,90]:
        v=-.5+1.5*idx/(S-1)
        print('solar %6.3f'%(v*abs(v)),np.round(field[idx,16,0].astype('f'),4),
              np.round(field[idx,32,48,:3].astype('f'),4))


if __name__=='__main__':
    main()
