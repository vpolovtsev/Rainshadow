# [FICTIONAL] Rainshadow garden stock. Geometry, cut groups and baked ambient
# contact are artistic choices. The source images stay in the reference folder.
"""Build the twelve backyard fittings before pack.gd -- yards.
Each mesh has one material. Colour alpha identifies a detachable piece.
"""
import os
from pathlib import Path
from math import cos, pi, sin, tau, sqrt
import numpy as np
os.environ.setdefault('RAINSHADOW_HAMLET', str(Path(__file__).resolve().parents[2]/'.work'/'yards'))
from fabric import (Fabric, sub, unit, cross, point, dark, NAT, OAK, IRON, RUST, SOIL,
                    LIME, STONE, TAR, ZINC, RAIL, RUSSET, STEEL, OIL, WHITE, GOLD, BLACK)

# Surface recipes, also in code/hamlet/stock.gdshader.
BARK, HEART, LEAF, HAY, TWIST, WRAP, LINEN, CLAY, PAINT, RUBBER, WOOD, SOOT = range(1,13)
ASH = (.8,.715,.585)
HONEY = (.874,.693,.398)
SNAG = (.444,.407,.36)
SLATE = (.244,.308,.343)
PINE = (.671,.578,.423)



def smooth_skin(data):
    # Match split corners only within a material and a detachable part.
    # Keep silhouettes and hard edges on the lip and around a sawn face.
    keys = {}
    tags = (HEART, BARK, CLAY, LEAF, WRAP, LINEN, HAY, TWIST)
    for i,row in enumerate(data):
        if int(row[9]) in tags:
            key = tuple(row[[0,1,2,9,13]])
            keys.setdefault(key,[]).append(i)
    for ids in keys.values():
        if len(ids)<2: continue
        normals = data[ids,3:6]
        # The leaf reverse has a separate smooth fan.
        dots = normals@normals.T
        stack = (dots>.31).astype('f')@normals
        data[ids,3:6] = stack/np.linalg.norm(stack,axis=1,keepdims=True)


def occlusion(data):
    """Multi-scale occlusion from a distance field. Small ray steps resolve
    pinches between logs, larger probes gather the room below a sloping roof.
    Keep the packed shade on the vertex when the group is detached.
    """
    from scipy.ndimage import gaussian_filter, map_coordinates
    smooth_skin(data)
    xyz, normals = data[:,:3], data[:,3:6]
    spacing = .025
    q = (xyz-xyz.min(0))/spacing+6.
    shape = np.ceil(q.max(0)).astype(int)+7
    samples = []
    offset = 0
    for count in occlusion.counts:
        pts = q[offset:offset+count]
        offset += count
        # Regular interior samples at each face, including long thin beams.
        if count == 4:
            w,h = np.ceil(np.linalg.norm(pts[[1,3]]-pts[0],axis=1)*1.2).astype(int)+1
            uv = np.indices((w,h), dtype='f')/np.array([w-1,h-1],dtype='f')[:,None,None]
            u,v = uv[...,None]
            samples.append(((1-u)*((1-v)*pts[0]+v*pts[3])+u*((1-v)*pts[1]+v*pts[2])).reshape(-1,3))
        else:
            samples.append(pts)
            for a,b in zip(pts,np.roll(pts,1,axis=0)):
                n = int(np.linalg.norm(a-b))+2
                a,b = np.linspace(a,b,n,dtype='f'), pts.mean(0)
                samples.append(np.linspace(a,b,int(np.linalg.norm(a[0]-b))+2,dtype='f').reshape(-1,3))
    grid = np.zeros(shape, dtype='f')
    grid[tuple(np.rint(np.concatenate(samples)).astype(int).T)] = 1.
    cavity = np.zeros(len(q), dtype='f')
    for span, weight in ((1.2,.36),(3.1,.29),(6.,.22)):
        shell = gaussian_filter(grid, span, mode='constant', truncate=2.65)
        pull = map_coordinates(shell, (q+normals*1.73*span).T, order=1)
        cavity += weight*np.clip((pull*span-.11)*2.6,0,1)
    soil = np.clip(1.-xyz[:,1]/.31,0,1)**2
    data[:,10:13] *= (1.-.49*cavity-.19*soil)[:,None]


