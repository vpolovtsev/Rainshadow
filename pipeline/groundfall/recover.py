# [FICTIONAL] Shoulder disturbances from DeCIMo. Artist timing, compression
# and mirrored responses convert controlled balance exercises into game gestures.
"""python -B pipeline/groundfall/recover.py, c3d 0.6.0, scipy and numpy."""
import os
import sys
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d

ROOT = Path(__file__).resolve().parents[2]
CACHE = Path(os.getenv("RAINSHADOW_FALLS",ROOT/'.work/fall94'))
sys.path.insert(0,str(CACHE/'c3d-0.6.0-py3-none-any.whl'))
import c3d

TRIAL = CACHE/'decimo/Push-Recovery-OpenSource/S0_NI'
# 0 to 180 degrees of perturbation in 45 degree increments. The middle
# samples move forward. Each row contains a different measured performance.
TAKES = ('PL0_1','PL45_2','PL90_1','PL135_2','PL180_1',
         'PM0_1','PM45_1','PM90_2','PM135_1','PM180_1',
         'PH0_2','PH45_1','PH90_2','PH135_1','PH180_1')
TIME = np.arange(91)/60.
HZ = 200


def smooth(x):
    x = np.clip(x,.0,1.)
    return x*x*(3.-2.*x)


def inv(q):
    return q.swapaxes(-1,-2)


def orientation(x):
    # Orthogonal fit of the four reference markers of each segment.
    # Do not infer chest roll directly from the height of the hands.
    ref = x[:21].mean(0)
    u,_,vt = np.linalg.svd(inv(x-x.mean(1,keepdims=True)) @ (ref-ref.mean(0)))
    u[:,:,2] *= np.sign(np.linalg.det(u@vt))[:,None]
    return u @ vt


def limit(values,cap):
    norms = np.maximum(1.e-6,np.linalg.norm(values,axis=1,keepdims=True))
    return values*(cap*np.tanh(norms/cap)/norms)


def read(name):
    src = TRIAL/name
    pulse = np.loadtxt(src/'CSV_export/ForceSensor.csv',delimiter=',')
    with (src/(name+'.c3d')).open('rb') as f:
        reader = c3d.Reader(f)
        assert reader.point_rate==HZ
        names = [s.strip() for s in reader.point_labels]
        points = np.array([x[:,:4].copy() for _,x,_ in reader.read_frames()])
    # Synchronize only. Neither the source force nor the absolute laboratory
    # location becomes a setting, an impulse or a damage channel in play.
    assert len(points)==len(pulse)
    peak = int(pulse.argmax())
    window = slice(peak-62,peak+202)
    xyz = points[window][:,:,[1,2,0]].astype(float)*.001
    valid = points[window,:,3]>=0.
    assert len(xyz)==264
    markers = {}
    for label in ('LFWT RFWT LBWT RBWT C7 CLAV STRN T10 LSHO RSHO '
                  'LFHD RFHD LBHD RBHD LHEE LTOE RHEE RTOE').split():
        k = names.index(label)
        assert valid[:,k].all(),label
        markers[label] = gaussian_filter1d(xyz[:,k],2.6,axis=0)
    return markers


