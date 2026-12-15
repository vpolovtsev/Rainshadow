"""[FICTIONAL] Crown, folded bindings and a separate fit for each wearer.

Coordinates are relative to the same Y-up artist chart as the face.
The elastic pulls the cover in and the folds spread out above the edge.
"""
from math import pi
import numpy as np
from headwear_parts import (Y,TAU,COVER,BAND,LINER,SEAM,CORD,WEB,PATCH,
                            ribbon,tubular,skin,unit,roundbox)
from rig import smooth


def outer(a,t,n):
    sn,cs=np.sin(a),np.cos(a)
    side=np.abs(sn)
    rim=1886.+8.*cs-24.*np.minimum(.0,cs)**2
    rim+=side**4*[13.,7.,10.,17.][n]+[1.,4.,.0,1.][n]+1.6*np.sin(a*3.+n)
    crown=[2016.,2032.,2027.,2020.][n]
    rise=crown-122.-rim
    angle=t*pi*.5
    width=[111.5,117.,115.,109.][n]
    # Diagonal creases open into a soft ridge shortly before the hem.
    belt=.817+.009*np.sin(5.*a+n)-.008*cs
    pucker=.58*np.sin(21.*a+1.6*t+n)+.43*np.sin(38.*a-4.*t-.5)
    pucker+=.27*np.cos(17.*a-15.*t-1.7*sn)
    surface=pucker*(.45+1.67*smooth((t-.63)/.24))*smooth(t/.43)
    surface+=.641*np.cos(7.*a+6.*t+.4*n)*np.sin(t*pi)
    surface+=np.exp(-((t-belt-.089)/.061)**2)*1.52
    surface-=np.exp(-((t-belt)/.052)**2)*2.34
    for i,(base,skew,point) in enumerate([(.13,.45,.49),(-.96,-.47,.53),
            (1.76,-.4,.4),(2.31,.08,.381),(-1.81,.46,.57),(-2.93,.4,.65)]):
        step=.76+.21*np.sin(i+n)
        d=((a-base-.041*n+skew*(t-point)+.031*np.sin(15.*t+i)+pi)%TAU-pi)/.044
        taper=np.exp(-((t-point)/.257)**2)*smooth(t/.35)
        surface+=step*taper*(1.13*np.exp(-((d-1.28)/1.37)**2)-1.24*np.exp(-d*d))
    radius=np.sin(angle)*(1.+.021*np.sin(2.*angle))
    depth=140.+[.0,-1.,2.3,-.4][n]
    x=-3.48+(radius*width+surface)*sn
    z=-1.47+(radius*depth+surface)*cs
    y=crown-122.*(1.-np.cos(angle))-rise*t*t+surface*np.cos(angle)
    # A very short overhang in front and a tighter rolled hem at the back.
    z+=6.37*np.maximum(.0,cs)**12*smooth((t-.907)/.093)
    return np.stack(np.broadcast_arrays(x,y,z),axis=-1)


def normal(a,t,n):
    tangent=outer(a+.002,t,n)-outer(a-.002,t,n)
    slope=outer(a,t+.001,n)-outer(a,t-.001,n)
    return unit(np.cross(slope,tangent))


def at(a,t,n,extra):
    return outer(a,t,n)+normal(a,t,n)*extra


