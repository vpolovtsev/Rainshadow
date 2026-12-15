"""[FICTIONAL] Bake the two passages of an animated blade over cab glass.

The centres come from cab.py. Each column holds the first and last touch
during a half stroke. The lower strip records a second touch near the hinge. The return follows those same moments in reverse.
Run with NumPy, Pillow and SciPy, then run pipeline/column/showers.gd.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter1d

WORK = Path('.work/rain48')
RIGS = {
    91: (1.728, -1.359, .395, .91, .0, .724, .618),
    92: (2.152, -3.237, .413, 1.052, .041, .918, .750),
    93: (1.994, -2.460, .296, .875, .0, .898, .774),
}
WIDTH, HEIGHT = 768, 512
SAMPLES = 1025


def axes(rig):
    _, _, tilt, width, rake, _, _ = rig
    x = np.array([1., .0, rake/width])
    x /= np.linalg.norm(x)
    n = np.cross(x,[0.,1.,tilt])
    n /= np.linalg.norm(n)
    return np.stack([x, np.cross(n,x), n])


def point(rig, x, h, d):
    y, z, tilt, width, rake, _, _ = rig
    return np.array([x*width, y+h, z+tilt*h+rake*x-d])


def move(rig, points, fraction):
    _, _, _, _, _, swing, turn = rig
    frame = axes(rig)
    motor = point(rig,.78,-.018,.055)
    joint = point(rig,.485,.098,.058)
    def rotate(v, angle):
        c, s = np.cos(angle*fraction), np.sin(angle*fraction)
        return v @ frame.T @ np.array([[c,-s,0.],[s,c,0.],[0.,0.,1.]]) @ frame
    return motor + rotate(joint-motor, swing) + rotate(points-joint,turn)


def contact_map(key, rig):
    y, z, tilt, width, rake, _, _ = rig
    frame = axes(rig)
    glass = point(rig,.0,.0,.0)
    span = np.array([width*1.19,.704])
    grid = np.mgrid[:HEIGHT,:WIDTH][::-1].transpose(1,2,0)
    centers = ((grid+.5)/[WIDTH,HEIGHT])*span - [.0,.026]
    # Project onto the nominal slope of the painted windshield.
    delta = np.dstack([centers, centers[:,:,1]*tilt + rake*centers[:,:,0]/width])
    sample = delta @ frame[:2].T
    a = point(rig,.168,.084,.035)
    b = point(rig,.865,.113,.035)
    first = np.ones((HEIGHT,WIDTH))
    last = np.zeros_like(first)
    nearest = np.full_like(first,1.)
    across = np.zeros_like(first)
    counts = np.zeros_like(first)
    parting = np.full_like(first,-1.)
    next_touch = np.full_like(first,-1.)
    repeated = 0
    for phase in np.linspace(.0,1.,SAMPLES):
        t = .5-.5*np.cos(np.pi*phase)
        ends = move(rig,np.stack([a,b]),t)-glass
        # Convert the two endpoints to rows, then look only within the
        # narrow band crossed by the blade. The endpoints are round.
        v, w = ends @ frame[:2].T
        chart = (sample[0,:,0]-v[0])/(w[0]-v[0])
        intercept = v[1] + np.clip(chart,.0,1.)*(w[1]-v[1])
        step = sample[1,0,1]-sample[0,0,1]
        center = ((intercept-sample[0,:,1])/step).astype(int)
        rows = center[None,:] + np.arange(-28,29)[:,None]
        columns = np.broadcast_to(grid[0,:,0],rows.shape)
        rows = np.clip(rows,0,HEIGHT-1)
        idx = rows, columns
        relative = sample[idx]-v
        u = np.clip((relative @ (w-v))/np.dot(w-v,w-v),.0,1.)
        gap = np.linalg.norm(relative-u[:,:,None]*(w-v),axis=2)
        closer = gap < nearest[idx]
        near = gap<=.014
        resume = near & (counts[idx] > .0) & (phase-last[idx] > 1.5/(SAMPLES-1))
        repeated += int(np.count_nonzero(resume & (parting[idx]>=.0)))
        parting[idx] = np.where(resume,last[idx],parting[idx])
        next_touch[idx] = np.where(resume,phase,next_touch[idx])
        first[idx] = np.where(near,np.minimum(phase,first[idx]),first[idx])
        last[idx] = np.where(near,np.maximum(phase,last[idx]),last[idx])
        counts[idx] += near
        nearest[idx] = np.minimum(nearest[idx],gap)
        across[idx] = np.where(closer,u,across[idx])
    touched = counts>0
    holes = np.rint((last-first)*(SAMPLES-1))+1-counts
    print(key,'area',round(touched.mean(),4),'two contacts',int((holes>2).sum()),'longest break',round(float(holes.max()),2))
    assert touched.mean()>.076 and repeated==0
    multi = parting>=.0
    parting = np.where(multi,parting,last)
    next_touch = np.where(multi,next_touch,first)
    samples = np.where(multi, (parting-first)+(last-next_touch),last-first)
    assert abs((samples*(SAMPLES-1)+1+multi)[touched]-counts[touched]).max()<.01
    # Extend timing outside the mask to keep filtering valid at its rim.
    extend = tuple(distance_transform_edt(~touched,return_distances=False,return_indices=True))
    cover = np.clip((.014-nearest)*596.+.5,.0,1.)
    rng = np.random.default_rng(4620+key)
    bands = np.clip(.48+gaussian_filter1d(rng.normal(size=WIDTH),.95)*.35,.0,1.)
    drag = np.interp(across,np.linspace(0.,1.,WIDTH),bands)
    initial = np.dstack([first[extend],parting[extend],cover,drag])
    extra = np.stack([next_touch,last],axis=2)
    # Keep the extra channel sparse. A separate contact is only
    # evaluated within a small strip around the actual motor.
    again = np.dstack([extra[extend],multi.astype(float),drag])
    again[~multi] = 0.
    return np.vstack([initial,again])


if __name__ == '__main__':
    WORK.mkdir(parents=True,exist_ok=True)
    atlas = np.hstack([contact_map(k,v) for k,v in RIGS.items()])
    assert np.isfinite(atlas).all()
    Image.fromarray(np.rint(255.*atlas).astype('uint8')).save(WORK/'sweep.png')
