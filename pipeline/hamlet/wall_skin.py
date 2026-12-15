"""[FICTIONAL] Generate broken edges for the five facade finishes.
The same closed outlines drive the outer surface, the exposed depth,
small fractures, moving cap and lighting. No game stats enter the bake.
Run from the project root after facade_survey.gd and wall_spots.py.
"""
from pathlib import Path
from math import sin, cos, pi, sqrt
import cv2
import numpy as np
import struct

WORK=Path('.work/walls51')
C=320
K=192
TAU=2*pi
THETA=np.arange(K)/K*TAU
DIR=np.column_stack((np.cos(THETA),np.sin(THETA)))
GRID=(np.arange(C)+.5)*2/C-1
X,Y=np.meshgrid(GRID,GRID)
R=np.hypot(X,Y)
A=np.arctan2(Y,X)
cv2.setNumThreads(1)


def normalize(v):
    return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)


def radii(rng,kind):
    # Five silhouettes. Let longer faults follow the wood fibre. Rolled
    # sheet has long, almost straight splits in the other direction.
    sx,sy=[(1.,.83),(.97,1.),(1.,.92),(.76,1.12),(1.27,.59)][kind]
    ang=rng.uniform(-.41,.41) if kind<3 else rng.uniform(-.104,.104)
    x,y=np.abs(np.cos(THETA+ang))/sx,np.abs(np.sin(THETA+ang))/sy
    exponent=[4.,2.7,2.21,3.65,5.][kind]
    r=.534/np.power(x**exponent+y**exponent,1./exponent)
    for n,a in [(9,.117),(19,.073),(42,.043),(85,.018),(K,.013)]:
        knots=np.linspace(0,K,n,endpoint=False)
        scales=rng.uniform(-1.,1.,n)
        r+=np.interp(np.arange(K),knots,scales,period=K)*a
    if kind in [3,4]:
        weight=(y*sy)**6 if kind==3 else (x*sx)**6
        r+=rng.uniform(-.046,.117,K)*weight
    if kind==0:
        # Broken courses step at different heights on either side.
        q=np.sin(THETA)*r
        r+=np.clip(np.round((q+.03)/.175)*.175-(q+.03),-.06,.06)*np.sin(THETA)**3
    r=np.clip(r,.181,.837)
    return r


def sampled(r):
    # Ray/polygon intersections agree with the triangles right to the
    # tips. Linear interpolation of the radii would round the torn lip.
    f=np.mod(A/TAU,1.)*K
    i=np.floor(f).astype(int)%K
    angle=(f-np.floor(f))*TAU/K
    return np.sin(TAU/K)/(np.sin(angle)/r[(i+1)%K]+np.sin(TAU/K-angle)/r[i])


def grain(rng,grid):
    field=rng.standard_normal((grid,grid)).astype('float32')
    return cv2.resize(field,(C,C),interpolation=cv2.INTER_CUBIC)


