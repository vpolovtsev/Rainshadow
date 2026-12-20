"""[FICTIONAL] Fit four CMU upper-body takes to the patrol artists' rigs.

The capture pairs, rate and credits are in reference/patrol/SOURCES.txt.
The driving actors mime a wheel from standing. Use the pelvis as a heading
reference, not as a seat position. Keep independent lower back, chest and
head signals and the two changes in reach. The game solves elbows, wrists
and feet for actual support points on each model.
"""
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation

from cmu import read, apply
from rig import OUT, smooth


def section(take,first,last,lookout):
    p,r=read(take)
    assert last<=len(p['root'])
    cut=slice(first,last)
    frame=r['root'][cut]
    heading=np.median(np.unwrap(np.arctan2(frame[:,0,2],frame[:,2,2])))
    level=Rotation.from_euler('y',-heading).as_matrix()

    def curves(bone,weight,limit):
        raw=Rotation.from_matrix(level@r[bone][cut]).as_euler('YXZ')
        a=np.unwrap(raw,axis=0)
        a=gaussian_filter1d(a,3.2 if lookout else 2.5,axis=0)
        # The ASF basis faces +Z. Turn it about Y to match the game.
        a=(a-np.median(a,axis=0))*[1.,-1.,-1.]
        bounds=np.array(limit)
        return bounds*np.tanh(a*weight/bounds)

    if lookout:
        lower=curves('lowerback',[.21,.147,.38],[.132,.067,.089])
        torso=curves('thorax',[.303,.221,.33],[.222,.104,.143])
        gaze=curves('head',[.746,.527,.555],[1.093,.328,.229])
    else:
        lower=curves('lowerback',[.191,.123,.176],[.054,.03,.026])
        torso=curves('thorax',[.281,.207,.267],[.088,.046,.047])
        gaze=curves('head',[.68,.473,.604],[.437,.233,.137])
    # Preserve the individual shifts of both arms against the chest.
    # Use them as small changes in elbow direction, not as hand targets.
    elbows=[]
    for hand in ['l','r']:
        vec=p[hand+'radius'][cut]-p[hand+'clavicle'][cut]
        body=apply(r['thorax'][cut].transpose(0,2,1),vec)
        light=body[:,2]+.312*body[:,1]
        elbows.append(np.tanh(gaussian_filter1d((light-np.median(light))*6.,4.)))
    root=(p['lhipjoint'][cut]+p['rhipjoint'][cut])*.5
    lift=p['thorax'][cut,1]-root[:,1]
    lift=gaussian_filter1d(lift-np.median(lift),4.)
    # Heading, pitch, roll, then one weight shift per channel. Downsample
    # only after band-limiting and retargeting the original 120 Hz data.
    signal=np.stack([np.c_[lower,elbows[0]],np.c_[torso,elbows[1]],
                     np.c_[gaze,np.tanh(lift*18.)]],axis=1)[::2]
    if lookout:
        # The original looks over the shoulder in a deep crouch. A
        # helmet in the raised seat needs more time around the fastest
        # turn. Stretch every channel together, keeping both extremes.
        from scipy.ndimage import maximum_filter1d
        from scipy.interpolate import CubicSpline
        speed=np.abs(np.diff(signal[:,2,0]))
        stride=maximum_filter1d(np.maximum(1.,speed/.068),size=7)
        seconds=np.r_[0.,np.cumsum(gaussian_filter1d(stride,2.2))]
        signal=CubicSpline(seconds,signal)(np.linspace(0.,seconds[-1],round(seconds[-1])+1))
    return signal


def loop(cuts,seconds):
    overlap=round(seconds*60.)
    t=smooth(np.linspace(0.,1.,overlap))[:,None,None]
    rows=[]
    for i,part in enumerate(cuts):
        previous=cuts[i-1]
        assert len(part)>2*overlap
        rows.extend([(1.-t)*previous[-overlap:]+t*part[:overlap],part[overlap:-overlap]])
    result=np.concatenate(rows)
    # Include the wrap to check the two edges of every dissolve.
    delta=np.roll(result,-1,axis=0)-result
    assert np.isfinite(result).all()
    print(len(result),'frames. Peak changes at 60 Hz',
          np.max(np.abs(delta),axis=0).round(4).tolist())
    assert np.max(np.abs(delta[:,:,:3]))<.086
    return result


def build(path=OUT/'motorists.tres'):
    drive=loop([section('79_76',87,1192,False),section('80_38',299,2330,False)],.81)
    guard=loop([section('77_04',15,864,True),section('139_03',161,943,True)],.684)
    with path.open('w',encoding='ascii',newline='\n') as f:
        f.write('[gd_resource type="Resource" format=3]\n\n[resource]\n')
        for name,data in [('driver',drive),('lookout',guard)]:
            values=','.join('%.7g'%v for v in data.ravel())
            f.write('metadata/%s = PackedVector4Array(%s)\n'%(name,values))


if __name__=='__main__':
    build()
