"""[FICTIONAL] Cased earphones, cushions, wire yokes and a flexible boom."""
from math import pi,cos,sin
import numpy as np
from headwear_parts import (X,Y,Z,TAU,CORD,CUSHION,CASE,HARD,FRAME,BRIGHT,
                           FOAM,STEM,unit,curve,oval,pipe,boss,tubular,
                           roundbox,bolt)


def cup(c,side,n):
    s=side
    height=[1842.,1844.,1841.,1843.][n]
    scale=[1.,1.03,.991,.974][n]
    cx=-3.64
    center=np.array([cx+s*90.,height,-10.])
    out=unit([s,-.084,.037])
    f=unit(np.cross(out,Y)*s)
    u=unit(np.cross(f,out)*s)
    slope=[.201,.117,.232,.089][n]
    f,u=f*cos(slope)-u*sin(slope),u*cos(slope)+f*sin(slope)
    def p(x,y,z):
        return center+out*x+u*y+f*z

    # Soft compressed skirt behind a thinner welt. Close the inside around
    # the ear. A pair of shallow folds break up the inflated edge.
    a=np.arange(32)*TAU/32.
    z,y=oval(32,.821).T
    y*=50.1*scale
    z*=40.6*(1.-.0019*y)*scale
    base=z[:,None]*f+y[:,None]*u
    rings=[]
    for i,(x,t) in enumerate([(-11.,.619),(-14.,.766),(-14.95,.841),
            (-9.56,.97),(-5.,1.),(.19,.97),(3.,.894),(4.,.879)]):
        fold=.43*np.sin(15.*a+s*n)+.58*np.cos(11.*a+.31*i+n)
        press=abs(z*.012)+.062*np.maximum(.0,y)
        rings.append(center+(x+press+fold)[:,None]*out+base*(t+.01*fold)[:,None])
    pipe(c,rings,CUSHION)
    path=center+.91*out+base*.97
    tubular(c,np.vstack([path,path[0]]),1.39,HARD,.97,out,6,False)
    # Slightly tapered, asymmetrical cups with a gasket at the parting line.
    steps=[(1.,.911),(2.5,.968),(6.,.957),(7.,.913),(14.,.91),(22.,.84),
           (27.,.764),(31.,.63),(33.,.513),(34.16,.337),(34.48,.251)]
    layers=[]
    for x,k in steps:
        t=x/34.
        layer=p(x,-t*t*2.,t*t*[.0,-3.,4.,-1.][n])
        taper=.87+.139*(1.-t)
        contour=u*(y*k)[:,None]+f*(z*k*taper)[:,None]+out*(.0011*z*y*t)[:,None]
        layers.append(layer+contour)
    pipe(c,layers,CASE)
    path=layers[3]+base*.019
    tubular(c,np.vstack([path,path[0]]),1.16,HARD,.854,out,6,False)
    point=p(34.78,-.91,[.0,-3.,4.,-1.][n])
    # Moulded inset with a narrow rim and stamped ribs.
    roundbox(c,point,f*16.84,u*12.63,out*3.17,HARD,.914,.48)
    roundbox(c,point+2.41*out,f*13.7,u*9.29,out*1.45,CASE,1.06,.42)
    for j in [-1,0,1]:
        roundbox(c,point+out*3.87+u*(j*3.53),f*(9.1-1.81*abs(j)),u*.699,out*.785,FRAME,.97,.42,8)
    # A wire bracket follows the earcup. Its two feet end at separate
    # pivots. The crown attachment sits just behind the tape.
    for v in [-1,1]:
        lug=p(12.,1.,v*34.3)
        boss(c,lug,v*f,u*7.39,out*6.6,[(-1.,.86),(1.7,1.),(5.8,.99),(6.35,.814)],HARD,12)
        elbow=lug+v*f*6.27
        bolt(c,elbow+v*f*.74,v*f,4.43)
        top=p(27.,57.,v*8.84)
        line=curve([elbow,elbow+out*10.-u*.9,p(32.,6.,v*35.),
                    p(31.,23.,v*27.),p(29.,36.,v*16.),p(27.,43.,v*8.47),top],3)
        tubular(c,line,1.75,FRAME,1.21,n=9)
        tubular(c,line[-7:],2.67,HARD,1.13,n=8)
    anchor=p(23.,59.,.0)
    roundbox(c,anchor,u*13.,f*17.,out*4.,CASE,1.,.34,16)
    roundbox(c,anchor-u*10.+out*3.4,f*17.21,u*3.51,out*2.79,HARD,.917)
    for a in [-1,1]:
        bolt(c,anchor+u*2.+out*4.48+f*(a*10.),out,2.96)
    # Behind each cup a wrapped lead dips under the binding.
    wire=curve([p(5.,-12.,-33.),p(5.,-10.,-47.),p(9.,2.,-58.),
                p(14.,29.,-64.),p(9.,37.,-73.),p(-9.,37.,-79.)],4)
    tubular(c,wire,2.13,CORD,.74,n=7)
    tubular(c,wire[:5],4.,HARD,.75,n=8)

    # Small lower rotary cap. The second pad carries the boom swivel.
    lug=p(26.,-23.,-6.)
    axis=unit(out-u*.47)
    boss(c,lug,axis,u*7.,f*7.,[(-2.,.87),(2.,1.),(3.,1.),(4.,.84)],HARD)
    boss(c,lug+axis*4.,axis,u*5.,f*5.,[(.0,1.),(4.75,.881),(5.,.67)],FRAME,12)
    roundbox(c,lug+axis*9.,u*.64,f*2.43,axis*.44,BRIGHT,1.,.37,8)
    if side==1:
        boom(c,p(17.,-14.,24.),n)
    else:
        bolt(c,p(24.,-8.,23.),unit(out+f*.53),4.)