class Yard(Fabric):
    def part(self, i, x=0, y=0, z=0, turn=0):
        return self.at(x,y,z,turn,stage=i/255.)

    def emit(self, name):
        # Sort once. Every group occupies a contiguous slice of both streams.
        self.faces.sort(key=lambda f:f[2])
        occlusion.counts=[]
        for pts,_,_,_ in self.faces:
            n = cross(sub(pts[1][:3],pts[0][:3]),sub(pts[-1][:3],pts[0][:3]))
            if sum(x*x for x in n) >= 1e-15:
                occlusion.counts.append(len(pts))
        dims = np.abs(np.array([p[:3] for face,*_ in self.faces for p in face])).max(0)*2.
        print(name, np.round(dims[[0,2]],2), len(self.faces), 'faces', flush=True)
        self.save(name, tuple(np.ceil(dims[[0,2]]*50.)*.02), occlusion)


def lathe(b, profile, n, m, color, tag, sweep=1., warp=0., spin=0.):
    # Profile goes from foot to lip. The inside of a turned pot returns
    # downward on the same contour. A slight flute disturbs machine edges.
    def section(i, p):
        radius, y = p
        s = (i%n)*tau/n+spin
        r = radius*(1.+warp*(sin(s*3.+y*1.26)+.47*sin(s*5.-y*1.72)))
        return (r*cos(s),y,r*sin(s))
    for k,(low,high) in enumerate(zip(profile,profile[1:])):
        for i in range(n):
            a,c = section(i,low),section(i+1,low)
            d,e = section(i,high),section(i+1,high)
            uv = [(u*sweep,v) for u,v in ((i/n,-low[1]),((i+1)/n,-low[1]),((i+1)/n,-high[1]),(i/n,-high[1]))]
            b.face([a,c,e,d],m,dark(color,.77 if k==0 else 1.),uv,tag)


def roll(b, length, r, tint, tag, n=14):
    # A longitudinal object along local Z. Vary the ends independently
    # and turn the cut field so each log catches a different set of rings.
    wood = tag==BARK
    cover = tag==WRAP
    phase = b.r.uniform(0,tau)
    amount = (.098 if n<13 else .074) if wood else .036
    end = length*.5
    cap = HEART if wood else WRAP if cover else TWIST
    barrel = [(-end,.89),(-end+.044,.985),(-end*.49,1.024),
              (end*.57,1.036),(end-.041,.982),(end,.90)]
    if wood: barrel = [(-end,1.),(0.,.977),(end,.928)]
    split = n<13 and wood and b.r.random()<.64
    def radial(i):
        a = (i%n)*tau/n
        k = 1.+amount*(cos(3.*a+phase)+.72*sin(5.*a-phase*.87))
        if split: k = min(k, .403/max(.19,cos(a+phase)))
        return a,k
    def p(i, z, w):
        a,k = radial(i)
        radius = k*w*r*(1.+sin(phase+.77*z+a*2.)*amount*.46)
        return (radius*cos(a)+z*.006*sin(phase),radius*sin(a),z+.011*cos(a*2.+phase))
    for i in range(n):
        for (a,wa),(d,wd) in zip(barrel,barrel[1:]):
            span = tau*r*(1.5 if wood else .57)
            uv = [(phase+u*span,v*(1.12 if wood else .72)) for u,v in ((i/n,a),(i/n,d),((i+1)/n,d),((i+1)/n,a))]
            sliced = split and min(radial(i)[1],radial(i+1)[1])<.84
            b.face([p(i,a,wa),p(i,d,wd),p(i+1,d,wd),p(i+1,a,wa)], OAK,
                   PINE if sliced else tint,uv,WOOD if sliced else tag)
    for z,w in (barrel[0],barrel[-1]):
        pts = [p(i,z,w) for i in range(n)]
        if z>0: pts.reverse()
        if wood:
            edge = [(x*.92,y*.92,v) for x,y,v in pts]
            for a,d,e,f in zip(pts,pts[1:]+pts[:1],edge[1:]+edge[:1],edge):
                b.face([a,d,e,f],OAK,SNAG,fx=BARK)
            pts = edge
        uv = [(.5+.455*(cos(phase)*x+sin(phase)*y)/r,.5+.455*(cos(phase)*y-sin(phase)*x)/r) for x,y,_ in pts]
        b.face(pts,OAK,dark((.902,.77,.584),b.r.uniform(.69,1.)) if wood else tint,uv,cap)


