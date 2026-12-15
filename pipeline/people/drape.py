# [FICTIONAL] The shape, folds and appearance of clothing are authored for the game rig.
"""Overshirt folds and sleeve shells bridging the existing performance joints."""
from math import sin, cos, pi
import numpy as np
from rig import BIND, smooth


def sleeve_shell(c,side,s,n):
    # One uninterrupted cut. Cross-sections, rather than world-space X, own
    # the blend: the cuff opening can't separate from a rotating glove.
    shoulder,elbow,wrist=[BIND[side+k] for k in ('Arm','Elbow','Hand')]
    upper=elbow-shoulder; fore=wrist-elbow
    upper/=np.linalg.norm(upper); length=np.linalg.norm(fore); fore/=length
    phase=1.7*s+n*.64
    profile=[(-.29,.081),(-.256,.097),(-.208,.094),(-.163,.091),(-.138,.086),
        (-.11,.088),(-.094,.083),(-.081,.093),(-.057,.087),(-.039,.091),
        (-.024,.081),(-.010,.089),(.009,.089),(.025,.081),(.046,.088),
        (.064,.085),(.084,.082),(.105,.074),(.127,.078),(.142,.072),
        (.153,.076),(.17,.070),(.18,.071),(.194,.059),(.199,.055),
        (.204,.055),(.214,.053),(.224,.049),(.234,.046),(.24,.044),(.248,.038)]
    rings=[]; groups=[]
    for j,(d,r) in enumerate(profile):
        blend=smooth((d+.091)/.185)
        normal=upper+(fore-upper)*blend; normal/=np.linalg.norm(normal)
        across=np.cross(normal,[0,1,0])*s; across/=np.linalg.norm(across)
        up=np.cross(across,normal)*s
        center=elbow+normal*d
        # Retain fullness on the outer fold as the inner elbow compresses.
        center[1]-=.012*np.exp(-(d/.068)**2)
        bunch=smooth((.211-d)/.058)*smooth((d+.249)/.128)
        ring=[]
        for a in np.linspace(-pi,pi,19)[:-1]:
            tuck=sin(3*a+phase+21*d)+.47*sin(5*a-43*d)+.28*cos(7*a+27*d)
            # A pair of opposed crushes from the bent elbow, softening out
            # towards the cuff. Two different slopes break up concentric rings.
            bias=.025*cos(a+phase)+.009*sin(2*a+phase*.7)
            fold=np.exp(-((d+.046+bias)/.019)**2)-.84*np.exp(-((d+.012+bias)/.014)**2)
            fold+=.87*np.exp(-((d-.078-.027*sin(a+phase))/.023)**2)
            radius=r*(1.+.033*sin(2*a+d*16)+(.086*tuck+.099*fold)*bunch)
            warp=.014*cos(2*a+phase+j*.21)+.012*sin(a+29*d+phase)
            p=center+radius*(cos(a)*across+sin(a)*up)+normal*warp*bunch
            ring.append(p)
        seam=3 if s>0 else 10
        rings.append(ring[seam:]+ring[:seam])
        if d<.12:
            groups.append({side+'Arm':1.-blend,side+'Elbow':blend})
        else:
            turn=smooth((d-length+.054)/.083)
            groups.append({side+'Elbow':1.-turn,side+'Hand':turn})
    # Offset the selvage between sleeves. This is not a pair of mirrored prints.
    # Preserve pitch across the broad upper arm and close gathering at
    # the wrist. Keep space for the original darker panel under the cuff.
    stations=np.asarray(profile)[:,0]
    seam=np.interp(stations,[stations[0],.157,stations[-1]],[0.,.776,1.])
    c.loft(rings,None,-3,.98,False,sections=groups,cut=seam)
    # Turn the shoulder seam under the outer yoke. Keep the whole welt on the
    # upper arm so the edge stays attached as the arm swings behind the body.
    p=rings[3]
    center=np.mean(p,axis=0)
    seam=[q+(q-center)*.029 for q in p]
    c.tape(seam+[seam[0]],.012,side+'Arm',5,.94,upper)
    # Sewn tab at the gathering, recessed on the inside, not a solid sleeve plug.
    for k,mat in [(24,0),(27,5)]:
        center=np.mean(rings[k],axis=0)
        curve=[p+(p-center)*.018 for p in rings[k]]
        c.tape(curve+[curve[0]],.013 if k==24 else .007,groups[k],mat,.87,fore)
    if (s>0)==(n%2==0):
        tab=rings[25][10:16]
        c.tape(tab,.027,groups[25],1,.84,fore)


