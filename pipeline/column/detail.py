# [FICTIONAL] Rendered vehicle fittings, shape and finish are game art.
"""Editable decoration and rolling surfaces. Axes: X right, Y up, -Z forward."""
from math import sin, cos, tau
import numpy as np
from scipy.spatial.transform import Rotation
from source import Panel
from export import Exhibit


def rgb(hexval):
    return (np.frombuffer(bytes.fromhex(hexval), dtype=np.uint8).astype('f') / 255.)**2.2


class Detail:
    def __init__(self):
        self.parts = []
        self.colours = []

    def face(self, verts, shade):
        xyz = np.asarray(verts, 'f')
        n = np.cross(xyz[1]-xyz[0], xyz[2]-xyz[0])
        length = np.linalg.norm(n)
        if length < 1e-10:
            return
        uv = xyz[:, np.arange(3) != np.argmax(abs(n))]
        faces = np.array([[0,i,i+1] for i in range(1,len(xyz)-1)])
        self.parts.append(Panel(xyz, np.tile(n / length, (len(xyz),1)), uv, faces, 0))
        self.colours.append(np.tile(shade,(len(xyz),1)))

    def loft(self, a, b, shade):
        for i in range(len(a)):
            self.face([a[i-1],a[i],b[i],b[i-1]],shade)

    def case(self, center, dims, color, bevel=.012, basis=None):
        # Mitred corners with a narrow, lighter turned lip on the upper surface.
        x, y, z = np.array(dims)*.5
        r = min(bevel, x*.48, z*.48, y*.72)
        def outline(h, d):
            shape = ((x-d,-z+r),(x-r,-z+d),(-x+r,-z+d),(-x+d,-z+r),
                     (-x+d,z-r),(-x+r,z-d),(x-r,z-d),(x-d,z-r))
            points = np.array([(u,h,v) for u,v in shape])
            return (points if basis is None else points @ basis.T) + center
        bottom, side, top = outline(-y,0), outline(y-r*.65,0), outline(y,r*.62)
        self.loft(bottom,side,color)
        self.loft(side,top,color*1.19)
        # Raised return of the sheet, distinct from the flat painted faces. UVs in
        # the trim material are local metres except the depot tags and these lips.
        for part in self.parts[-8:]:
            part.uv[:,1] += 12.
        self.face(top,color)
        self.face(bottom[::-1],color*.65)

    def turned(self, center, sections, segments=28, basis=None):
        angle = np.arange(segments) * tau/segments
        yz = np.stack([np.cos(angle), np.sin(angle)], axis=1)
        last = None
        for x, radius, color in sections:
            ring = np.c_[np.full(segments,x),yz*max(.0001,radius)]
            ring = (ring if basis is None else ring @ basis.T) + center
            if last is not None:
                self.loft(last,ring,color)
            if radius == 0:
                self.face(ring,color)
            last = ring

    def rod(self, start, end, radius, color, segments=8):
        a, b = np.asarray(start), np.asarray(end)
        d = b-a
        length = np.linalg.norm(d)
        x = d/length
        y = np.cross(x, [0,1,0] if abs(x[1])<.9 else [1,0,0])
        y /= np.linalg.norm(y)
        basis = np.stack([x,y,np.cross(x,y)]).T
        self.turned(a, [(0,radius,color),(length,radius,color)],segments,basis)
        angle = np.arange(segments)*tau/segments
        ring = radius * (np.outer(np.cos(angle),y) + np.outer(np.sin(angle),basis[:,2]))
        self.face(ring+b,color)
        self.face(ring[::-1]+a,color)

    def luggage(self, center, dims, color):
        x,y,z = center
        w,h,d = dims
        self.case(center,dims,color)
        self.case((x,y+h*.42,z),(w+.018,h*.18,d+.018),color*1.08)
        for side in (-1,1):
            self.case((x+w*side*.32,y+.004,z),(.035,h+.022,d+.033),color*.55,.005)
            self.case((x+w*side*.32,y+h*.21,z+d*.5+.023),(.048,.069,.022),rgb('565448'),.004)

    def surface(self, out, name='trim', ao=True):
        out.surface(self.parts,name,np.vstack(self.colours),ao=ao)


