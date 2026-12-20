"""[FICTIONAL] Visible wreck interiors, broken fittings and mounting rings.

Use the cropped interior of 3dtomchuk's CC BY scan. Credits, adaptation
and the archive hash are in reference/loss/SOURCES.txt. The dark recess
and assembly below the turret are artist-made, shared between vehicles.
"""
from math import pi, tau, cos, sin
import numpy as np
from scipy.spatial import cKDTree
import fast_simplification

from source import Original, Panel
from export import Exhibit
from foundry import Skin, daylight, merged, unit, rgb, spin, FIXED
from steelparts import cable

OXIDE = rgb('875f49')
STEEL = rgb('75706a')
RUB = rgb('aaa199')
BURNT = rgb('3d3b36')


def recover(key):
    source = Original(key)
    # Omit the base, nameplate, ground plane and detached assembly.
    parts = [p for p in source.panels if p.material==0]
    assert len(parts) == 16
    p = merged(parts)
    pos = p.position - [-1.171,.0,.041]
    pick = (pos[:,0]**2 + pos[:,2]**2 < 1.004) & (pos[:,1] < .873)
    p = p.crop(np.all(pick[p.faces], axis=1))
    assert 76000 < len(p.faces) < 99000
    pos = p.position - [-1.171,.0,.041]
    original = np.column_stack((pos[:,2]*.839, pos[:,1]*.791-.673, -pos[:,0]*.839))
    # Weld islands after sampling colour. Reproject that colour into
    # the simplified vertices rather than leaving hard UV seams.
    photo = np.asarray(source.texture(source.materials[0]['emissiveTexture']).convert('RGB'))
    tex = ((p.uv[:,::-1]%1.)*photo.shape[:2]).astype('i')
    colour = (photo[tuple(tex.T)]/255.)**2.2
    points, inv = np.unique(np.round(original,5),axis=0,return_inverse=True)
    faces = inv.reshape(-1)[p.faces].astype('i')
    pt, tri = fast_simplification.simplify(points, faces, target_count=23500, agg=6.)
    dist, idx = cKDTree(original).query(pt,k=3)
    weights = 1./(.002+dist)
    stain = np.einsum('nt,ntc->nc',weights,colour[idx])/weights.sum(axis=1,keepdims=True)
    pt[:,1] = np.maximum(pt[:,1],-.743)
    a, b, c = pt[tri.T]
    n = np.cross(b-a,c-a)
    keep = np.linalg.norm(n,axis=1) > 1.e-10
    tri, n = tri[keep], n[keep]
    normals = np.zeros_like(pt)
    for face in tri.T:
        np.add.at(normals,face,n)
    normals = unit(normals)
    return Panel(pt,normals,pt[:,[0,2]].copy(),tri,0),stain


def bezel(a, contour, count=80):
    # Round, stepped lips with a dark vertical return. Clockwise rows
    # as seen from above yield outward normals on the exterior.
    phase = -np.arange(count)*tau/count
    axis = np.column_stack((np.cos(phase),phase*0,np.sin(phase)))
    last = None
    for y,r,paint in contour:
        rim = axis*r+[.0,y,.0]
        if last is not None:
            a.loft(last,rim,paint)
        last = rim


def bottom(model):
    a = Skin()
    shell, paint = recover(model)
    a.donor(shell,paint*.626,FIXED)
    # A lip beneath the vehicle deck closes the irregular hole outside
    # the central bearing. Leave the original raised ring visible.
    bezel(a,[(-.32,.91,BURNT),(-.193,1.314,BURNT*.65),
             (-.146,1.294,STEEL*.48),(-.136,1.099,OXIDE*.58),
             (-.061,1.045,BURNT*1.74),(-.061,.91,STEEL*.74)])
    bezel(a,[
        (-.72,.936,BURNT), (-.041,.936,BURNT), (-.011,.946,OXIDE),
        (.004,.947,OXIDE*.89), (.009,.934,STEEL), (.009,.915,OXIDE),
        (.006,.909,BURNT), (.006,.873,OXIDE*.835), (.013,.871,RUB),
        (.013,.843,STEEL), (.006,.836,RUB*.954), (-.047,.837,BURNT),
        (-.056,.817,RUB), (-.101,.819,STEEL*.717), (-.106,.833,OXIDE),
        (-.242,.831,BURNT), (-.251,.842,STEEL), (-.74,.841,BURNT*.77)
    ])
    a.pin([.0,-.763,.0],[.0,-.742,.0],.888,BURNT*.448,64)
    for j in range(56):
        m = spin('y',j*tau/56)
        p = m@[.893,.004,.0]
        if j%5:
            a.pin(p,p+[.0,.008,.0],.0143,STEEL*.719,10)
            a.pin(p+[.0,.006,.0],p+[.0,.017+.006*(j%4),.0],.011,RUB if j%9 else OXIDE,6)
        else:
            a.pin(p,p+[.0,.003,.0],.015,BURNT*.32,10)
        if j%2==0:
            a.box(m@[.819,-.089,.0],(.036,.074,.029),STEEL*.827,.006,m)
    # Buckled lining strips, clips, electrical leads and torn edges
    # cross the outer margin of the reconstructed floor.
    rng = np.random.default_rng(639743)
    for j in range(17):
        m = spin('y',tau*j/17)
        roll = rng.uniform(-.146,.2)
        p = m@[.809,-.336,.0]
        a.box(p,(.086,.382,.213),BURNT*rng.uniform(1.,1.73),.012,m@spin('z',roll))
        for sig in (-1,1):
            a.box(p+m@[-.036,-.029,.094*sig],(.034,.28,.021),STEEL*.481,.008,m)
        start = p+m@[-.047,.142,.0]
        end = m@[rng.uniform(.16,.62),rng.uniform(-.574,-.297),rng.uniform(-.29,.24)]
        middle = .5*(start+end)+m@[-.18,rng.uniform(.0,.269),rng.uniform(-.22,.12)]
        t = np.linspace(.0,1.,7)[:,None]
        wire = (1.-t)**2*start+2.*(1.-t)*t*middle+t**2*end
        cable(a,wire,rng.uniform(.006,.017),[BURNT,OXIDE,STEEL][j%3],6)
        if j%3:
            q = m@[.736,-.356,.002]
            a.box(q,(.073,.176,.143),STEEL*.523,.014,m@spin('x',roll*2.))
    return a