def overshirt(c,n):
    # Folded blousing above the waist, gradually following the ribcage. The
    # asymmetric lower overhang keeps the belt visible but not the torso seam.
    rings=[]; groups=[]
    for j,(h,w,depth) in enumerate([(1.054,.203,.174),(1.073,.208,.176),(1.084,.218,.183),
            (1.093,.212,.178),(1.115,.223,.187),(1.129,.209,.183),(1.148,.217,.192),
            (1.17,.214,.184),(1.205,.218,.191),(1.262,.229,.191),(1.325,.226,.176),
            (1.428,.211,.169),(1.496,.214,.169),(1.557,.19,.149)]):
        ring=[]
        for a in np.linspace(-pi,pi,33)[:-1]:
            fold=1.+.026*sin(6*a+.71*j+n)+.021*cos(9*a-.39*j)+.016*sin(2*a+n)
            slope=(.007*sin(4*a+j*.41)+.009*cos(a+1.6*n))*min(1.,j*.32)
            ring.append([w*sin(a)*fold,h+slope,-.027+depth*cos(a)*fold])
        rings.append(ring)
        if h<1.167:
            w=smooth((h-1.073)/.088);groups.append({'Hips':1.-w,'Belt':w})
        else:
            w=smooth((h-1.166)/.22);groups.append({'Belt':1.-w,'Chest':w})
    c.loft(rings,None,-2,1.08,False,sections=groups)


def collar(c,n, workwear=False):
    # The collar falls open across the zip. A second layer wraps on a bias,
    # carrying a different pinch point and overlap in each cut.
    s=[-1,1,-1,1][n]; lift=[.005,.012,.021,.009][n]
    rings=[]
    for j,radius in enumerate((.123,.158,.162,.151,.15,.156,.133,.124,.132,.116,.118,.108,.102,.093)):
        ring=[]
        for a in np.linspace(-pi,pi,37)[:-1]:
            u=j/13.
            drape=(.022+.008*u)*cos(a+s*(.44-.51*u))
            r=radius*(1.+.046*sin(4*a+j*.49+n)+.035*cos(6*a-j*.32))
            # Pin the broad front folds at one shoulder. Open a narrower
            # diagonal underfold on the other side of the neckline.
            bias=s*sin(a+.4*n)
            r+=.011*cos(a)*sin(1.44*j+.81*s*a)+.007*sin(2.22*j+3.*bias+n)
            h=1.604+(.151+lift)*u-drape+.011*sin(3*a+j*.24+n)+.016*s*sin(a+u*2.)
            h+=.016*bias*sin(pi*u)+.009*cos(2*a-j*.29+n)
            if workwear:
                # Keep the thinner turned collar below the brim and over the shirt.
                h=1.585+(h-1.604)*.90-.008*cos(a)
                r*=.94-.091*u
            ring.append(np.array([r*sin(a),h,-.017+1.1*r*cos(a)]))
        rings.append(ring)
    c.loft(rings,'Neck',-2,.98,False)
    # Bind the continuous turned edge, not a disconnected stripe across folds.
    edge=[p+[.002*sin(a),.002,.002*cos(a)] for p,a in zip(rings[-2],np.linspace(-pi,pi,37))]
    c.tape(edge+[edge[0]],.009,'Neck',5,.93,(0,1,0))
