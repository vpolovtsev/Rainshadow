"""[FICTIONAL] Fit a pair of curved lid margins to the field cast.

Coordinates are local to the artist's head in mm, with Y down in the
portrait chart. Each moving point has two 3D endpoints. The same blink
value drives the skin, thin turned edges and the lash fans.
"""
from math import sin, cos, pi, sqrt
import numpy as np
from rig import smooth


COUNT = 72
ARC = np.linspace(0., 2.*pi, COUNT, endpoint=False)
# Progress from the inside of the rim out toward the immobile skin.
RUN = np.array([0., .014, .039, .074, .135, .20, .283, .359,
                .424, .471, .505, .576, .658, .761, .873, 1.])


def _loops(faces, points):
    # Welding first removes the UV split in the inherited face.
    left = {(a,b) for tri in faces for a,b in zip(tri,tri[[1,2,0]])}
    boundary = [(a,b) for a,b in left if (b,a) not in left and points[a,1] < 120.]
    pending = dict(boundary)
    if len(boundary) != len(pending):
        raise ValueError('Ambiguous orbit boundary')
    while pending:
        start = min(pending)
        chain = [start]
        while True:
            p = pending.pop(chain[-1])
            if p == start:
                break
            chain.append(p)
        yield np.array(chain)


def _depth(tris, px, py):
    # Keep the shape of the wearer at the brow and cheekbone, interpolating
    # to a clean curved pad over each eye. Find the outermost face in XY.
    values = np.full(px.shape, -200., dtype=float)
    for p, b, c in tris:
        left, right = b-p, c-p
        det = left[0]*right[1]-right[0]*left[1]
        if abs(det) < 1.e-6:
            continue
        a = px-p[0]
        d = py-p[1]
        u = (a*right[1]-d*right[0])/det
        v = (d*left[0]-a*left[1])/det
        z = p[2]+left[2]*u+right[2]*v
        np.maximum(values,z,out=values,where=(u>=-1.e-5)&(v>=-1.e-5)&(u+v<1.00001))
    return values


def _bridge(skin, ids, offset, side):
    # Walk the irregular cut and the regular last ring in angle order.
    xy = skin[ids,:2]*[side,1.] - [35.6,-side*.4]
    angles = np.arctan2((xy[:,1]+.082*xy[:,0])/14.84,xy[:,0]/19.62) % (2.*pi)
    order = np.argsort(angles)
    assert (np.diff(np.r_[order,order[0]]) % len(ids)==(side % len(ids))).all()
    ids = ids[order]
    angles = angles[order]
    i, j = 0, -1
    edge = []
    while i<COUNT or j+1<len(ids):
        a,b = offset+i%COUNT,ids[j]
        if i<COUNT and (j+1==len(ids) or (i+1)*2.*pi/COUNT <= angles[j+1]):
            edge.append((a, offset+(i+1)%COUNT,b))
            i += 1
        else:
            edge.append((a,ids[j+1],b))
            j += 1
    return edge


def _dome(side):
    # Shallow horizontal curve, steeper vertically. The far corner of
    # each opening sits farther back than the return at the nose.
    count = 48
    points = [(0., .0, 102.55)]
    triangles = []
    for j in range(11):
        arc = (j+1)*1.358/11.
        k = len(points)
        for i in range(count):
            a = i*2.*pi/count
            x,y = 18.87*sin(arc)*cos(a),16.*sin(arc)*sin(a)
            points.append((x,y,86.55+16.*cos(arc)-.268*x))
            p=k+i
            q=k+(i+1)%count
            if j:
                triangles.extend([(p,q,p-count),(q,q-count,p-count)])
            else:
                triangles.append((0,p,q))
    surface = np.array(points)
    surface[:,0]=(surface[:,0]+35.6)*side
    surface[:,1]-=.4*side
    return surface,np.array(triangles)[:,::-side]