def crown(c,n):
    theta=np.linspace(-pi,pi,81)
    t=np.r_[.006,.089,.17,.258,.335,.401,.469,.536,.598,.65,.704,.745,
            .773,.8,.823,.852,.899,.932,.956,.981,1.]
    a=theta[None,:]
    h=t[:,None]
    cover=outer(a,h,n)
    # A radial unwrapping leaves no converging UV seam over the forehead.
    uv=np.stack([.25+.236*np.sin(a)*h,.25+.236*np.cos(a)*h],axis=2)
    skin(c,cover,uv,COVER,.994,True)
    # The innermost ring projects to a single point at the crown.
    i=len(c.v)-cover.shape[0]*cover.shape[1]
    center=len(c.v)
    c.v.append((outer(.0,.0,n)*.001).tolist())
    c.t.append([.25,.25])
    c.c.append(.994)
    c.w.append({'Head':1.})
    c.f.extend([(center,i+j,i+j+1) for j in range(len(theta)-1)])
    c.finish_tags.append((center,center+1,COVER))
    # A visible cloth return wraps a thin rubber lip. The padded interior
    # continues up to the top of the wearer's head.
    direction=unit(np.stack([np.sin(theta),np.zeros_like(theta),np.cos(theta)],1))
    brim=cover[-1]
    line=brim-direction*3.+Y*.37
    tubular(c,line,3.83,CORD,.91,Y,12,False)
    liner=np.stack([brim-direction*5.-Y*1.47,brim-direction*11.,
                    brim-direction*15.+Y*3.,brim-direction*18.+Y*16.,
                    outer(theta,.68,n)-direction*14.,outer(theta,.413,n)-direction*11.])
    u=np.stack(np.meshgrid(np.linspace(.0,1.,len(theta)),np.linspace(0.,1.,len(liner))),axis=2)
    skin(c,liner,u,LINER,.8,True)
    # Welt through both shoulders of the crown, front edge to back edge.
    for sign in [-1,1]:
        h=np.linspace(.999,.032,28)
        a=sign*(.461+.104*(1.-h)+.07*np.sin(3.3*h+n))
        b=sign*(pi-.601-.076*np.sin(2.7*h+n))
        a=np.r_[a,b[::-1]];h=np.r_[h,h[::-1]]
        line=outer(a,h,n)
        normals=normal(a,h,n)
        ribbon(c,line+normals*.758,[6.9,9.,6.,8.][n],normals,SEAM,.94,1.51)
    # The narrow band slopes up over the earphones. A folded marker sits
    # on one temple, where a second length of webbing covers the splice.
    t=.817+.009*np.sin(5.*theta+n)-.008*np.cos(theta)
    out=normal(theta,t,n)
    p=outer(theta,t,n)+out*3.21
    width=[18.,23.,14.,21.][n]
    ribbon(c,p,width,out,BAND,1.,4.19,True)
    for i in [-1,1]:
        a=.848*i
        t=.817+.009*np.sin(5.*a+n)-.008*np.cos(a)
        n0=normal(a,t,n)
        x=unit(np.cross(Y,n0))
        y=unit(np.cross(n0,x))
        pt=outer(a,t,n)+n0*5.17
        roundbox(c,pt,x*21.,y*(width*.5+3.9),n0*2.04,BAND,1.,.24,16)
        if i==(-1 if n in [0,2] else 1):
            roundbox(c,pt+n0*2.27,x*15.7,y*5.1,n0*.91,PATCH,.96,.249,16)
        else:
            ribbon(c,[pt-y*15.+n0,pt-y*10.+n0*3.,pt+y*10.+n0*3.,pt+y*14.+n0],
                   13.,n0,WEB,.914,1.8)
    # A folded keeper at the back. Both sides tuck beneath the elastic
    # while the short turned ends overlap just below the lower stitch.
    span=[.278,.221,.273,.302][n]
    a=pi+np.linspace(-span,span,15)
    p=outer(a,.922,n)
    out=normal(a,.922,n)
    ribbon(c,p+out*2.21,19.6,out,SEAM,.911,2.52)
    for i in [-1.,1.]:
        a0=pi+i*span*.517
        h=np.array([.718,.731,.748,.765,.792,.834,.864,.881,.916,.951,.967,.962,.942])
        lifts=np.array([.21,1.58,2.71,5.87,7.12,7.61,6.71,5.91,5.42,5.53,4.72,2.22,1.1])
        a=a0+np.linspace(.008,-.008,len(h))*i
        if n==1 and i<.0: a-=.062
        v=normal(a,h,n)
        q=outer(a,h,n)+v*lifts[:,None]
        ribbon(c,q,[16.1,19.,14.,21.][n],v,WEB,.96,2.7)
        normal0=normal(a0,.827,n)
        mark=at(a0,.827,n,9.38)
        width=unit(np.cross(Y,normal0))*[6.,7.,5.,8.][n]
        roundbox(c,mark,width,Y*4.27,normal0*.825,PATCH,.739,.28)
    return brim
