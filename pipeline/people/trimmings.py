"""Soft goods fitted in bind space, before the shared skin and contact bake."""
# [FICTIONAL] Carried dressing follows the game rig.
from math import pi, sin, cos
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from drape import sleeve_shell


def cap(c,vertices,faces,n):
    # Trace the existing compound curve, not a circular band floating off the
    # shell. Snug binding, two curved darts and a tucked end on only one side.
    bvh=BVHTree.FromPolygons(vertices.tolist(),faces.tolist(),all_triangles=True)
    origin=Vector((-.002,1.896,.003))

    def surface(direction,lift):
        d=Vector(direction).normalized()
        p=bvh.ray_cast(origin+d*.23,-d,.24)[0]
        return np.array(p+d*lift)

    h=[.22,.32,.26,.18][n]
    points=[surface((sin(a),h+.026*sin(3*a+.7),cos(a)),.0038) for a in np.linspace(-pi,pi,49)]
    c.tape(points,[.019,.029,.014,.021][n],'Head',[0,1,5,2][n],axis=(0,1,0))
    for sign in (-1,1):
        path=[surface((sign*.34,sin(a),cos(a)),.0017) for a in np.linspace(.31,2.88,23)]
        c.tape(path,.008,'Head',5,.89)
    s=1 if n in (1,3) else -1
    p=points[24+s*6]
    c.pouch(p,(.025,.016,.005),'Head',0,angle=s*.93,tilt=s*.07)
    tab=np.array(p)+[.005*s,0,.006]
    c.tape([tab+[-.012,.001,s*.014],tab,tab+[.012,-.001,-s*.014]],.012,'Head',4,.88,(0,1,0))


def sleeve(c,n,side,s):
    sleeve_shell(c,side,s,n)
    # The outer planes of the two pockets differ: a horizontally zipped inset
    # with pull loop versus a deeper patch with its own folded flap and welt.
    right=(s==1 if n in (0,2) else s==-1)
    group=side+'Arm'
    tilt=-s*.739
    base=np.array([s*.37,1.503,-.072])
    outward=np.array([s*.674,.739,0.]); along=np.array([s*.739,-.674,0.])
    c.pouch(base,(.067,.032,.073),group,1 if right else -1,tilt=tilt)
    face=base+outward*.031
    if right:
        c.pouch(face,(.049,.007,.047),group,0,tilt=tilt)
        for j in range(1+n%3):
            p=face+along*(j*.014-.022)+outward*.009
            c.tape([p+[0,0,-.031],p+[0,0,.031]],.009,group,4,axis=along)
    else:
        p=face-along*.037+outward*.003
        c.tape([p+[0,0,-.061],p,p+[0,0,.064]],.021,group,7,axis=along)
        c.tape([p+[0,0,.042],p+outward*.013+[0,0,.044],p+along*.037+[0,0,.054]],.011,group,2,axis=(0,0,1))
        p=face+along*.019
        c.tape([p+[0,0,-.055],p+outward*.006,p+[0,0,.049]],.028,group,5,axis=along)


def front(c,n):
    # Zip above the yoke, separate side-release keepers and a short woven label.
    c.tape([(.002,1.520,.184),(.006,1.568,.177),(.011,1.61,.153),(.014,1.646,.131)],.027,'Chest',7)
    c.tape([(.012,1.625,.151),(.023,1.605,.17),(.028,1.588,.177)],.012,'Chest',2)
    c.pouch((0,1.544,.16),(.09,.035,.022),'Chest',0)
    for j in range(2):
        c.tape([(-.083,1.529+.031*j,.178),(.0,1.531+.031*j,.187),(.084,1.530+.031*j,.177)],.024,'Chest',2,.87,(0,1,0))
    # Bias each load a little differently: raised flap, tabbed canvas or a
    # flatter zippered field notebook. Depth is taken from the old canvas front.
    flip=1 if n in (0,3) else -1
    for j in (-1,0,1):
        x=j*flip*.123-.004
        y=1.413+(.012 if j==1 else -.006 if j<0 else 0.)
        z=.218 if j else .227
        group='Chest'
        if j==1:
            c.pouch((x,y-.018,z-.013),(.058,.106,.024),group,[0,5,1,-1][n],tilt=.039*flip)
            c.tape([(x-.052,y+.044,z+.008),(x,y+.045,z+.017),(x+.05,y+.048,z+.009)],.024,group,7,axis=(0,1,0))
            c.pouch((x-.025,y+.044,z+.019),(.008,.011,.004),group,3)
            c.tape([(x-.025,y+.044,z+.024),(x-.024,y+.023,z+.029),(x-.032,y+.006,z+.021)],.01,group,2)
            for k in range(2):
                cy=y-.042-.036*k
                c.tape([(x-.051,cy,z+.007),(x,cy-.003,z+.018),(x+.053,cy,z+.007)],.023,group,2,.85,(0,1,0))
        else:
            c.pouch((x,y+.027,z-.013),(.052,.066,.018),group,(1 if j else 5),tilt=-.035*j)
            path=[(x-.048,y-.019,z),(x-.031,y-.032,z+.007),(x+.028,y-.033,z+.008),(x+.049,y-.021,z)]
            c.tape(path,.014,group,2,.87,(0,1,0))
            u=x+(-.012 if j<0 else .003)
            c.tape([(u,y+.071,z+.007),(u+.002,y+.027,z+.012),(u,y-.008,z+.014),(u-.003,y-.047,z+.011),(u-.005,y-.068,z+.001)],.028,group,2)
            c.pouch((u,y-.026,z+.014),(.022,.017,.007),group,3)
            c.tape([(u-.016,y-.025,z+.022),(u+.016,y-.025,z+.022)],.012,group,5,axis=(0,1,0))