def imprint(rng,kind,r):
    bound=sampled(r)
    gap=R-bound
    # Encode the cut as a narrow continuous band. This keeps the gap
    # stable on oblique surfaces. No crack can cut a second hole.
    # A one-texel overlap keeps bilinear sampling off the very tips
    # and holds the intact skin under the breakaway face at its edge.
    core=np.clip(.5-(gap+2./C)*9.,.0,1.)
    dust=grain(rng,96)
    flakes=grain(rng,30)
    bright=grain(rng,215)*.08+flakes*.073+dust*.095
    scar=np.clip((.16+.035*flakes+.027*dust-gap)*4.74,0.,1.)
    fresh=np.clip(scar*(.82+bright),.0,1.)
    chalk=np.clip((.48+.36*flakes+.17*dust+.29*bright)*scar,0.,1.)
    trails=np.zeros((C*3,C*3),'uint8')

    def fault(a,b,weight,branches):
        n=int(8+np.linalg.norm(b-a)*52)
        p=b-a
        side=np.array([-p[1],p[0]])/max(1.e-9,np.linalg.norm(p))
        t=np.linspace(0,1,n)
        jitter=np.zeros(n)
        for m in (4,8,n):
            jitter+=np.interp(t,np.linspace(0,1,m),rng.uniform(-1.,1.,m))*.126/m
        path=a[None,:]+p*t[:,None]+side[None,:]*jitter[:,None]
        path=np.rint((path+1.)*1.5*C).astype('int32')
        for j in range(n-1):
            ink=int((1.-t[j]**1.7)*255)
            cv2.line(trails,path[j],path[j+1],ink,max(1,round(weight*(1.-.78*t[j]))),cv2.LINE_AA)
        if branches:
            for i in range(branches):
                m=rng.uniform(.36,.83)
                start=path[round(m*(n-2))]/(1.5*C)-1
                fault(start,start+(1.-m)*p+side*rng.uniform(-.19,.19),weight*.56,0)

    count=[10,14,13,5,24][kind]
    for _ in range(count):
        index=rng.integers(K)
        v=DIR[index]
        a=v*(r[index]-.046)
        b=v*(r[index]+rng.uniform(.081,.42))+rng.uniform(-.124,.124,2)
        if kind==4: b[1]=a[1]+rng.uniform(-.012,.012)
        if kind==3: b[0]=a[0]+rng.uniform(-.013,.013)
        fault(a,b,rng.uniform(1.7,4.2),rng.integers(1,4) if kind<3 else 0)
    for _ in range(261):
        i=rng.integers(K)
        at=(r[i]+rng.beta(1.,3.)*.412)*DIR[i]
        cv2.ellipse(trails,np.rint((at+1.)*1.5*C).astype(int),(int(rng.uniform(1,7)),int(rng.uniform(1,4))),rng.uniform(0,180),0.,360,int(rng.uniform(113,250)),-1,cv2.LINE_AA)
    cracks=cv2.resize(trails,(C,C),interpolation=cv2.INTER_AREA)/255.
    stop=np.minimum(np.minimum(1.-abs(X),1.-abs(Y))*11.4,1.)
    return np.rint(np.stack((core,fresh*stop,cracks*stop,chalk*stop),axis=2)*255).astype('uint8')


# Triangles are built face-forward. Reverse winding once on export for Godot.
class Skin:
    def __init__(self):
        self.parts=[]
        self.faces=[]
        self.start=0
        self.centers=[]

    def draw(self,points,triangles,uv,layer,style,paint,center=None,flat=False,normal=None):
        points=np.asarray(points)
        triangles=np.asarray(triangles,int)
        a,b,c=np.moveaxis(points[triangles],1,0)
        n=np.cross(b-a,c-a)
        keep=np.linalg.norm(n,axis=-1)>1.e-9
        triangles=triangles[keep]
        n=n[keep]
        if not len(n):return
        def expand(value,k=1):
            return np.broadcast_to(np.asarray(value).reshape(-1,k),(len(points),k))
        v=np.column_stack([points,np.zeros_like(points),uv,expand(layer),expand(style),expand(paint,4)])
        if flat:
            v=v[triangles.ravel()]
            v[:,3:6]=np.repeat(normalize(n),3,axis=0)
            # A front projection collapses to a stripe on the inside of
            # an edge. Give every cut facet a planar metric chart normal
            # to its thickest axis, including the thin shard undersides.
            if 1.<=style<3.:
                axis=np.argmax(np.abs(v[:,3:6]),axis=1)
                step=.933 if layer>=16 else .604
                for j,indices in enumerate([(2,1),(0,2),(0,1)]):
                    choose=(axis==j)
                    v[choose,6:8]=v[choose][:,indices]*[step,-step]+[.364,.236]
            triangles=np.arange(len(v)).reshape(-1,3)
        elif normal is not None:
            v[:,3:6]=normal
        else:
            for j in range(3):
                np.add.at(v[:,3:6],triangles[:,j],n)
            v[:,3:6]=normalize(v[:,3:6])
        self.parts.append(v)
        if center is not None:self.centers.append(np.tile(center,(len(v),1)))
        self.faces.append(triangles[:,::-1]+self.start)
        self.start+=len(v)

    def save(self,path):
        v=np.concatenate(self.parts,axis=0).astype('<f')
        f=np.concatenate(self.faces,axis=0).astype('<i')
        # Eliminate collinear fragments and vertices they alone used.
        a,b,c=np.moveaxis(v[f,:3],1,0)
        f=f[np.linalg.norm(np.cross(b-a,c-a),axis=-1)>2.e-8]
        chosen,where=np.unique(f.ravel(),return_inverse=True)
        v=v[chosen]
        assert np.allclose(np.linalg.norm(v[:,3:6],axis=-1),1.,atol=1.e-4)
        assert np.isfinite(v).all()
        with path.open('wb') as out:
            out.write(struct.pack('<III',len(v),f.size,int(bool(self.centers))))
            for i,j in [(0,3),(3,6),(6,8),(8,10),(10,14)]:
                out.write(v[:,i:j].tobytes())
            if self.centers:
                centers=np.concatenate(self.centers,axis=0)[chosen].astype('<f')
                assert centers.shape==(len(v),4)
                out.write(centers.tobytes())
            out.write(where.astype('<i').tobytes())
        return len(v),len(f)