def clip(name):
    marks=read(name)
    waist,thorax,head=[np.stack([marks[k] for k in keys.split()],1) for keys in
                       ('LFWT RFWT LBWT RBWT','C7 CLAV STRN T10','LFHD RFHD LBHD RBHD')]
    pelvis,chest,skull=map(orientation,(waist,thorax,head))
    # The arms hang free in the lab. Apply the shoulder translation in
    # rib-cage space, leaving the existing two-hand constraints intact.
    chest_center=thorax.mean(1)
    shoulders=[]
    for k in ('LSHO','RSHO'):
        arm=marks[k]-chest_center
        arm=(inv(chest)@arm[:,:,None])[:,:,0]
        shoulders.append(arm-arm[:21].mean(0))
    loc=waist.mean(1)
    shift=loc-loc[:21].mean(0)
    turns=[Rotation.from_matrix(x).as_rotvec() for x in (pelvis,inv(pelvis)@chest,inv(chest)@skull)]
    # Fit the first full recovery step. The second foot can keep the
    # original support so the formation need not actually change location.
    feet=[]
    for side in ['L','R']:
        heel,toe=marks[side+'HEE'],marks[side+'TOE']
        sole=.54*heel+.46*toe
        foot=sole-sole[:21].mean(0)
        distance=np.linalg.norm(foot[:,::2],axis=1)
        feet.append((distance[30:150].max(),side,heel,toe,foot,distance))
    _,side,heel,toe,foot,distance=max(feet,key=lambda v:v[0])
    peak=distance[30:173].max()
    start=np.argmax(distance[30:]>.037*peak)+30
    end=np.argmax(distance[30:]>.927*peak)+30
    assert 10<end-start<104
    t0=max(22,start-11)
    t1=min(197,end+11)
    # Heel and toe rotation use a separate rocker. The remaining lift
    # is what the lower of the two measured markers contributes.
    heel_y=heel[:,1]-heel[:21,1].mean()
    toe_y=toe[:,1]-toe[:21,1].mean()
    low=np.maximum(.0,np.minimum(heel_y,toe_y))
    pitch=np.arctan2(toe_y-heel_y,.27)
    path=foot[:,::2].copy()
    scale=min(.92,.327/max(.02,np.linalg.norm(path[t1])))
    swing=np.column_stack([path[:,0]*scale,low,path[:,1]*scale,pitch])
    swing[:t0]=0.
    swing[t0:t1]*=smooth((np.arange(t0,t1)-t0)/8.)[:,None]
    swing[t1:]=swing[t1]
    swing[t1:,[1,3]]=0.
    length=np.linalg.norm(swing[t1,::2])
    delta=(np.arange(len(swing))-20.)/HZ
    def sample(values,t=TIME):
        return PchipInterpolator(delta,values,axis=0)(t.clip(delta[0],delta[-1]))
    # Keep the onset of each capture. Relax the COM back over the fixed
    # foot, then reuse the measured swing arc to gather the displaced leg.
    rest=smooth((TIME-.72)/.605)
    envelope=(smooth(TIME/.107)*(1.-rest))[:,None]
    ft=sample(swing)
    back=(TIME-.907)/.368
    arc=sample(swing,delta[t0]+(delta[t1]-delta[t0])*back.clip(.0,1.))
    ft[:,::2]-=arc[:,::2]
    late=back>=.0
    ft[late,1]=arc[late,1]
    ft[late,3]=-arc[late,3]
    mask=np.where(late,back,(TIME-delta[t0])/(delta[t1]-delta[t0]))
    arch=np.clip(4.*mask*(1.-mask),0.,1.)
    ft[:,1]=np.minimum(.103,ft[:,1]+.012*arch)
    ft[:,3]=np.clip(ft[:,3],-.54,.423)*np.minimum(1.,arch*2.31)
    move=sample(shift)
    move[:,1]=np.clip(move[:,1],-.062,.012)-.034*arch
    move[:,::2]=limit(move[:,::2],min(.189,.08+length*.35))
    activity=((mask>.0)&(mask<1.)).astype(float)
    values=[np.column_stack([move*envelope,activity])]
    for turn,cap in zip(turns,(.293,.395,.513)):
        theta=limit(sample(turn),cap)*envelope
        values.append(Rotation.from_rotvec(theta).as_quat(canonical=True))
    for arm in shoulders:
        delta_arm=limit(sample(arm),.058)*envelope
        values.append(np.column_stack([delta_arm,np.zeros(len(TIME))]))
    values.append(ft)
    result=np.stack(values,axis=1)
    assert np.isfinite(result).all() and np.max(np.abs(result[[0,-1],:,:3]))<.00001
    peak_step=np.linalg.norm(np.diff(ft[:,::2],axis=0),axis=1).max()
    assert peak_step<.064
    print('%7s %s %3d to %3d, travel %.3f m, peak %.3f m/frame, shoulder %.3f m'%
          (name,side,start-62,end-62,length,peak_step,np.max(np.abs(result[:,4:6,:3]))))
    return int(side=='R'),result


def bake(path):
    lines=['[gd_resource type="Resource" format=3]','','[resource]']
    labels=[]
    lead=[]
    for name in TAKES:
        boot,values=clip(name)
        track=','.join('%.7g'%v for v in values.ravel())
        lines.append('metadata/'+name+' = PackedVector4Array('+track+')')
        labels.append('"'+name+'"')
        lead.append(str(boot))
    lines.append('metadata/motions = PackedStringArray('+', '.join(labels)+')')
    lines.append('metadata/boots = PackedByteArray('+', '.join(lead)+')')
    path.write_text('\n'.join(lines)+'\n',encoding='ascii',newline='\n')


if __name__=='__main__':
    bake(ROOT/'assets/units/people/recover.tres')