def stacks(b, wrapped):
    # A single disconnected stack, every roll has its own centre of mass.
    r = .584 if wrapped else .626
    color = b.r.choice([(.177,.205,.219),(.255,.303,.287),(.788,.819,.743)])
    for i in range(3 if b.variant else 5):
        x = (i-1 if i<3 else i-3.5)*r*2.05
        y = r*(.944 if i<3 else 2.692)
        if wrapped and b.variant: color=(.151,.203,.187)
        with b.part(i,x,y,b.r.uniform(-.156,.166),b.r.uniform(-.042,.041)):
            shade = color if wrapped else b.r.choice([(.766,.589,.304),(.63,.559,.332),(.712,.551,.302)])
            roll(b,1.29,r,dark(shade,b.r.uniform(.87,1.)),WRAP if wrapped else HAY,32)
            if not wrapped:
                for j in range(398):
                    a = tau*b.r.random()
                    z = b.r.uniform(-.643,.645)
                    radius = r*(1.009+.033*b.r.random()-.069*abs(z)**4)
                    u = radius*cos(a)
                    v = radius*sin(a)
                    out = b.r.uniform(.024,.083)
                    b.face([(u,v,z),(u+.008*cos(a),v+.008*sin(a),z+.009),
                            (u-out*sin(a),v+out*cos(a)-.012,z+.023)],LIME,dark(shade,b.r.uniform(.74,1.)),fx=WOOD,both=True)


def logs(b):
    for i in range(2):
        with b.part(i):
            b.box(0,.072,(-1 if i==0 else 1)*1.21,3.64,.172,.174,OAK,SNAG,WOOD)
    group = 2
    for layer,count in enumerate((9,8,6) if b.variant else (9,8,7,6,5)):
        dy = b.r.uniform(-.016,.013)
        for j in range(count):
            # Bundle most of a course in pairs, retaining free upper trunks.
            x = (j-count*.5+.5)*.396
            y = .341+layer*.335+dy+.018*sin(11.*j+layer)
            with b.part(group,x,y,b.r.uniform(-.383,.289),b.r.uniform(-.023,.024)):
                tint = b.r.choice([(.425,.367,.341),(.397,.356,.274),(.389,.335,.302),SNAG])
                roll(b,b.r.uniform(3.28,4.06),b.r.uniform(.158,.219),tint,BARK,16)
            if layer>=3 or j%3==2 or j==count-1: group+=1


def plant(b, length, width, count=11, wax=0., family=0):
    # Cupped rosettes, central vein and a split fold at the tip.
    for i in range(count):
        a = 2.39996*i+b.r.uniform(-.35,.35)
        t = i/(count-1)
        h = length*(.66+.34*t)*b.r.uniform(.88,1.1)
        w = width*b.r.uniform(.64,1.12)
        reach = h*(1.-.84*t)
        leaf = b.r.choice([(.342,.457,.223),(.277,.398,.237),(.407,.502,.228)]) if not family else (
            b.r.choice([(.34,.239,.209),(.385,.259,.257)]) if family==1 else
            b.r.choice([(.319,.482,.407),(.378,.496,.397),(.28,.429,.354)]))
        tint = dark(leaf,(.77+.33*t)*b.r.uniform(.81,1.16))
        with b.at(turn=a):
            prev = None
            for k in range(7):
                u = k/6.
                v = (.009 if k==6 else .044+sin(u*pi)**(.82 if wax else .478))
                side = sin(a*11.+u*2.04)*.092*h*u
                y = (u*(.57+.43*t)+.219*sin(pi*u))*(.888+.53*wax)*h
                section = [(side+w*s*v,y+abs(s)*w*.343*v+sin(a*13.+k*1.358)*s*.009,
                            reach*u-abs(s)*w*.132*v) for s in (-1,0,1)]
                if prev:
                    for j in (0,1):
                        b.face([prev[j],prev[j+1],section[j+1],section[j]],LIME,tint,
                               [(j*.5,u-1/6),((j+1)*.5,u-1/6),((j+1)*.5,u),(j*.5,u)],
                               LEAF,shade=(.74+.26*u,.74+.26*u,.793+.207*u,.793+.207*u),both=True)
                prev = section


