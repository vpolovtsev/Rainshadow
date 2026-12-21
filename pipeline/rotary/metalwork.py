"""[FICTIONAL] Cockpit seals, cast fairings, ring sections and exposed hardware."""
import numpy as np
from airframes import Panel, axis, spin, unit, rgb, PIN, BOOT, DARK, RIM, FRAME, BRIGHT

WHITE=np.ones(3)
XY=np.eye(3)
UP=np.array([0.,1.,0.])
X=np.array([1.,0.,0.])
Z=np.array([0.,0.,1.])
GLASS=rgb("435456")
NICKEL=rgb("b2b098")
INK=rgb("191c1e")
FLAT=rgb("343532")
TYRE=rgb("282827")
TREAD=rgb("30302e")
YELLOW=rgb("b1934b")
RED=rgb("8c2f22")
ENAMEL=rgb("757c66")
BLUE=rgb("204552")


def sided(sheet,points,direction,col):
    p=np.asarray(points)
    n=np.cross(p[1]-p[0],p[2]-p[0])
    sheet.face(p if n@direction>0 else p[::-1],col)


def join(sheet,a,b,col):
    for i in range(len(a)-1):
        sheet.face([a[i],a[i+1],b[i+1],b[i]],col)


def hose(sheet,spine,r,col,n=8):
    for a,b in zip(spine,spine[1:]):
        sheet.pin(a,b,r,col,n)


def cover(sheet,points,direction,thickness,col):
    face=np.asarray(points)
    behind=face-unit(np.asarray(direction))*thickness
    if np.cross(face[1]-face[0],face[2]-face[0])@direction<0:
        face,behind=face[::-1],behind[::-1]
    sheet.face(face,col)
    sheet.loft(behind,face,col*.85)
    sheet.face(behind[::-1],col*.71)


def frame(sheet,glass,corners,normal,bead=.025,tint=GLASS):
    # True edge offset instead of scaling around a centroid. Keeps front
    # mullions the same width as the much longer upper and lower sills.
    q=np.asarray(corners,'f')
    d=unit(np.asarray(normal))
    if np.cross(q[1]-q[0],q[2]-q[0])@d<0:
        q=q[::-1]
    outer=unit(np.cross(np.roll(q,-1,axis=0)-q,d))
    prev=np.roll(outer,1,axis=0)
    bisect=(outer+prev)/np.maximum(.43,1.+(outer*prev).sum(1,keepdims=True))
    last=q-.076*d+bead*bisect
    for lift,r,c in ((.011,1.06,BOOT),(.022,.91,RIM),(.022,.34,FRAME),
                     (.017,.17,INK),(-.004,0.,TYRE),(-.061,0.,FLAT),(-.076,1.,INK)):
        cur=q+lift*d+bead*r*bisect
        sheet.loft(last,cur,c)
        last=cur
    glass.face(q-.009*d,tint)


def curved(sheet,rings,col,invert=False,loop=True):
    # Normal sharing stops at hard breaks between calls.
    surf=np.asarray(rings,'f')
    rows,steps=surf.shape[:2]
    idx=np.arange(rows*steps).reshape(rows,steps)
    sel=slice(None) if loop else slice(None,-1)
    a,b=idx[:-1,sel],np.roll(idx[:-1],-1,axis=1)[:,sel]
    tri=np.stack(([a,b,b+steps],[a,b+steps,a+steps])).transpose(0,2,3,1).reshape(-1,3)
    if invert:
        tri=tri[:,::-1]
    pts=surf.reshape(-1,3)
    a,b,c=pts[tri.T]
    g=np.cross(b-a,c-a)
    keep=np.linalg.norm(g,axis=1)>1.e-11
    face=tri[keep]
    v=unit(g[keep])
    norm=np.zeros_like(pts)
    for ids in face.T:
        np.add.at(norm,ids,v)
    p=Panel(pts,unit(norm),np.zeros((len(pts),2),'f'),face.astype('i'),0)
    sheet.donor(p.crop(np.ones(len(face),dtype=bool)),col)


