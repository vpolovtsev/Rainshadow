"""[FICTIONAL] Soft luggage sewn around the field wardrobe in bind space."""
from math import cos, sin, pi, exp, sqrt
import numpy as np
from rig import smooth

LOAD = 'Load'
UP = (0., 1., 0.)
ACROSS = (1., 0., 0.)


def _signed(t, n):
    return (1. if t >= 0 else -1.) * abs(t)**n


def _outer(c, rings, distances, group, tag, dye, closed=True, dome=.0):
    # Use actual distance around a panel and separate planar ends.
    # The seam lies on its inward face. No fan shares the side UVs.
    rings = np.asarray(rings)
    h, n = rings.shape[:2]
    a, b, d = rings[0, 0], rings[0, 1], rings[1, 0]
    if np.dot(np.cross(b - a, d - a), a - rings[0].mean(0)) < 0:
        rings = rings[:, ::-1]
    loops = np.concatenate((rings, rings[:, :1]), axis=1)
    lengths = np.linalg.norm(np.diff(loops, axis=1), axis=2).mean(0)
    run = np.r_[0., np.cumsum(lengths)] / lengths.sum()
    verts = loops.reshape((-1, 3)).tolist()
    uv = [(.004 + .992 * u, .004 + .992 * v) for v in distances for u in run]
    faces = []
    for j in range(h-1):
        for i in range(n):
            first = i + j * (n+1)
            faces.extend([(first, first+1, first+n+2), (first, first+n+2, first+n+1)])
    if closed:
        axis = rings[-1].mean(0) - rings[0].mean(0)
        axis /= np.linalg.norm(axis)
        for sign, ring in [(-1, rings[0]), (1, rings[-1])]:
            center = ring.mean(0)
            bx = ring[0] - center
            bx /= np.linalg.norm(bx)
            by = np.cross(axis, bx)
            planar = (ring - center) @ np.stack([bx, by], axis=1)
            planar *= .472/np.max(np.abs(planar))
            base = len(verts)
            verts.extend(ring.tolist())
            uv.extend((planar+.5).tolist())
            verts.append(center+axis*sign*dome)
            uv.append((.5, .5))
            for i in range(n):
                t = (base+n, base+i, base+(i+1)%n)
                faces.append(t if sign > 0 else t[::-1])
    start = len(c.v)
    c.add(verts, uv, faces, group, dye)
    c.finish_tags.append((start, len(c.v), tag))


def _twist(center, angle, tilt):
    ca, sa, ct, st = cos(angle), sin(angle), cos(tilt), sin(tilt)
    def move(x, y, z):
        a = x*ct-y*st
        return np.asarray(center)+[a*ca+z*sa, x*st+y*ct, z*ca-a*sa]
    return move


def bag(c, center, extent, group, mat=1, angle=0., tilt=0., dye=1.):
    # A bulge below the mouth, a pulled-in return and two corner darts
    # create soft silhouettes even on the little sleeve pockets.
    xh, yh, zh = extent
    move = _twist(center, angle, tilt)
    seed = sum(center)*42.38
    steps = [(-1., .68), (-.93, .879), (-.769, .986), (-.411, 1.021),
             (-.253, .991), (-.107, 1.019), (.325, 1.018), (.734, .99),
             (.921, .982), (1., .786)]
    broad = max(extent) > .09
    n = 24 if broad else 16
    rings = []
    for j, (t, scale) in enumerate(steps):
        ring = []
        for i in range(n):
            a = 2.*pi*i/n+.03
            u = _signed(cos(a), .49)
            v = _signed(sin(a), .49)
            bias = sin(a*3. + t*7.2 + seed)
            r = scale + .019*bias + .023*sin(4.*a+seed)
            dart = exp(-((t+.45+.31*u+.084*sin(a+seed))/.142)**2)
            r -= dart*.118
            x = u*xh*r
            y = (t+.048*sin(3*a+seed+1.36*t)+.045*u*v)*yh
            z = v*zh*(r+.069*(1.-u*u)*(1.-t*t))
            ring.append(move(x, y, z))
        rings.append(ring)
    _outer(c, rings, [(s[0]+1.)*.5 for s in steps], group, {-1:11, 0:8, 1:9, 5:10}[mat],
           dye, dome=.042*yh)
    # Turned edge with a narrow bound welt above the pocket base.
    if broad:
        rim = []
        for j in (1, 2):
            v = np.array(rings[j])
            v = v + .022*(v-v.mean(0))
            rim.append(v)
        _outer(c, rim, [0., 1.], group, 8, dye*.84, closed=False)