def scan_data(key):
    im=cv2.imread(str(WORK/(key+'_disp_1k.png')),cv2.IMREAD_UNCHANGED)
    return im.astype('float32')/65535.


def lookup(im,uv):
    x,y=(uv*1024.-.5).astype('float32').T
    return cv2.remap(im,x,y,cv2.INTER_LINEAR,borderMode=cv2.BORDER_WRAP).reshape(-1)


def loops(size,count=K):
    j=np.arange(size-1)[:,None]*count
    a=(j+np.arange(count)).ravel()
    b=(j+(np.arange(count)+1)%count).ravel()
    return np.concatenate((np.array([a,b,a+count]).T,np.array([b,b+count,a+count]).T))


def colors(rng,length,base,variation=.15):
    samples=rng.uniform(1.-variation,1.+variation,(length,1))
    return np.column_stack((np.clip(samples*base,0.,1.),rng.uniform(.19,.81,length)))


def substrate(r,kind,variant):
    # Make the inner course follow the chipped lip without carrying
    # its narrowest tears all the way across the exposed masonry.
    import shapely as geo
    from scipy.spatial import Delaunay,cKDTree
    rng=np.random.default_rng(500000+kind*13+variant)
    radius=r*[.861,.906,.821,.834,.857][kind]
    for _ in range(23):
        radius=np.minimum(radius,np.minimum(np.roll(radius,-1),np.roll(radius,1))*1.019)
    outer=radius[:,None]*DIR
    contour=geo.Polygon(outer)
    # Triangulate a staggered field with irregular spacing. Keep the
    # edge discs empty, so every original edge belongs to a triangle.
    spacing=[.015,.014,.0129,.029,.026][kind]
    a,b=np.meshgrid(np.arange(-70,71),np.arange(-83,84))
    xy=np.column_stack(((a+.5*(b%2)).ravel(),b.ravel()*sqrt(3)/2))
    xy=(xy+rng.uniform(-.29,.29,xy.shape))*spacing
    xy=xy[geo.contains_xy(contour,xy[:,0],xy[:,1])]
    ends=np.roll(outer,1,axis=0)
    centers=.5*(ends+outer)
    limits=np.linalg.norm(centers-outer,axis=1)+spacing*.24
    hit=cKDTree(xy).query_ball_point(centers,limits)
    keep=np.ones(len(xy),bool)
    for items in hit:keep[items]=False
    p=np.vstack((outer,xy[keep]))
    f=Delaunay(p).simplices
    pts=p[f].mean(axis=1)
    f=f[geo.contains_xy(contour,pts[:,0],pts[:,1])]
    # A triangulated simple polygon has two faces for each interior
    # point, plus the number of boundary vertices less two.
    pairs=f[:,[0,1,1,2,2,0]].reshape(-1,2)
    edges,counts=np.unique(np.sort(pairs,axis=1),axis=0,return_counts=True)
    outline=edges[counts==1]
    assert len(outline)==K and outline.max()<K and not (counts>2).any()
    assert np.all(np.isin(np.diff(outline,axis=1),[1,K-1]))
    assert len(f)==len(p)*2-K-2
    return p,f