def raised(b):
    # Kitchen garden with upright pegs, soil below the lip and three cultivars.
    for i,side in enumerate((-1,1)):
        with b.part(i):
            for z in range(2):
                b.box(0,.039+.147*z,.602*side,3.31,.142,.057,OAK,dark(NAT,.94-z*.17),WOOD)
            for x in (-1.58,.2,1.58):
                b.box(x,.132,.656*side,.074,.366,.067,OAK,ASH,WOOD)
                for y in (.047,.182):
                    b.rod((x,y,.68*side),(x,y,.699*side),.011,RUST,RAIL)
        with b.part(i+2):
            b.box(1.61*side,.116,0,.068,.306,1.17,OAK,ASH,WOOD)
    for j in range(4):
        with b.part(j+4,-1.17+.78*j):
            b.box(0,.063,0,.784,.283,1.182,SOIL,dark(NAT,.646+.29*b.r.random()))
            for k in range(2):
                for i in range(2):
                    with b.at(-.202+.412*i+b.r.uniform(-.049,.049),.194,
                              -.268+.516*k+b.r.uniform(-.035,.035),b.r.uniform(-.1,.1)):
                        if j==1 and k==0 and i==0: continue
                        if b.variant and b.r.random()<.134: continue
                        plant(b,b.r.uniform(.192,.373),.067,9,.129,([1,0,0,0] if b.variant else [0,0,1,2])[j])
    # A sun-bleached plant label at each end.
    with b.part(5):
        b.box(-.55,.346,.254,.022,.32,.014,OAK,PINE,WOOD)
        b.box(-.55,.497,.254,.145,.081,.016,LIME,WHITE,PAINT)


def planters(b):
    for i,(x,z,r,h) in enumerate(((-.773,.069,.311,.58),(-.201,-.14,.246,.77),
                                   (.255,.136,.222,.426),(.783,-.025,.29,.479),
                                   (-.131,.34,.141,.238))):
        with b.part(i,x,0,z,b.r.random()*tau):
            shade = b.r.choice([(.664,.346,.214),(.708,.421,.272),(.645,.395,.266),(.257,.422,.453)])
            if b.variant: h*=.77+.38*b.r.random()
            lathe(b,[(r*f,h*g) for f,g in ((.52,-.06),(.56,.07),(.74,.22),(.98,.54),(1.,.73),
                    (.88,.891),(.937,.901),(.943,.97),(.914,1.),(.829,1.),(.827,.94),(.849,.81))],
                    42,LIME,shade,CLAY,1.,.009)
            b.rod((0,h*.17,0),(0,h*.871,0),r*.61,SOIL,RAIL,20,r*.845)
            with b.at(y=h*.85):
                plant(b,r*b.r.uniform(1.11,2.22),r*.146,18,.764,2 if i%3 else 0)
                if i in (0,1,3): plant(b,r*b.r.uniform(.98,1.411),r*.154,11,.77,2)