def _web(c, path, width, mat=2, dye=.91, axis=ACROSS):
    start = len(c.v)
    c.tape(path, width, LOAD, mat, dye=dye, axis=axis)
    if mat in (1, 2):
        c.finish_tags.append((start, len(c.v), 3.75))


def _cord(c, path, radius, tag=8, dye=.78, n=6, closed=False):
    # Carry the normal of the first section around the bend. This keeps
    # thin piping continuous even through the two bends of a handle.
    points = np.asarray(path)
    if closed:
        tangents = np.roll(points, -1, 0) - np.roll(points, 1, 0)
        points = np.vstack([points, points[0]])
        tangents = np.vstack([tangents, tangents[0]])
    else:
        tangents = np.gradient(points, axis=0)
    tangents /= np.linalg.norm(tangents, axis=1)[:, None]
    up = np.eye(3)[np.argmin(abs(tangents[0]))]
    rings = []
    for p, axis in zip(points, tangents):
        up = up-np.dot(up, axis)*axis
        up /= np.linalg.norm(up)
        side = np.cross(up, axis)
        rings.append([p + radius*(up*cos(2*pi*i/n)+side*sin(2*pi*i/n)) for i in range(n)])
    if closed:
        rings[-1] = rings[0]
    _outer(c, rings, np.linspace(0.,1.,len(rings)), LOAD, tag, dye, closed=not closed)


def _tail(c, top, length, width, sign, tilt=0.):
    # Each free tab has a fixed root and separate tip weights. The last
    # few millimetres curl back over a doubled and stitched end.
    points = []
    for k in range(10):
        f = k / 9.
        shift = length*(.057*sin(f*5.4)+tilt*f)
        points.append(np.asarray(top)+[sign*shift, -length*f,
                                       -length*(.073*sin(pi*f)+.129*f-.047*sin(f*4.96))])
    start = len(c.v)
    _web(c, points, width, 2, .91)
    end = len(c.v)
    assert end-start==5*len(points)
    c.finish_tags.append((start, end, 7.+length))
    c.free.append((start, end, np.repeat(np.linspace(0., 1., len(points)),5)))
    a = len(c.v)
    _web(c, [points[-2] - [0., 0., .003], points[-1] - [0., 0., .003]], width, 1, .99)
    c.finish_tags.append((a, len(c.v), 7.+length))
    c.free.append((a, len(c.v), np.repeat([8./9., 1.],5)))


def _clasp(c, center, s=1., width=.041):
    # Rounded frame with negative space on either side of the keeper.
    x, y, z = center
    a = width*.5
    loop = [(-1., -.57),(-.83, -.78),(.81, -.78),(1., -.56),
            (1., .53),(.85, .76),(-.84, .76),(-1., .56)]
    _cord(c, [(x+a*u,y+a*v,z) for u,v in loop], a*.168, 6, .93, n=6, closed=True)
    _cord(c, [(x-a,y,z),(x,y-.001,z-.002),(x+a,y,z)], a*.167, 6, 1.06)
    _web(c, [(x,y+a*1.34,z+.005),(x,y+a*.38,z+.007),
             (x+s*.001,y,z-.006),(x+s*.001,y-a*.86,z-.003)], width*.611, 1, 1.)