def wall_base(batch,rng,kind,variant,r,scan):
    p,faces=substrate(r,kind,variant)
    uv_center=[[.436,.261],[.484,.558],[.686,.467]][variant]
    scan_no=1 if kind==1 and variant==2 else 0
    if scan_no:uv_center=[.417,.845]
    uv=p*[.544,-.544]+uv_center
    height=lookup(scan[scan_no],uv)
    # The depth of render varies across the underlying clay and mortar.
    # Build concrete from displacement measured on individual grains.
    if kind in (0,1):
        relief=np.clip((height-.849)*(.127 if not scan_no else .201),-.074,.016)
        z=(-.102 if kind==0 else -.054)+relief
        rgb=[.789,.754,.734] if kind==0 else [.932,.905,.828]
        layer=16+scan_no
    elif kind==2:
        uv=p*[.765,-.765]+uv_center
        z=-.076+np.clip((lookup(scan[3],uv)-.482)*.091,-.031,.026)
        z+=.027*(lookup(scan[2],uv*2.)-.687)
        rgb=[.912,.919,.948]
        layer=19
    else:
        z=-.179+.012*np.sin(p[:,1]*18.+p[:,0])
        rgb=[.361,.331,.313] if kind==3 else [.482,.397,.34]
        layer=5 if kind==3 else 6
        uv*=1.082
    z=z.reshape(-1)
    z[:K]=np.minimum(z[:K],-.042)
    ink=colors(rng,len(p),rgb,.042 if kind<2 else .088)
    xyz=np.column_stack((p,z))
    batch.draw(xyz,faces,uv,layer,0.,ink)
    return xyz[:K]


def edges(batch,rng,kind,variant,r,base):
    idx=np.arange(K)
    waves=np.interp(idx,np.linspace(0,K,23,endpoint=False),rng.uniform(.0,1.,23),period=K)
    lift=[.043,.026,.051,.137,.067][kind]*waves
    if kind==3:lift+=.05*np.maximum(.0,np.sin(THETA*16.))
    noise=rng.uniform(-.012,.012,K)
    def layer(radius,z):
        return np.c_[DIR*np.asarray(radius)[:,None],np.broadcast_to(z,(K,))]
    steps=[
        layer(r+.043,-.027),
        layer(r+.019+noise*.41,lift*.21-.003),
        layer(r-.008+noise*.63,lift+noise),
        layer(r*.956,-.047+noise+lift*.22),
        layer(r*.923,-.081+noise*1.63),
        layer(r*.851+.018,-.111+noise*1.77),
        base
    ]
    if kind<3:
        # The surface coat, fractured core and inner bed break on
        # different lines. Keep the overhang narrower on the plaster.
        cap=[.018,.008,.017][kind]
        shift=base[:,:2]-DIR*r[:,None]
        shiftz=base[:,2]
        crown=DIR*r[:,None]
        steps=[layer(r+.013,-.011)]
        tangent=np.column_stack((-DIR[:,1],DIR[:,0]))
        for k,(turn,height,noise_amt) in enumerate([
            (-.069,-.014,.27),(.054,.034,.29),(.146,.277,.65),(.298,.549,1.0),(.622,.779,.89)]):
            u=turn+rng.uniform(-.138,.138,K)*noise_amt
            xy=crown+shift*u[:,None]+rng.uniform(-.014,.014,(K,1))*noise_amt*tangent
            z=shiftz*(height+noise_amt*rng.uniform(-.154,.154,K))
            z+=cap*(waves-.621+noise*33.) if k<=1 else 0.
            steps.append(np.column_stack((xy,z)))
        steps.append(base)
    if kind>=3:
        # A single folding surface returns to the same support point
        # just behind the sheet. The dark gap below separates it from
        # the second layer. Each end of the boards follows its grain.
        metal=kind==3
        thickness=.008 if metal else .036
        peak=.079 if metal else .029
        curl=peak*(.063+waves**3)+noise*.573
        root=r+.021
        lead=r-(.019 if metal else .011)
        bent=layer(lead,curl)
        if not metal:
            bent[:,0]-=np.sign(DIR[:,0])*waves**2*np.abs(DIR[:,0])**4*.082
        else:
            bent[:,2]+=.019*(1.+np.sin(bent[:,0]*41.))*waves
        steps=[layer(root+.012,-.018),
               layer(r+.01,.001+noise*.371),
               bent,bent.copy(),
               layer(root,-thickness),layer(root*.991,-.078 if metal else -.089),base]
        steps[3][:,2]-=thickness
        steps[3][:,:2]-=DIR*.004
    group=[0,1,4,3,6][kind]
    # Subtle mineral colour shifts at the very thin outer skin, a
    # broken core and a much darker key line at the bottom of the cut.
    tints=[
        [[.592,.52,.43],[.93,.846,.72],[.897,.745,.604],[.72,.53,.417],[.644,.539,.479],[.453,.402,.35]],
        [[.77,.721,.634],[.96,.924,.828],[.838,.796,.711],[.709,.63,.524],[.553,.492,.416],[.481,.417,.348]],
        [[.75,.68,.584],[.884,.842,.765],[.893,.827,.729],[.776,.691,.606],[.617,.596,.543],[.483,.451,.405]],
        [[.62,.574,.53],[.868,.837,.799],[.918,.833,.69],[.663,.614,.569],[.398,.363,.339],[.271,.263,.25]],
        [[.782,.716,.618],[.975,.863,.673],[.971,.816,.628],[.856,.733,.567],[.655,.512,.397],[.512,.41,.329]],
    ][kind]
    for j in range(len(steps)-1):
        points=np.vstack(steps[j:j+2])
        # The ragged lip casts real shadows on the recessed face.
        uv=points[:,:2]*[.811,-.811]+points[:,2:3]*[.451,.779]
        uv+=np.array([[.12,.13],[.592,.474],[.34,.63]])[variant]
        if kind<3:
            channel=[16 if j>=3 else 20,20 if j<4 else 19,19 if j>1 else 20][kind]
            if j>3 and kind==0: uv*=.67
            shade=[.79,.88,.89,.851,.797,.752][j]
            tint=colors(rng,len(points),[shade,shade*.978,shade*.957],.156)
        else:
            channel=group
            tint=colors(rng,len(points),tints[j],.234)
            if j>=4:tint[:,:3]*=.419
            if j==3:tint[:,:3]*=.713
        batch.draw(points,loops(2),uv,channel,1.+j*.1,tint,flat=True)