def boom(c,swivel,n):
    # Flexible stem anchored to a swivel on the near shell. The return
    # cable and foam share a displacement field weighted by arc length.
    z=[.0,-6.,-1.8,5.][n]
    boss(c,swivel,X,Z*11.6,Y*11.6,[(-4.,.88),(.0,1.),(10.,1.),(14.,.839)],HARD,18,1.)
    boss(c,swivel+13.*X,X,Z*8.,Y*8.,[(0.,.76),(1.92,1.),(2.3,.93)],CASE,16,1.)
    bolt(c,swivel+X*15.2,X,4.41)
    base=swivel+X*6.+Z*3.
    path=curve([base,base+[.11,-3.,15.],base+[-2.,-6.45,31.],
                [103.,1806.,91.+z],[89.,1802.,118.+z],[64.,1797.,139.+z],
                [41.,1793.+n,149.+z],[26.,1791.+n,151.+z]],4)
    tubular(c,path[:8],4.28,HARD,.861,n=9)
    tubular(c,path[6:],2.33,STEM,1.,n=9)
    cable=path[6:-1].copy()
    cable[:,1]-=3.63+np.sin(np.linspace(.0,pi,len(cable)))*1.593
    cable[0]=path[6]
    cable[-1]=path[-2]
    tubular(c,cable,1.02,STEM,.72,n=6)
    # Ridged socket sleeve on each side of the gooseneck.
    for where in [7,8,10,11,18,19,22]:
        tangent=unit(path[where+1]-path[where-1])
        across=unit(np.cross(tangent,Y))
        fast=unit(np.cross(tangent,across))
        width=4.33 if where<12 else 3.32
        center=path[where]
        boss(c,center,tangent,across*width,fast*width,[(-1.,.84),(-.69,1.),(.99,.96)],STEM,10,1.,1.2)
    tangent=unit(path[-1]-path[-3])
    across=unit(np.cross(tangent,Y))
    up=unit(np.cross(across,tangent))
    tip=path[-1]
    boss(c,tip,tangent,across*5.34,up*5.34,[(-13.,.68),(-10.,1.),(-6.,1.)],STEM,12,1.)
    radius=[9.2,8.3,9.91,9.13][n]
    steps=[(-9.6,.61),(-8.7,.84),(-6.5,.953),(-3.,.991),(4.,1.),
           (8.,.947),(10.43,.837),(12.3,.643),(13.15,.407),(13.45,.211)]
    steps=[(1.39*x,y) for x,y in steps]
    boss(c,tip,tangent,across*radius,up*radius,steps,FOAM,24,.926)