def canopy(b):
    # Split the slats and cloth into lengths that can leave each rafter.
    for i in range(2):
        x = (-1 if i==0 else 1)*2.07
        for j in range(2):
            z = (-1 if j==0 else 1)*1.358
            with b.part(2*i+j,x,0,z):
                b.box(0,1.094,0,.155,2.421,.165,OAK,ASH,WOOD)
                b.box(0,.122,0,.218,.346,.221,RUST,SLATE,PAINT)
                b.beam((0,1.645,0),(0,2.26,-z*.47),.102,.096,OAK,ASH,WOOD)
                b.beam((0,1.775,0),(-x*.25,2.16,0),.090,.087,OAK,PINE,WOOD)
                for y in (.09,.21,1.822,2.23):
                    b.rod((0,y,-.116),(0,y,.116),.021,RUST,RAIL,6)
        with b.part(4+i):
            b.box(x,2.294,0,.186,.21,3.217,OAK,NAT,WOOD)
            b.box(0,2.184,(-1 if i==0 else 1)*1.47,4.68,.184,.098,OAK,ASH,WOOD)
    for i in range(21):
        with b.part(6+i):
            b.box(0,2.44,-1.543+i*.154,4.855+b.r.uniform(-.09,.09),
                  .096,.091,OAK,dark(NAT,b.r.uniform(.65,1.)),WOOD)
    for strip in range(1 if b.variant else 3):
        tint = [(.83,.734,.588),(.869,.784,.627),(.799,.731,.616)][strip]
        with b.part(27+strip):
            def vertex(i,j):
                u,v = i/28., j/8.
                drop = (sin(u*pi)**.795)*(.273+.051*strip+.11*sin(v*pi))
                return (-2.07+u*4.14,2.184-drop+.021*sin(17.*u+v*.67)+.016*cos(v*8.),
                        -1.336+.903*strip+.84*v+.067*sin(u*pi)*sin(v*2.5+strip))
            for i in range(28):
                for j in range(8):
                    cells = ((i,j),(i+1,j),(i+1,j+1),(i,j+1))
                    b.face([vertex(*p) for p in cells],LIME,tint,
                           [(x/28.,z/8.) for x,z in cells],LINEN,both=True)
        for side in (-1,1):
            with b.part(4 if side<0 else 5):
                b.box(2.06*side,2.19,-.921+.903*strip,.12,.071,.884,OAK,PINE,WOOD)


def bin_skip(b):
    # Tapered steel commercial bin, perimeter rail, front lugs and one lid ajar.
    tint = (.425,.179,.143) if b.variant else (.177,.327,.342)
    for i,x in enumerate((-.984,.984)):
        with b.part(i):
            for z in (-.492,.492):
                b.box(x,.191,z,.17,.135,.085,RUST,RAIL,PAINT)
                b.rod((x-.051,.103,z),(x+.051,.103,z),.116,TAR,BLACK,13,fx=RUBBER)
                b.rod((x-.056,.103,z),(x+.056,.103,z),.051,RUST,ZINC)
            b.box(x*1.091,.78,0,.074,1.119,1.323,RUST,tint,PAINT)
            b.box(x*1.183,.924,0,.158,.136,.983,RUST,dark(tint,.873),PAINT)
            b.box(x*1.183,.924,-.493,.108,.082,.012,TAR,BLACK,RUBBER)
            b.box(x*1.13,1.351,0,.114,.091,1.52,RUST,STEEL,PAINT)
        s = 1 if i else -1
        with b.part(i+2):
            for shift in (-.025,.025):
                b.face([(-1.073,.224,.545*s+shift),(1.073,.224,.545*s+shift),
                        (1.073,1.344,.684*s+shift),(-1.073,1.344,.684*s+shift)],
                       RUST,tint,fx=PAINT,both=True)
            b.box(0,1.332,s*.688,2.244,.098,.103,RUST,STEEL,PAINT)
            b.box(0,.241,s*.555,2.198,.094,.102,RUST,OIL,PAINT)
            for j in range(7):
                x = (j-3)*.318
                b.beam((x,.266,.56*s),(x,1.31,.698*s),.063,.074,RUST,dark(tint,1.12),PAINT)
            for x in (-.949,.949):
                for k in range(5):
                    b.box(x,1.137-k*.109,s*(.697-.0137*k),.087,.107,.021,LIME,WHITE if k%2 else RUSSET,PAINT)
        with b.part(4+i):
            for j in range(10):
                x = s*.531+(j-4.5)*.106
                b.beam((x,1.401,.716),(x,1.438+(0. if b.variant else i*.171),-.762),.101,.065,TAR,SLATE,RUBBER)
            b.box(s*.531,1.423+(0. if b.variant else i*.171),-.748,1.046,.073,.062,TAR,BLACK,RUBBER)
    with b.part(6):
        b.box(0,.23,0,2.138,.09,1.108,RUST,RAIL)