def prism(batch,rng,mid,length,width,deep,angle,bend,layer,tint):
    # Broken shards are tapered rather than scaled boxes. Give each a
    # sloping, asymmetric end, an underside and thin edge highlights.
    along=np.array([cos(angle),sin(angle),0.])
    across=np.array([-sin(angle),cos(angle),.0])
    shape=np.array([[-.53,-.34],[-.42,-.5],[.5,-.38],[rng.uniform(.24,.47),.31],[.13,.5],[-.46,.41]])
    xy=shape*[length,width]
    top=mid+xy[:,0:1]*along+xy[:,1:2]*across
    top[:,2]+=bend*shape[:,0]+rng.uniform(-.167,.167,6)*deep
    low=top.copy()
    low[:,2]-=deep
    points=np.vstack((top,low))
    uv=np.tile(xy,(2,1))*[.53,-.67]+rng.random(2)
    f=np.array([[0,1,2],[0,2,3],[0,3,4],[0,4,5]])
    faces=np.vstack((f,f[:,::-1]+6,loops(2,6)[:,::-1]))
    batch.draw(points,faces,uv,layer,2.,colors(rng,len(points),tint,.14),flat=True)


def curls(batch,rng,r):
    # Fold back a few long strips over the torn skin. The tangents
    # turn smoothly through the roll. Keep the second side dark.
    count=13
    for side in [-1,1]:
        for x in [-.211,-.01,.173]:
            tip=np.array([x+rng.uniform(-.088,.088),.563*side])
            idx=int(np.round(np.arctan2(tip[1],tip[0])*K/TAU))%K
            hinge=DIR[idx]*(r[idx]+.053)
            edge=hinge.copy()
            size=rng.uniform(.118,.319)
            arc=rng.uniform(1.034,3.894)
            width=rng.uniform(.028,.101)
            twist=rng.uniform(-.43,.43)
            pos=np.r_[edge,-.012]
            nodes=[]
            uv=[]
            for j,t in enumerate(np.linspace(0,1,count)):
                a=.318+arc*t**1.38
                v=np.array([twist*t,-side*np.cos(a),np.sin(a)])
                if j:pos+=v*size/(count-1)
                offset=np.array([1.,.3*side*twist,np.sin(t*pi)*twist])
                for f in [-.5,.5]:
                    shift=width*f*(1.-t**3*.825)*rng.uniform(.814,1.19)
                    nodes.append(pos+shift*offset)
                    uv.append([edge[0]+shift,edge[1]-side*t*size])
            ij=np.arange(count-1)*2
            triangles=np.vstack((np.array([ij,ij+1,ij+2]).T,np.array([ij+1,ij+3,ij+2]).T))
            if side>0:triangles=triangles[:,::-1]
            tint=[.767,.761,.716] if idx%2 else [.591,.531,.421]
            batch.draw(nodes,triangles,uv,3,3.1,colors(rng,len(nodes),tint,.09))