def _teeth(c, path):
    # Stagger the two rows by half a pitch. Each element has an undercut
    # at the nose and a bevel that can take a separate glint.
    line = np.asarray(path)
    along = np.r_[0., np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    pitch = .00405
    points, uv, faces = [], [], []
    for i, u in enumerate(np.arange(.0019, along[-1]-.0012, pitch*.5)):
        s = 1. if i%2 else -1.
        x, y, z = (np.interp(u, along, axis) for axis in line.T)
        # The wide foot of a tooth disappears into the raised tape.
        profile = [(-.413, .00431), (-.237, .00122), (-.199, -.00091),
                   (.199, -.00091), (.237, .00122), (.412, .00431)]
        if s < 0: profile = profile[::-1]
        base = len(points)
        for k, lift in [(1., .00146), (.748, .00391+.000169*sin(i*1.8))]:
            for a, b in profile:
                points.append((x+pitch*k*a, y+s*(k*b+(1.-k)*.0019), z-lift))
                uv.append((.5+.807*k*a, .5+91.*s*k*b))
        for j in range(6):
            a, b = base+j, base+(j+1)%6
            faces.extend([(a,a+6,b), (a+6,b+6,b)])
        faces.extend([(base+6,base+j+7,base+j+6) for j in range(1,5)])
    start = len(c.v)
    c.add(points, uv, faces, LOAD, .956)
    c.finish_tags.append((start, len(c.v), 6.354))


def _zip(c, path, which=.66, flip=1.):
    # The slider sits on the arc of the sewn zip. Its loop hangs below.
    _web(c, path, .018, 0, .49, UP)
    _teeth(c, path)
    for s in (-1., 1.):
        _cord(c, [np.array(p)+[0., s*.00543, -.00206] for p in path], .00142, 8, .62, n=5)
    x, y, z = path[round((len(path)-1)*which)]
    slider = [np.array([x+u*.001, y+v*.001, z-d*.001]) for u, v, d in
              [(-7., 4., 4.), (.0, 5., 5.), (7., 4., 4.), (6., -4., 4.), (.0, -6., 4.), (-6., -4., 4.)]]
    _cord(c, slider, .00237, 6, .87, n=6, closed=True)
    back = [(x+u*.001, y, z-.00537) for u in (-5., .0, 5.)]
    _cord(c, back, .0042, 6, .7, n=6)
    loop = [(x+u*.001,y+v*.001,z-.009) for u,v in
            [(-5., 2.), (5., 2.), (5., -6.), (3., -9.), (-3., -9.), (-5., -6.)]]
    _cord(c, loop, .00182, 6.354, 1., closed=True)
    loop = [(0.,-6.,-6.), (2.,-15.,-14.), (8.,-28.,-21.),(9.,-44.,-21.),
            (4.,-51.,-21.),(-1.,-48.,-19.),(-2.,-31.,-16.),(-2.,-13.,-10.)]
    _cord(c, [(x+u*.001*flip,y+v*.001,z+w*.001) for u,v,w in loop], .00235, 10, .95, closed=True)


def _roll(c, w, h, oy, size, style, sign):
    # Individually folded turns, an inset centre and a curled lip. The
    # stitched compression straps lie on the cloth at the two narrow waists.
    vertical = size==2 and style not in (1,3)
    reach = .268 if vertical else .263
    width = .082 if size==1 else .092
    phase = style*1.12+.212
    n = 32
    def center(t):
        if vertical:
            return np.array([sign*(.503*w-.003+.012*sin(2.8*t)),oy+.032+reach*t,-.366-.016*t])
        return np.array([reach*t,oy+h*.447-.024*t*t+.007*t*sign,-.364+.012*sin(2.3*t+phase)])

    def radius(t, a):
        k = (1.+.026*cos(5*a+3.25*t+phase)+.024*sin(a*2-t*4.3)
             +.017*sin(9*a+4*t)-.128*exp(-((abs(t)-.557)/.087)**2)
             -.073*smooth((abs(t)-.901)/.098))
        return width*k

    def point(t, a, r):
        off = [cos(a), 0., sin(a)] if vertical else [0., cos(a), sin(a)]
        return center(t)+np.asarray(off)*r

    def outer(t, lift):
        return [point(t,a,radius(t,a)+lift) for a in np.arange(n)*(2.*pi/n)]

    runs = [-1.,-.97,-.906,-.762,-.682,-.606,-.557,-.496,-.417,-.194,
            .03,.238,.411,.496,.557,.606,.682,.726,.911,.969,1.]
    shell = [outer(t,0.) for t in runs]
    for end in [-1.,1.]:
        ring = shell[-1 if end>0 else 0]
        rim = [point(end, a, .845*radius(end,a)) for a in np.arange(n)*2.*pi/n]
        for i,p in enumerate(ring):
            p[1 if vertical else 0] += end*.004*sin(.98*i+phase)
        shell.insert(len(shell) if end>0 else 0, rim)
    _outer(c, shell, [.0]+[.027+.942*(t+1.)/2 for t in runs]+[1.], LOAD, 11, .79)
    for end in [-1.,1.]:
        # Wind a raised seam continuously across the end of the roll.
        spiral = []
        for f in np.linspace(.0,1.,112):
            a = 2*pi*(f*3.985+phase+.323*end)
            spiral.append(point(end*1.012,a,radius(end,a)*(.032+.869*f)))
        _cord(c, spiral, .0037, 8, .709, n=4)
    for s in (-1.,1.):
        run=[s*.557+x for x in [-.061,-.052,-.038,.0,.039,.052,.061]]
        belt=[outer(t, .0018 if abs(t-s*.557)>.059 else .0048) for t in run]
        _outer(c, belt, np.linspace(.0,1.,len(run)), LOAD, 8, .579, closed=False)
        for t in [run[1],run[-2]]:
            _cord(c, outer(t, .0052), .00121, 9, 1.26, n=4, closed=True)
        t = s*.557
        anchor = point(t,-.5*pi,radius(t,-pi*.5)+.008)
        if not vertical:
            _clasp(c, anchor,s,.04)
            if s==sign:
                _tail(c,anchor-[0.,.011,.003],.095,.0235,s,.08)
        else:
            start = len(c.v)
            _clasp(c, anchor, s, .046)
            _web(c, [anchor + [0., y, z] for y, z in
                     [(-.011,-.004),(-.027,-.004),(-.046,.000),(-.069,.013)]], .025, 1, .83)
            for i in range(start, len(c.v)):
                x,y,z = c.v[i] - anchor
                c.v[i] = anchor + [sign*y,-sign*x,z]


def _shell(c, w, h, d, oy, style, size):
    # The back pad lies on the original contact plane at the shoulders.
    # The crown rolls forward. Two low darts pull in the base on the bias.
    phase = style*1.43+size*.43
    n = 32
    def seam(u, v):
        def pulse(x, width):
            return exp(-(x/width)**2)
        a = (.5+u)*pi*2.
        sn, cs = _signed(sin(a),.618), _signed(cos(a),.614)
        thigh = 1.-.188*pulse(v,.194)-.222*pulse(v-1.,.167)
        throat = 1.-.107*pulse(v-.772,.083)
        bands = .013*sin(5.*a+v*6.32+phase)+.031*sin(a*2.-v*8.5)
        seam1 = v-.24-.119*sn
        seam2 = v-.658+.128*sn
        folds = (-.045*pulse(seam1,.021)+.033*pulse(seam1-.041,.033)
                 -.061*pulse(seam2,.026)+.033*pulse(seam2+.053,.03))
        side = (abs(sn)**3)*folds
        x = .5*w*sn*(thigh*throat+bands+side)
        y = oy+h*(v-.5)+.008*sin(2.*a+phase+4.*v)-.013*cs*cs*(1.-v)
        z = -.205-.484*d*(1.+cs*(thigh*throat+bands+side))
        z -= .033*sin(pi*v)+.017*(1.-v)
        z += (pulse(abs(sn)-.511,.073)*.022+.023*pulse(v-.471,.10))*max(.0,cs)
        if cs<0.:
            z += .017*sin(pi*v)*smooth(-cs*1.2)
        return np.array([x,y,z])

    runs = np.array([.0,.015,.047,.092,.152,.191,.221,.263,.301,.333,.38,
                     .42,.479,.514,.563,.603,.652,.712,.774,.827,.886,.964,1.])
    rings = [[seam(i/n,t) for i in range(n)] for t in runs]
    _outer(c, rings, runs, LOAD, 9, 1., dome=.013)
    for t in [.092,.774]:
        _cord(c, [p+.0021*(p-np.mean(rings[0],axis=0)) for p in rings[np.argmin(abs(runs-t))]],
              .0032,8,.84,n=5,closed=True)
    return seam


def tailor(c, style, size):
    from trimmings import shoulder
    w, h, d = [(.37,.473,.197),(.427,.553,.246),(.472,.637,.278)][size]
    oy = 1.359+size*.019
    sign = 1 if style in (1,2) else -1
    skin = _shell(c, w, h, d, oy, style, size)
    shoulder(c, style, size)
    # Back pad, handle on the crown and return seams near both arms.
    bag(c, (0., oy+.024,-.233), (w*.369,h*.421,.056), LOAD, 0, dye=.77)
    y = oy+.5*h
    _web(c, [(x,y+dy,-.299+.013*cos(28.*x)) for x,dy in
             [(-.078,-.055),(-.076,.012),(-.052,.041),(.0,.048),(.047,.044),(.072,.02),(.074,-.06)]],
         .027,1,.91,(0.,0.,1.))
    for s in (-1,1):
        line = [skin(.5+s*.152,j) + [0.,0.,-.0008] for j in np.linspace(.047,.918,29)]
        _cord(c, line, .0032, 10, .9, n=5)
        # Open compression sliders and short runs joining the shoulder pad.
        _web(c, [(s*.115,1.593,-.197),(s*.11,y-.027,-.238),(s*.117,y+.006,-.28),
                 (s*.115,y+.009,-.333),(s*.111,y-.007,-.363),(s*.11,y-.052,-.396)],
             .028,2,.91)
        x = s*(.427*w)
        off = (s==sign)
        if size<2 or not off or style in (1,3):
            base = np.array([x,oy-.064, -.259-.4*d])
            bag(c, base, (.052,.118,.08), LOAD, 1, tilt=s*.127)
            bag(c, base+[s*.009,.066,-.001], (.058,.053,.087), LOAD, 0, tilt=s*.084)
            strap = [(s*(w*.466+dx),oy+dy,base[2]) for dx,dy in
                     [(.007,.037),(.054,.044),(.06,.014),(.057,-.027),(.041,-.052),(.03,-.125),(.012,-.176)]]
            _web(c, strap,.022,2,.893,(0.,0.,1.))
        for j in [.18,.67]:
            drape = []
            for t in np.linspace(.142,.398,13):
                p = skin(.5+s*t,j-.04*sin(pi*t))
                p += [s*.0023, .0, -.003*cos(2.*pi*t)]
                drape.append(p)
            _web(c,drape,.023,0,.84,UP)
    # External bellows pocket. Slouch the free lip under a separate zip.
    mw = .306*w
    mh = .179*h
    mz = -.245-.947*d
    my = oy-.064
    bag(c,(.0,my,mz), (mw,mh,.057),LOAD,0,tilt=sign*.033,dye=.93)
    for j in [-.56,-.12]:
        path = [(mw*t,my+mh*(j+.038*sin(4.*t))-sign*.004*t,mz-.061+.012*t*t)
                for t in np.linspace(-.99,.99,12)]
        _web(c, path,.022,1,1.,UP)
        for t in (-.697,-.249,.269,.69):
            x = mw*t
            q = my+mh*(j+.038*sin(4.*t))-sign*.004*t
            _web(c,[(x,q-.011,mz-.062+.012*t*t),(x,q+.011,mz-.062+.012*t*t)],.0055,5)
    path = [(mw*t,my+mh*.56-.006*t*t,mz-.061+.01*t*t) for t in np.linspace(-.936,.936,15)]
    _zip(c, path, .217 if sign>0 else .721,sign)
    # Three different top closures change the upper silhouette.
    flap = (.0,oy+h*(.266 if size==0 else .211),mz+.016)
    fw = w*(.316 if size==0 else .366)
    fh = h*(.107 if size==0 else .115)
    bag(c,flap,(fw,fh,.051),LOAD,(-1 if style in (0,2) else 1),tilt=-sign*.041,dye=.88)
    _cord(c,[(fw*t,flap[1]-.666*fh-.01*cos(2.4*t),flap[2]-.052+.012*t*t)
             for t in np.linspace(-.937,.937,15)],.0028,8,.76)
    for s in (-1,1):
        x = s*fw*.682
        top = flap[1] + fh - x*sign*.041
        strap = [(x, y-.039,-.356),(x,top+.009,mz-.006),
                 (x,top+.001,mz-.029),(x,top-.015,mz-.04),
                 (x,flap[1]+fh*.365,mz-.044),(x,flap[1]-.019,mz-.043),
                 (x,my+mh+.008,mz-.058),(x,my+mh*.746,mz-.064)]
        _web(c, strap, .028,2,.96)
        buckle = np.array([x,my+mh*.821,mz-.068])
        _clasp(c,buckle,s,.046)
        _tail(c,buckle+[.0,-.0095,-.004],.126 if s==sign else .079+.012*size,.025,s,.101)
    if size:
        _roll(c,w,h,oy,size,style,sign)