def belt_loops(c):
    # An arcing fabric waist belt. End and free tail are intentionally offset.
    def belt(a):
        return np.array([.219*sin(a),1.045+.005*sin(3*a),-.013+.186*cos(a)])
    c.tape([belt(a) for a in np.linspace(-pi,pi,41)],.053,'Hips',0,axis=(0,1,0))
    for a in (-2.5,-1.52,-.53,.55,1.54,2.44):
        p=belt(a)
        edge=np.array([sin(a),0.,cos(a)])
        c.tape([p-.025*edge+[0,.031,0],p+.005*edge+[0,.023,0],p+.005*edge-[0,.024,0],p-.018*edge-[0,.032,0]],.026,'Hips',1,axis=(cos(a),0,-sin(a)))
    c.pouch((-.012,1.046,.172),(.041,.028,.009),'Hips',3)
    c.tape([(-.044,1.044,.184),(.021,1.045,.184),(.093,1.036,.167)],.033,'Hips',1,axis=(0,1,0))


def rear(c,n,w,h,d,origin,size):
    for j in range(2):
        y=origin-.086-j*.037
        c.tape([(-.079,y,-.246-d),(.02,y+.002,-.257-d),(.113,y+.006,-.245-d)],.024,'Load',2,.95,(0,1,0))
    # Top grab loop; compress the shell where the loop is sewn down.
    y=origin+.45*h
    c.tape([(-.084,y-.055,-.31),(-.063,y+.008,-.323),(-.046,y+.025,-.329),(.04,y+.031,-.333),(.068,y+.007,-.326),(.083,y-.04,-.31)],.028,'Load',0,axis=(0,0,1))
    # The pack's front keeper differs by carriage. Follow the same Chest joint
    # as the strap under it, not the moving bedroll behind the shoulder.
    s=1 if n in (1,2) else -1
    if size==2:
        # Folded rain cover slung over one shoulder under two narrow ties.
        cloth=[(s*x,y,z) for x,y,z in [(.15,1.627,-.158),(.158,1.68,-.091),(.161,1.698,-.032),(.145,1.695,.041),(.141,1.662,.102),(.124,1.619,.152),(.123,1.582,.172)]]
        c.tape(cloth,.076,'Chest',5)
        for x,y,z in (cloth[4],cloth[5]):
            c.tape([(x-.038,y,z),(x,y+.006,z+.006),(x+.038,y,z)],.015,'Chest',2,axis=(0,1,-.79))
        return
    if size==1:
        p=np.array([-s*.121,1.606,.153])
        c.pouch(p,(.031,.039,.015),'Chest',0,tilt=-s*.1)
        c.tape([p+[-.024,.006,.014],p+[0,.007,.018],p+[.024,.008,.014]],.014,'Chest',7,axis=(0,1,0))
    # One soft folded outer pouch with a contrasting bound flap, biased to a
    # different side of the rucksack in each cut. No rigid boxes on both hips.
    x=s*w*.477
    c.pouch((x,origin-.083,-.329),(.049,.101,.073),'Load',1,tilt=s*.12)
    c.pouch((x,origin-.021,-.335),(.057,.041,.075),'Load',5,tilt=s*.08)
    c.tape([(x,origin+.002,-.411),(x,origin-.059,-.412),(x,origin-.12,-.397)],.023,'Load',2)