def exposed(batch,rng,kind,r):
    if kind in (0,1,2):
        # Mixed pebble sizes set into the aggregate, larger broken edges
        # in the mortar bed. Keep the centre free of suspended fragments.
        count=[76,59,168][kind]
        for j in range(count):
            i=rng.integers(K)
            scale=rng.uniform(.008,.038) if kind!=2 else rng.uniform(.009,.053)
            f=rng.uniform(.846,.979)
            z=[-.069,-.039,-.051][kind]
            if kind==2 and j%2==0:
                f=rng.uniform(.12,.82)
                z=-.071
            length=scale*rng.uniform(.66,1.42)
            at=np.r_[DIR[i]*r[i]*f,z]
            tint=np.array([1.,.94,.84])*rng.uniform(.48,.95)
            if kind==1: tint*=1.157
            prism(batch,rng,at,length,scale,max(.122,scale*1.51),rng.uniform(0.,pi),scale*.415,19 if kind!=0 else 16,tint)
    else:
        # Recessed studs, faced laths and a few pulled fibres.
        if kind==3: curls(batch,rng,r)
        count=4 if kind==4 else 2
        for j in range(count):
            location=(j-.5*(count-1))*(.146 if kind==4 else .314)
            radial=abs(location)
            half=sqrt(max(.0,.741**2-radial**2))
            if kind==4:
                prism(batch,rng,np.array([.0,location,-.135]),half*2,.067,.046,.023,.009,6,[.732,.597,.485])
            else:
                prism(batch,rng,np.array([location,.0,-.113]),half*2,.086,.061,pi/2,.0,5,[.47,.46,.441])
        for i in rng.choice(K,112 if kind==4 else 15,replace=False):
            if (kind==4 and abs(DIR[i,0])<.622) or (kind==3 and abs(DIR[i,1])<.36):continue
            hinge=DIR[i]*r[i]
            # One end buried in the torn edge. The broken end lifts free.
            axis=0 if kind==4 else 1
            turn=(.0 if kind==4 else pi*.5)+(pi if hinge[axis]>0. else .0)
            turn+=rng.uniform(-.074,.074)
            length=rng.uniform(.042,.343) if kind==4 else rng.uniform(.089,.235)
            direction=np.array([cos(turn),sin(turn)])
            center=hinge+direction*length*.268
            lift=rng.uniform(.004,.098) if kind==4 else rng.uniform(.06,.152)
            width=rng.uniform(.004,.024) if kind==4 else rng.uniform(.028,.098)
            prism(batch,rng,np.r_[center,lift*.29-.018],length,width,width*.62 if kind==4 else .008,turn,lift*1.39,
                  6 if kind==4 else 3,[.949,.81,.59] if kind==4 else [.76,.692,.592])