def _rings(side, source, style):
    u,v = np.cos(ARC),np.sin(ARC)
    upper = v<0.
    # The two margins share their inner and outer canthi and a single
    # closing line. The outer corner curves slightly up toward the ear.
    a = (13.09+.19*side+.16*cos(style*2.9))*u
    span = abs(v)**1.43
    slope = -.1*a+.157*(1.-u*u)*np.sin(a*.29+side*style*.783)
    gap = np.where(upper, -4.57-.26*sin(style*1.6)-side*.127, 2.54+.15*side)
    closed = -.064*a+1.57*(1.-u*u)**1.81
    opened = slope+gap*span
    # The first two rows roll away under the margin. The upper fold
    # eases out as the eye closes, leaving the lower lid almost still.
    top = [-1.09,.18,.96,1.73,2.19,2.61,2.83,2.87,2.67,2.45,2.68,3.02,3.71,4.61,5.55,6.7]
    shut = [-1.21,.11,.88,1.42,1.82,2.11,2.22,2.14,2.07,2.1,2.34,2.67,3.2,3.94,4.52,5.]
    low = [-1.21,.09,.64,1.09,1.38,1.53,1.51,1.39,1.27,1.31,1.39,1.48,1.65,1.86,2.01,2.12]
    f = RUN[:,None]
    w = .5+.5*np.tanh(-v*5.4)
    x = a+(19.62*u-a)*f
    y = opened+(14.84*v-.082*19.62*u-opened)*f
    zskin = _depth(source,(35.6+x)*side,y-.4*side)
    radial = np.hypot(x/19.62,(y+.082*x)/14.84)
    preserve = smooth((radial-.59)/.406) * smooth((zskin-84.)/11.)
    preserve = np.maximum(preserve,smooth((f-.73)/.265))*smooth(f/.109)
    assert (zskin[-1]>80.).all()
    zskin = np.where(zskin<80.,100.,zskin)
    corner = smooth((abs(u)-.735)/.265)
    def pose(pressure):
        profile = np.array(shut if pressure else top)[:,None]
        pad = np.array(low)[:,None]*(1.-w)+profile*w
        edge = closed if pressure else opened
        cover = 86.55+16.*np.sqrt(1.-(a/18.87)**2-(edge/16.)**2)-.268*a
        z = cover+pad+corner*smooth((f-.03)/.64)*2.22
        z += .115*np.sin((3.3+side*.23)*ARC+f*9.57+style)*smooth(f/.103)
        yy = y+(edge-opened)*(1.-f)**1.66
        z += (zskin-z)*preserve
        return np.stack([(35.6+x)*side,yy-.4*side,z],axis=2)
    opened_skin = pose(False)
    closed_skin = pose(True)
    return opened_skin, closed_skin


def _fringe(side, raised, lowered, rng):
    # Root spacing and direction follow small clusters. Each curled blade
    # tapers on its own curve, including through the bent, closed pose.
    p, t, f, kinds = [], [], [], []
    for upper,count in ((True,78),(False,39)):
        for i in range(count):
            pos = (i+.39+rng.uniform(-.32,.32))/count
            # The inner corner has only the shortest, finest lashes.
            u = -.69+1.628*pos
            angle = np.arccos(u)
            if upper:
                angle = 2.*pi-angle
            base = angle*COUNT/(2.*pi)
            j = int(base)
            k = (j+1)%COUNT
            weight = base-j
            start = rng.uniform(1.86,3.01)
            def root(surface):
                for r in (1,2,3):
                    if r+1>=start:
                        a = surface[r,j]*(1.-weight)+surface[r,k]*weight
                        b = surface[r+1,j]*(1.-weight)+surface[r+1,k]*weight
                        return a+(b-a)*(start-r)
            fan = .21+.286*u+.19*sin(47.*pos+side)+rng.normal(0.,.101)
            taper = (1.-.53*abs(pos-.645)**1.5)*(1.-.47*smooth((.19-pos)/.17))
            length = (6.86 if upper else 3.19)*taper*rng.uniform(.71,1.17)
            thick = (.108 if upper else .079)*rng.uniform(.76,1.18)
            curl = rng.uniform(.79,1.29)
            def point(surface, shut, v, lateral):
                axis = root(surface)
                l = v*length
                dx = l*(fan+.094*sin(v*pi+13.*pos))
                if upper:
                    bend = v*(.146-.526*curl*v)
                    if shut:
                        bend = v*(.922-.356*curl*v)
                else:
                    bend = v*(.282+.285*curl*v)
                dz = sqrt(max(.0,v*v-bend*bend))
                width = thick*lateral*(1.-v*.929)
                return axis + np.array([side*(dx+width),length*bend+width*.35*u,
                                        length*dz-.411-.215*dx-.08*width])
            for n,v in enumerate((.0,.217,.487,.762,1.)):
                for lateral in (-1.,1.):
                    p.append(point(raised,False,v,lateral))
                    t.append(point(lowered,True,v,lateral))
                    kinds.append((12. if upper else 13.)+.38*v)
                if n:
                    a=len(p)-4
                    f.extend([(a,a+1,a+3),(a,a+3,a+2)])
    return np.array(p),np.array(t),np.array(f),np.array(kinds)