def crown():
    # Cast underside. The rotation centre is the same as the cavity.
    a = Skin()
    bezel(a,[(-.103,.662,BURNT),(-.084,.699,STEEL),(.019,.714,OXIDE),
             (.026,.839,RUB),(.046,.84,OXIDE),(.046,.556,BURNT)])
    a.pin([.0,-.085,.0],[.0,.047,.0],.653,BURNT*.516,48)
    for j in range(22):
        m = spin('y',j*tau/22)
        a.box(m@[.536,-.113,.0],(.246,.082,.042),STEEL*.844,.009,m)
        a.box(m@[.713,-.037,.0],(.053,.103,.029),OXIDE*.77,.007,m)
        if j%4==0:
            p = m@[.463,-.07,.0]
            a.pin(p,p+m@[.058,-.155,.018],.042,STEEL,10)
    a.pin([.0,-.14,.0],[.0,-.061,.0],.373,STEEL*.531,36)
    a.pin([.0,-.152,.0],[.0,-.137,.0],.307,BURNT*.636,32)
    return a


def splinter(a, phase, span, hanging, rng):
    # Torn steel curled inwards, a brighter shear edge on one side.
    # Adjacent pieces share a rolled seam against the wall of the well.
    m = spin('y', phase)
    length = rng.uniform(.28, .91)
    previous = None
    kink = rng.uniform(-.19,.19)
    for i in range(11):
        t = i/10.
        h = -.136 - t*hanging + np.sin(np.pi*t)*.13
        r = .854 - length*t**1.26
        q = (m@spin('x',kink+np.sin(4.*t)*.91)@spin('z',t*1.25-.43))
        middle = m@[r,h,.12*t*np.sin(4*t+phase)]
        w = span*max(.4, 1.-.372*t+rng.uniform(-.13,.084))
        left = middle-q[:,2]*w
        right = middle+q[:,2]*w
        edge = .006*q[:,1]
        rim = np.array([left-edge,right-edge,right+edge,left+edge])
        if previous is not None:
            a.loft(previous,rim,BURNT*2.1 if i%4 else STEEL*.36)
            a.pin(previous[3],rim[3],.004,STEEL*.95,5)
        previous = rim
    a.face(rim,RUB*.66)


def debris(index):
    # Alternate the broken lining and lengths of cabling as well as
    # the exposed floor. No ornament can fill the entire recess.
    a = Skin()
    rng = np.random.default_rng(113074+index*217)
    group = (.13, 2.781, 4.73, 1.811)[index]
    for j in range(4+2*index):
        phase = group+rng.uniform(-.82,.82) if j%3 else rng.uniform(.0,tau)
        splinter(a,phase,rng.uniform(.038,.126),rng.uniform(.197,.451),rng)
    for j in range(4+index):
        phase = group + j*.049
        m = spin('y',phase)
        arc = np.linspace(0.,1.,16)[:,None]
        p0 = m@[.849,-.124,.0]
        p1 = m@[.443,.055+.035*j,.116]
        p2 = m@[.037,-.275,.616]
        p3 = m@[-.233,-.632,.446+j*.008]
        cord = (1.-arc)**3*p0+3.*arc*(1.-arc)**2*p1+3.*arc**2*(1.-arc)*p2+arc**3*p3
        cable(a,cord,.008 if j else .022,[BURNT*.418, OXIDE*.54, RUB*.32][j%3],7)
    # Isolated sprung plates and their bent rim bolts.
    for j in range(3+index):
        m = spin('y',group+tau*j/9.)
        f = m@spin('z',rng.uniform(-.37,.11))@spin('x',rng.uniform(-.68,.37))
        p = m@[.8,-.064,.0]
        a.box(p,(.24,.024,.153),STEEL*.713,.006,f)
        a.pin(p-f[:,0]*.067,p-f[:,0]*.067+.049*f[:,1],.016,BURNT,6)
    return a


def build(model='tomchuk'):
    output = Exhibit('socket')
    parts = [('well',bottom(model)),('rim',crown())]
    parts.extend(('splice%d'%i,debris(i)) for i in range(4))
    for label,art in parts:
        p, c = art.assembly(.116)
        occ = daylight([p],38)
        # The original photographed recess already has soft shadows.
        c *= (.62+.38*occ)[:,None]
        output.surface([p],label,c,ao=False)
        print(label,len(p.position),len(p.faces),'faces',flush=True)
    output.write()


if __name__ == '__main__':
    build()