def fragments(rng,kind,r):
    import shapely as geo
    batch=Skin()
    outer=geo.Polygon(DIR*r[:,None])
    scatter=rng.uniform(-.85,.85,(174,2))
    if kind==3: scatter*=np.array([.7,1.84])
    if kind==4: scatter*=np.array([1.36,.54])
    # Voronoi cells partition the original face, with long cells on the
    # two anisotropic materials. Cut exactly on the same irregular lip.
    stretch=np.array([1.,1.] if kind<3 else ([.61,1.86] if kind==3 else [2.594,.611]))
    cells=geo.voronoi_polygons(geo.MultiPoint(scatter/stretch))
    cover=.0
    chip=0
    for cell in cells.geoms:
        scaled=geo.Polygon(np.asarray(cell.exterior.coords)*stretch)
        cut=scaled.intersection(outer)
        for piece in geo.get_parts(cut):
            if piece.area<.00000004:continue
            cutface=geo.orient_polygons(piece)
            p=np.asarray(cutface.exterior.coords)[:-1]
            vertices={tuple(x):i for i,x in enumerate(p)}
            n=len(p)
            face=[]
            for tri in geo.constrained_delaunay_triangles(cutface).geoms:
                a,b,c=list(geo.orient_polygons(tri).exterior.coords)[:3]
                face.append([vertices[a],vertices[b],vertices[c]])
            if not face:continue
            thickness=rng.uniform(.023,.082) if kind!=3 else .011
            pos=np.asarray(cutface.centroid.coords)[0]
            points=np.vstack((np.c_[p,np.full(n,.0018)],np.c_[.892*p+.108*pos,rng.uniform(-thickness,-.731*thickness,n)]))
            uv=points[:,:2]*[.566,-.566]+[.264,.481]
            face=np.asarray(face)
            sides=np.vstack((face[:,::-1]+n,loops(2,n)[:,::-1]))
            tint=[[.846,.586,.424],[.924,.877,.749],[.823,.787,.706],[.703,.687,.654],[.833,.686,.513]][kind]
            pivot=[*pos,rng.uniform(.03,.99),float(chip)+thickness]
            channel=[0,1,4,3,6][kind]
            batch.draw(points,face,uv,channel,3.,colors(rng,len(points),[.883,.842,.764],.053),center=pivot,flat=True)
            batch.draw(points,sides,uv,19 if kind<3 else channel,2.,colors(rng,len(points),tint,.174),center=pivot,flat=True)
            cover+=piece.area
            chip+=1
    assert .999998<cover/outer.area<1.00001 and chip<=128
    return batch,chip


def plates():
    # Pack five CC0 scans into game surface channels. The original
    # maps and their digests remain independent of the packed arrays.
    for i,name in enumerate(['broken_brick_wall','damaged_plaster','rock_embedded_concrete_wall','concrete_debris','cracked_concrete_wall']):
        def source(key):
            p=WORK/(name+'_'+key+'_1k.png')
            tex=cv2.imread(str(p),cv2.IMREAD_UNCHANGED)
            assert tex.dtype==np.uint16 and tex.shape[:2]==(1024,1024)
            return tex.astype('float32')[:,:,:3][:,:,::-1]/65535.
        colour=source('diff')
        arm=source('arm')
        axes=source('nor_gl')
        tint=colour*(.68+.32*arm[:,:,0:1])
        relief=np.dstack((axes[:,:,:2],arm[:,:,1],axes[:,:,2]))
        for channel,values in [('mortar',np.dstack((tint,np.ones_like(tint[:,:,0])))),('grit',relief)]:
            np.rint(np.clip(values,0.,1.)*255).astype('uint8').tofile(WORK/(channel+str(i)+'.rgba'))


def bake():
    plates()
    scans=[scan_data(name) for name in ['broken_brick_wall','damaged_plaster','rock_embedded_concrete_wall','concrete_debris','cracked_concrete_wall']]
    atlas=np.zeros((C*4,C*4,4),'uint8')
    total=np.zeros(5,int)
    for kind in range(5):
        for variant in range(3):
            model=kind*3+variant
            rng=np.random.default_rng(327188+model*47)
            r=radii(rng,kind)
            tile=imprint(rng,kind,r)
            u,v=model%4*C,model//4*C
            atlas[v:v+C,u:u+C]=tile
            batch=Skin()
            base=wall_base(batch,rng,kind,variant,r,scans)
            edges(batch,rng,kind,variant,r,base)
            exposed(batch,rng,kind,r)
            caps,count=fragments(rng,kind,r)
            a=batch.save(WORK/('rim%02d.bin'%model))
            b=caps.save(WORK/('fall%02d.bin'%model))
            print(model,*a,*b,count)
            total+=np.array([*a,*b,count])
    atlas.tofile(WORK/'cuts.bin')
    print('Total',total)


if __name__=='__main__':
    bake()