def lids(v,t,faces,head,hands,style):
    # Keep all original vertices and skin weights outside two elliptic cuts.
    people = np.flatnonzero(head)
    skin,ids = np.unique(v[people].round(6),axis=0,return_inverse=True)
    mapping = np.empty(len(v),dtype=int)
    mapping[people] = ids.reshape(-1)
    on_face = head[faces[:,0]]
    original = mapping[faces[on_face]]
    skin = skin.astype(float)*1000.
    skin[:,0] += 3.
    skin[:,1] = 1867.-skin[:,1]
    x,y,z = skin.T
    radius = ((abs(x)-35.6)/22.)**2+((y+.4*np.sign(x))/17.)**2
    cut = ((radius<1.)&(z>73.))[original].any(1)
    boundary = list(_loops(original[~cut],skin))
    assert len(boundary)==4
    # Source for the edge slopes includes the last stationary triangles.
    source = skin[original[((radius<1.51)&(z>80.))[original].any(1)]]
    body = np.cumsum(~head)-1
    gloves = body[np.flatnonzero(hands)]
    assert not head[hands].any()
    idx = len(v)-len(people)
    triangles = [body[faces[~on_face]]]
    retained = np.unique(original[~cut])
    remap = np.full(len(skin),-1,dtype=int)
    remap[retained] = idx+np.arange(len(retained))
    triangles.append(remap[original[~cut]])
    panels = [skin[retained]]
    idx += len(retained)
    rng = np.random.default_rng(1709141+style)
    changes = []
    for rim in boundary:
        if np.mean(skin[rim,2])<80.:
            # Cap the inside of the original socket behind the dome.
            panels.append(skin[rim].mean(0,keepdims=True))
            a = remap[rim]
            triangles.append(np.stack([np.roll(a,-1),a,np.full_like(a,idx)],axis=1))
            idx += 1
            continue
        side = int(np.sign(skin[rim,0].mean()))
        other = source[np.sign(source[:,0,0])==side]
        high, low = _rings(side, other, style)
        panel = high.reshape(-1,3)
        panels.append(panel)
        change = np.empty((len(panel),4))
        change[:,:3]=(low-high).reshape(-1,3)
        change[:,3]=np.repeat(14.+RUN*.85,COUNT)
        changes.append((idx,change))
        indices = np.arange(idx,idx+len(panel)).reshape(-1,COUNT)
        a = indices[:-1].ravel()
        b = np.roll(indices[:-1],-1,axis=1).ravel()
        sheet = np.vstack([np.stack([a,b,b+COUNT],1),np.stack([a,b+COUNT,a+COUNT],1)])
        triangles.append(sheet[:,::side])
        idx += len(panel)
        join = np.array(_bridge(skin,rim,idx-COUNT,side))
        old = join<idx-COUNT
        join[old]=remap[join[old]]
        triangles.append(join[:,::side])
        hair,shut,tri,tag = _fringe(side,high,low,rng)
        panels.append(hair)
        triangles.append(tri+idx)
        changes.append((idx,np.column_stack((shut-hair,tag))))
        idx += len(hair)
    start = idx
    for side in (-1,1):
        coords,tri = _dome(side)
        panels.append(coords)
        triangles.append(tri+idx)
        idx += len(coords)
    skull = np.vstack(panels)
    skull[:,0]-=3.
    skull[:,1]=1867.-skull[:,1]
    h = np.r_[np.zeros(len(v)-len(people),bool),np.ones(len(skull),bool)]
    vv = np.vstack((v[~head],skull*.001))
    ff = np.vstack(triangles)
    assert len(vv)==idx and ff.min()>=0 and ff.max()==idx-1
    tt = np.vstack((t[~head],np.zeros((len(skull),2))))
    return vv,tt,ff,h,slice(start,idx),gloves,changes