def pallet(b):
    # A crossboard, runners and individually stepped boards at full scale.
    for i in range(3):
        x = (i-1)*.502
        b.box(x,.017,0,.148,.034,.977,OAK,NAT,WOOD)
        for z in (-.413,0.,.413):
            b.box(x,.063,z,.148,.067,.137,OAK,ASH,WOOD)
        b.box(0,.107,(i-1)*.409,1.154,.031,.149,OAK,NAT,WOOD)
    for i in range(8):
        b.box((i-3.5)*.148,.139,0,.112,.031,.981,OAK,dark(NAT,b.r.uniform(.78,1.)),WOOD)


def freight(b):
    for j in range(2):
        x = -.701+j*1.402
        for k in range((3 if b.variant else 6) if j else 1):
            with b.part(1+k if j else 0,x,k*.158-.012,0,b.r.uniform(-.055,.055)): pallet(b)
        if j: continue
        for k in range(3):
            with b.part((4 if b.variant else 7)+k,x,.164+.366*k,0.,b.r.uniform(-.017,.017)):
                for u in (-.272,.272):
                    for v in (-.226,.226):
                        b.box(u,.182,v,.534,.36,.443,LIME,dark(PINE,b.r.uniform(.86,1.)),PAINT)
                        b.box(u,.364,v,.082,.009,.428,LIME,ASH,PAINT)
                        b.box(u,.178,v,.553,.02,.451,LIME,ASH,PAINT)
                for u in (-.327,.327): b.box(u,.179,0,.041,.374,.916,LIME,SLATE,RUBBER)


def bumper(b):
    for i in range(3):
        a = -.9+.6*i
        with b.part(i):
            # Trapezoid with two channels cut at the top edge.
            yz = [(-.032,-.136),(.123,-.136),(.19,-.07),(.19,.07),(.123,.136),(-.032,.136)]
            for p,q in zip(yz,yz[1:]+yz[:1]):
                b.face([(a,*p),(a+.597,*p),(a+.597,*q),(a,*q)],STONE,NAT,both=True)
            b.face([(a,*p) for p in yz],STONE,NAT,both=True)
            b.face([(a+.597,*p) for p in yz[::-1]],STONE,NAT,both=True)
            for j in (-1,1):
                b.beam((a+.24,.122,j*.139),(a+.24,.192,j*.065),.266,.009,LIME,GOLD,PAINT)
            b.rod((a+.494,.183,0),(a+.494,.211,0),.032,RUST,RAIL)


def tin(b):
    # Folded zinc tool store, handrails, a return at the foot, paired vents.
    color = (.574,.251,.191) if b.variant else (.386,.48,.47)
    for i,(angle,z,w) in enumerate(((0.,-1.262,3.29),(pi,1.262,3.29),
                                     (pi*.5,-1.633,2.51),(-pi*.5,-1.633,2.51))):
        with b.part(i,0,0,0,angle):
            if i==1: z = -z
            for j in range(2 if i==0 else 1):
                size = (w-1.28)*.5 if not i else w
                x = (.64+size*.5)*(2*j-1) if not i else 0.
                b.box(x,1.014,z,size,2.189,.068,IRON,NAT)
                ribs = int(size/.14)
                for k in range(ribs):
                    b.box(x+size*((k+.5)/ribs-.5),1.021,z-.044,.028,2.172,.048,RUST,color,PAINT)
                for y in (.031,2.068): b.box(x,y,z-.068,size,.086,.045,RUST,SLATE,PAINT)
            for x in (w*.5,-w*.5):
                b.box(x,1.034,z,.112,2.246,.14,RUST,color,PAINT)
            if i<2:
                b.face([(-w*.5,2.064,z),(w*.5,2.064,z),(0,2.642,z)],IRON,NAT,both=True)
                for j in range(4):
                    b.box(0,2.218+j*.066,z-.038,.544,.038,.099,RUST,SLATE,PAINT)
    for i in range(2):
        s = (-1 if i==0 else 1)
        with b.part(4+i,s*.321,0,-1.321):
            b.box(0,1.023,0,.634,2.057,.084,RUST,color,PAINT)
            for j in range(5):
                b.box((j-2)*.119,1.012,-.049,.048,1.947,.031,RUST,dark(color,.93),PAINT)
            for j in (.21,1.811):
                b.box(.274*s,j,-.076,.223,.063,.033,RUST,SLATE,PAINT)
            b.box(-.24*s,.978,-.087,.037,.173,.079,RUST,RAIL)
        with b.part(6+i):
            for j in range(23):
                z = (j-11)*.133
                b.beam((0,2.688,z),(s*1.878,2.104,z),.142,.064,RUST,RAIL if j%2 else SLATE,PAINT)
                b.beam((0,2.713,z),(s*1.878,2.129,z),.025,.09,RUST,STEEL,PAINT)
            b.box(s*1.844,2.052,0,.104,.148,3.076,RUST,color,PAINT)
    with b.part(8):
        b.box(0,2.74,0,.166,.116,3.086,RUST,STEEL,PAINT)