def wheel(rubber):
    art = Detail()
    tire = rgb('353331')
    rim = rgb('827861')
    steel = rgb('696962')
    dark = rgb('292822')
    # Unit radius and unit width; both sets share the positive-X outer face convention.
    side = .54 if rubber else .72
    # The dark inner return bridges the daylight crack to the sprung body. Leave
    # some shadow in the deep dish, and run two fine raised beads around the rubber.
    back = -1.76 if rubber else -.86
    layers = [(back,0,dark),(back,.17,dark),(-.60,.19,dark),(-.46,.28,dark),
              (-.46,.57,dark),(-.45,side,tire),(-.5,side+.09,tire),
              (-.49,.90,tire),(-.40,.949 if rubber else 1.,tire),(.4,.949 if rubber else 1.,tire),
              (.497,.91,tire),(.506,.89,tire*1.29),(.5,.875,dark),(.508,.857,tire*1.1),
              (.501,side+.105,tire),(.488,side+.09,dark),(.49,side+.067,tire),
              (.45,side+.02,tire),(.46,side+.015,dark),(.498,side,rim),(.498,side-.029,steel),
              (.437,side-.05,rim),(.297,side-.13,rim*.62),(.296,.305,rim*.44),(.44,.235,rim),
              (.445,.21,rim*1.04),(.464,.18,dark),(.52,.17,rim),(.565,.155,rim),(.565,0,rim)]
    art.turned((0,0,0),layers,48 if rubber else 30)
    for i in range(10 if rubber else 8):
        angle = i*tau/(10 if rubber else 8)
        y,z = cos(angle),sin(angle)
        art.rod((.437,y*.21,z*.21),(.478,y*.21,z*.21),.024,steel*1.24,6)
        rad = .35 if rubber else .46
        art.rod((.295,y*rad,z*rad),(.337,y*rad,z*rad),.047 if rubber else .083,dark,9)
    if rubber:
        for i in range(32):
            for row in (-1,0,1):
                angle = (i+.28*row+.059*sin(i*2.61))*tau/32
                orient = Rotation.from_euler('yx',[.318*row if row else -.29,angle]).as_matrix()
                y,z = cos(angle),sin(angle)
                xyz = (row*.308,.956*y,.956*z)
                art.case(xyz,(.297,.083,.136),tire*(.95+.088*sin(2.81*i+row)),.023,orient)
            if i%8<5:
                art.case((.509,.741*y,.741*z),(.012,.066,.083),tire*1.24,.005,
                         Rotation.from_euler('x',angle).as_matrix())
    else:
        for i in range(8):
            theta = (i+.5)*tau/8
            art.rod((.331,.45*cos(theta),.45*sin(theta)),(.391,.45*cos(theta),.45*sin(theta)),.033,steel,6)
    out = Exhibit('tyre' if rubber else 'roller')
    art.surface(out,'wheel',False)
    out.write()


def belt():
    # Instanced paving, bend follows a sampled loop in the local side plane.
    art = Detail()
    art.case((0,0,0),(.972,.048,.954),rgb('575346'),.013)
    for s in (-1,1):
        art.case((s*.218,-.034,0),(.37,.029,.70),rgb('413e39'),.010)
        art.case((s*.457,.002,.24),(.091,.062,.408),rgb('8d816e'),.01)
        art.case((s*.452,-.019,-.303),(.072,.041,.294),rgb('605c52'),.009)
    out = Exhibit('shoe')
    art.surface(out,'belt',False)
    out.write()


if __name__ == '__main__':
    belt()
    wheel(False)
    wheel(True)