def tube(sheet,centre,basis,sections,col,n=24):
    # Local X is the lathe axis. Each station can have an elliptical section.
    theta=np.arange(n)*np.pi*2./n
    yz=np.stack([np.cos(theta),np.sin(theta)],axis=1)
    rings=[]
    for x,r in sections:
        row=np.c_[np.full(n,x),yz*np.maximum(r,.00013)]
        rings.append(row@basis.T+centre)
    curved(sheet,rings,col)


def pod(sheet,centre,radii,col,basis=XY,n=24,steps=12):
    c=np.linspace(-np.pi*.5,np.pi*.5,steps+1)
    tube(sheet,centre,basis,[(np.sin(t)*radii[0],np.cos(t)*np.array(radii[1:]))
                             for t in c],col,n)


def sleeves(sheet,start,end,r,col,n=12):
    a,b=np.asarray(start),np.asarray(end)
    d=b-a
    sheet.pin(a,b,r,col,n)
    for h in (.03,.87):
        sheet.pin(a+d*h,a+d*(h+.104),r*1.18,RIM,n)


def contour(sheet,outer,inner,c):
    # Two polygons winding anticlockwise as seen from outside.
    sheet.loft(np.asarray(outer),np.asarray(inner),c)


def lamp(sheet,c,dir,r,colour):
    centre=np.asarray(c)
    basis=axis([0.,0.,0.],np.asarray(dir))
    tube(sheet,centre,basis,[(-r*.84,r*.87),(0,r),(r*.16,r),(r*.26,r*.81),
                             (r*.21,r*.68),(0,r*.635)],FLAT,16)
    pod(sheet,centre,(r*.47,r*.78,r*.78),colour,basis,16,6)


def wheel(sheet,c,r,width,side,n=36):
    centre=np.asarray(c)
    v=width*.5
    basis=spin('y',0. if side==1 else np.pi)
    outer=[(-1,.433),(-.96,.47),(-1,.58),(-.969,.713),(-.832,.88),
           (-.64,.964),(-.458,.992),(-.256,1.),(-.24,.975),(-.18,.975),
           (-.163,1.),(.163,1.),(.18,.975),(.24,.975),(.256,1.),(.458,.992),
           (.64,.964),(.832,.88),(.969,.713),(1,.58),(.96,.47),(1,.433)]
    tube(sheet,centre,basis,[(x*v,h*r) for x,h in outer],TYRE,n)
    for h in (.53,.74):
        tube(sheet,centre,basis,[(x*v,h*r) for x,h in ((.968,h+.024),(1.01,h+.012),
             (1.012,h),(1.,h-.011),(.96,h-.024))],TREAD,n)
    tube(sheet,centre,basis,[(x*v,h*r) for x,h in
        ((-.98,.2),(-1,.434),(-.81,.485),(.87,.485),(.96,.452),(1.045,.419),
         (.98,.368),(.68,.335),(.51,.296),(.43,.179),(.65,.121))],ENAMEL,n)
    tube(sheet,centre,basis,[(v*.928,r*.463),(v*1.01,r*.424),(v*1.03,r*.397)],BRIGHT,n)
    sheet.pin(centre-X*v*1.13,centre+X*v*1.13,r*.147,FRAME,16)
    sheet.pin(centre+side*X*v*.919,centre+side*X*v*1.165,r*.109,PIN,14)
    for i in range(8):
        a=i*np.pi/4.
        pt=centre+np.array([0.,np.cos(a),np.sin(a)])*r*.235
        sheet.pin(pt+side*X*.43*v,pt+side*X*.59*v,r*.044,BOOT,8)
        sheet.pin(pt+side*X*.58*v,pt+side*X*.68*v,r*.031,BRIGHT,6)