def rack(b):
    # The open south side shows the ends of the firewood. Keep the ends
    # irregular but leave a little air between the top layer and its eave.
    for i in (0,1):
        x = (2*i-1)*1.443
        with b.part(i):
            for s in (-1,1):
                b.box(x,1.037,s*.548,.126,2.261-.159*s,.122,OAK,NAT,WOOD)
            for j in range(7):
                b.box(x,.217+.264*j,0,.074,.131,1.169,OAK,ASH,WOOD)
            b.beam((x,2.257,-.734),(x,2.046,.716),.132,.105,OAK,PINE,WOOD)
            b.box(0,.124,(2*i-1)*.455,3.022,.188,.18,OAK,NAT,WOOD)
        with b.part(i+2):
            b.beam((x,1.883,.597),(x*.372,.192,.597),.104,.085,OAK,PINE,WOOD)
            b.box(0,.223,(2*i-1)*.278,2.92,.072,.554,OAK,ASH,WOOD)
        with b.part(i+4):
            for j in range(11):
                u = (1.5+j*3.)
                xx = u*.053*(2*i-1)
                b.beam((xx,2.343,-.839),(xx,2.094,.858),.165,.092,RUST,RAIL,PAINT)
                b.beam((xx,2.388,-.839),(xx,2.139,.858),.035,.074,RUST,ZINC,PAINT)
    for j in range(5 if b.variant else 9):
        count = 15-j%2 if j<7 else (12 if j==7 else 8)
        with b.part(6+j):
            for k in range(count):
                x=(k-(count-1)*.5)*.181
                with b.at(x,.331+j*.156,b.r.uniform(-.126,.091),b.r.uniform(-.091,.092)):
                    roll(b,b.r.uniform(.854,1.096),b.r.uniform(.079,.117),SNAG,BARK,10)


def spool(b):
    for i in range(2):
        # Coiled sealing cable with plank cheeks, tie bolts and an open bore.
        x = 1.413*i-.713
        h = .648-.137*i
        with b.part(i,x,0,0,i*.39):
            for j in (0,1):
                y = j*h
                lathe(b,[(.109,y),(.674-i*.114,y),(.674-i*.114,y+.078),(.109,y+.078),(.109,y)],
                      28,OAK,NAT,WOOD)
                for k in range(7):
                    a = k*tau/7.
                    p = (cos(a)*.223,sin(a)*.223)
                    b.rod((p[0],y+.074,p[1]),(p[0],y+.091,p[1]),.033,RUST,OIL,6)
            lathe(b,[(.104,.063),(.462,.063),(.462,h+.02),(.104,h+.02),(.104,.063)],32,TAR,BLACK,RUBBER)
            for k in range(10-i*2):
                y = .079+k*.056
                lathe(b,[(.456,y),(.476,y+.012),(.482,y+.033),(.47,y+.048),(.456,y+.056)],
                      27,TAR,(.737,.282,.116) if i and b.variant else (BLACK if not i else SLATE),RUBBER)


if __name__ == '__main__':
    for seed,(name,build) in enumerate(dict(
            greens=raised, bales=lambda b: stacks(b,False), silage=lambda b: stacks(b,True),
            rounds=logs, shelter=rack, stops=bumper, hopper=bin_skip, skids=freight,
            canopy=canopy, pots=planters, store=tin, reels=spool).items()):
        for variant in range(1 if name=="stops" else 2):
            yard = Yard(38071+seed+variant*819)
            yard.variant=variant
            build(yard)
            yard.emit(name+("_b" if variant else ""))
