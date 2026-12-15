# [FICTIONAL] Rendered vehicle fittings, shape and finish are game art.
"""Photo-fitted display cabins, clean sheet edges and soft exterior highlights.

All coordinates are in the final art space. Add these *after* donor reduction:
a simplified open window rim no longer follows its glass. One shared vertex-
coloured trim surface carries both the interior and the raised finish work.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from shapes import Surface
from storm_detail import grid, cord
from coachwork import shoulders, emboss

RUBBER = (28, 29, 28)
SEAL = (44, 48, 46)
SATIN = (142, 142, 129)
EDGE = (187, 179, 155)
# Helmet centres viewed from the side, and visual scale of the person.
CABS = {
    'falcon':  [(-2.55, .979, .93)],
    'chengdu': [(-4.39, 1.072, 1.)],
    'flanker': [(-5.18, 1.081, 1.04)],
    'phantom': [(-4.91, 1.203, 1.), (-3.55, 1.336, 1.)],
    'apache':  [(-3.84, .348, 1.), (-2.693, .702, 1.)],
    'storm':   [(-4.51, .575, 1.06), (-2.69, 1.012, 1.06)],
    'hind':    [(-6.23, .188, 1.18), (-4.98, .78, 1.18)],
    'cobra':   [(-5.24, .569, 1.), (-3.91, .756, 1.)],
}


def surface(p, finish, value=1.):
    return Surface(p, finish, np.full(p.shape[:2], value, 'f'))


def signed_pow(v, exponent):
    return np.sign(v)*np.abs(v)**exponent


def rounded(centre, scale, sides=12, exponent=1.):
    # Close a superellipse at the front and rear with small polar rings.
    a=np.linspace(-1.57,1.57,sides//2+1)[:,None]
    b=np.arange(sides)[None,:]*(2*np.pi/sides)
    x,y,z=np.broadcast_arrays(np.cos(a)*np.cos(b),np.cos(a)*np.sin(b),np.sin(a))
    return grid(signed_pow(np.stack((x,y,z),axis=2),exponent)*scale+centre)


class Trim:
    def __init__(self):
        self.faces=[]
        self.colors=[]

    def add(self, p, rgb):
        self.faces.append(p)
        self.colors.append(np.broadcast_to(np.array(rgb,'f')*(1.12/255.),p.shape))

    def tube(self, path, r, rgb, sides=6):
        self.add(cord(np.asarray(path,dtype=float),r,sides),rgb)

    def form(self, centre, scale, rgb, exponent=.44, sides=12):
        self.add(rounded(centre,scale,sides,exponent),rgb)

    def collect(self):
        return Surface(np.vstack(self.faces),'trim',np.vstack(self.colors))


def seating(trim, name):
    # Keep the forms behind the laminate in 3D. Seat backs occlude the far
    # glazing and cast their own moving shadow; no painted-in reflections.
    light=(191,181,148) if name in ('storm','apache','hind') else (162,157,131)
    deep=name in ('storm','apache','cobra')
    for i,(z,y,s) in enumerate(CABS[name]):
        origin=np.array([.021 if i else -.021,y,z])
        def part(offset,scale,rgb,shape=.55,sides=10):
            trim.form(origin+s*np.array(offset),s*np.array(scale),rgb,shape,sides)
        part([0,-.392,.262],[.29,.496,.107],(40,43,40))
        part([0,-.011,.222],[.174,.151,.109],(62,63,55))
        part([0,-.332,-.008],[.218,.238,.156],(97,96,72),.86)
        part([0,-.129,0],[.146,.084,.134],SEAL,.78)
        # A little variation in head angle is visible through the glass.
        yaw=np.radians(12. if i else -8.)
        c,t=np.cos(yaw),np.sin(yaw)
        def head(offset,scale,rgb,shape=.82,sides=12):
            p=rounded(offset,scale,sides,shape)
            p=p@np.array([[c,0,-t],[0,1,0],[t,0,c]])
            trim.add(origin+s*p,rgb)
        head([0,0,0],[.139,.154,.165],light,.91,16)
        head([0,-.019,-.095],[.136,.088,.101],(12,22,24),.82,16)
        head([0,.05,-.132],[.127,.018,.045],(68,67,57),.79)
        head([0,.134,.016],[.029,.024,.083],(93,91,73),.76,8)
        head([0,-.108,-.133],[.073,.074,.061],(62,68,59))
        head([.009,.009,-.182],[.087,.012,.017],(104,136,141))
        for sign in (-1.,1.):
            head([.126*sign,-.035,.011],[.037,.071,.067],(62,65,56))
            head([.155*sign,-.035,.003],[.011,.04,.037],(96,95,74))
            part([.216*sign,-.185,.158],[.051,.208,.084],SEAL)
            # Folded sleeve and cuff silhouette break up the shoulder.
            sleeve=np.array([[.184,-.213,.002],[.225,-.298,.011],[.249,-.419,-.045],
                             [.224,-.442,-.127],[.172,-.416,-.275]])*[sign,1,1]
            trim.tube(origin+s*sleeve,s*.077,(103,99,73),9)
            part([.185*sign,-.226,.001],[.086,.099,.082],(103,99,73),.93)
            part([.166*sign,-.411,-.277],[.062,.052,.079],(53,55,44))
            strap=np.array([[.113,-.136,.113],[.144,-.116,-.065],[.127,-.235,-.165],[.086,-.402,-.162]])
            trim.tube(origin+s*strap*[sign,1,1],s*.022,(156,141,105))
            part([.128*sign,-.25,-.169],[.033,.039,.023],(74,70,55))
            part([.212*sign,-.18,.229],[.039,.208,.034],(141,135,105),.58,8)
            part([.218*sign,-.063,.219],[.049,.036,.038],(44,45,42),.62,8)
            piping=np.array([[.164,-.015,.068],[.182,-.118,.034],[.207,-.162,.084],
                             [.221,-.183,.148],[.231,-.226,.192],[.226,-.361,.182]])
            trim.tube(origin+s*piping*[sign,1,1],s*.016,RUBBER)
        # Recessed brow and a continuous dark well. In the tall, flat-sided
        # cabins the seat pan and liner are visible below shoulder level.
        if deep:
            part([0,-.721,-.116],[.343,.206,.575],(35,40,37))
            part([0,-.572,-.125],[.227,.133,.272],(80,79,58))
            for sign in (-1.,1.):
                part([.288*sign,-.50,-.145],[.066,.136,.346],(49,52,48))
                part([.289*sign,-.37,-.13],[.056,.018,.281],(108,110,98))
        # The steep little spherical windscreens narrow abruptly at the
        # front. Set the padding further back so its corners stay inside.
        reach=.38 if name=='hind' else .505
        width=.276 if name=='hind' else .34
        part([0,-.474,-reach],[width-.016,.284,.158],(33,37,35))
        part([0,-.235,-reach],[width,.063,.163],(48,51,48))
        part([.16,-.173,.03-reach],[.071,.009,.078],(147,143,121))
        for side in (-.19,-.095,.013,.108):
            part([side,-.339,.161-reach],[.04,.03,.02],(109,115,103))


def blown(parts, trim, sections, hoops, *, brow=False):
    # Rows: fore/aft position, half arch breadth, sill elevation, arc rise.
    # An oval bead joins the edge to a painted skirt rather than leaving a
    # floating bubble. Follow the same profile for the hoop and gasket.
    rows=np.asarray(sections)
    profile=PchipInterpolator(rows[:,0],rows[:,1:])
    def shell(z, a):
        w,base,height=np.moveaxis(profile(z),-1,0)
        return np.stack(np.broadcast_arrays(w*np.cos(a),base+height*np.sin(a),z),axis=-1)
    stations=np.unique(np.r_[rows[:,0],np.linspace(*rows[[0,-1],0],24),hoops])
    angle=np.linspace(0,np.pi,21)
    rings=shell(stations[:,None],angle[None,:])
    # Do not close the semicircle with glass under the seat.
    parts.append(surface(grid(rings).reshape(len(stations)-1,-1,3,3)[:,:-2].reshape(-1,3,3),'glass'))
    for sign in (-1.,1.):
        rim=rings[:,0]*[sign,1,1]
        foot=rim*[.97,1.,1.]-[0.,.33 if not brow else .75,0.]
        # Round the foot into a dark inner sill with painted outside face.
        edge=rim+[sign*.014,-.067,0]
        for p,q,tone in [(rim,edge,.76),(edge,foot,1.03)]:
            strip=np.stack((p[:-1],q[:-1],q[1:],p[:-1],q[1:],p[1:]),axis=1).reshape(-1,3,3)
            parts.append(surface(strip[:,::-1] if sign>0 else strip,'skin',tone))
        trim.tube(rim,.043,SEAL)
        trim.tube(edge,.026,SATIN)
        trim.tube(rim+[.026*sign,.025,0],.013,EDGE)
        trim.tube(rim-[.068*sign,.002,0],.046,RUBBER)
        for pt in edge[4:-3:4]:
            trim.form(pt+[.026*sign,0,0],[.012,.019,.018],SEAL,.68,6)
        for pt in edge[7:-5:11]:
            trim.form(pt+[.015*sign,-.027,0],[.043,.033,.127],SEAL,.46,8)
            trim.form(pt+[.036*sign,-.012,0],[.026,.021,.093],SATIN,.5,8)
    for arc in (rings[0,::-1],rings[-1]):
        fan=np.stack((arc[:-1],arc[1:],np.tile((arc[0]+arc[-1])*.5,(len(arc)-1,1))),axis=1)
        parts.append(surface(fan,'skin',.8))
    for z in hoops:
        a=shell(np.array(z),angle)
        trim.tube(a,.048 if brow else .041,RUBBER)
        outward=np.stack((np.cos(angle),np.sin(angle),np.zeros_like(angle)),axis=1)
        trim.tube(a+outward*.021+[0,0,.008],.037 if brow else .031,(116,115,92) if brow else SATIN)
        trim.tube(a+outward*.04+[0,0,-.015],.009,EDGE)
        for pt in (a+outward*.049)[2:-2:4]:
            trim.form(pt,[.013,.013,.013],SEAL,.9,6)
    if brow:
        cut=stations[stations<=hoops[0]]
        for theta in (.907, np.pi-.907):
            path=shell(cut,np.array(theta))
            trim.tube(path,.026,SEAL)
            trim.tube(path+[0,.016,0],.017,(136,132,98))
    # The dark coaming under the clear shell has its own floor and end
    # walls, so the underside never exposes the sky through a donor seam.
    decks=rings[:,[0,-1]]-[0,.017,0]
    parts.append(surface(grid(decks).reshape(len(stations)-1,4,3,3)[:,:2].reshape(-1,3,3),'metal',.67))


def hind(parts,trim):
    # Preserve the donor's continuous belly and pinch the very high upper
    # cheek under two independently drawn, overlapping bubbles. Preserve the
    # painted twin lobes above the rear arch instead of assigning them glass.
    p=parts[0].xyz
    x,y,z=np.moveaxis(p,-1,0)
    squeeze=np.interp(z,[-7.47,-7.06,-6.27,-5.54,-4.91,-4.64,-4.1,-3.77],[.6,.45,.24,.22,.39,.48,.87,1.])
    y[:]-=(1.-squeeze)*np.maximum(0.,y+.72)
    x[:]*=np.interp(z,[-7.47,-7.13,-6.3,-4.87],[.74,.89,.98,1.])
    blown(parts,trim,[(-7.157,.025,-.592,.034),(-7.065,.326,-.561,.443),
        (-6.878,.498,-.546,.721),(-6.52,.614,-.515,.921),(-6.19,.636,-.477,.946),
        (-5.76,.598,-.401,.829),(-5.48,.47,-.323,.687),(-5.21,.09,-.263,.163)],
        [-6.59,-5.59],brow=True)
    blown(parts,trim,[(-5.814,.16,.036,.207),(-5.714,.453,.048,.604),
        (-5.558,.581,.071,.847),(-5.24,.649,.107,.986),(-4.91,.666,.155,.983),
        (-4.63,.625,.193,.891),(-4.37,.458,.339,.643),(-4.14,.181,.472,.352)],
        [-5.379,-4.604],brow=True)
    # Shadowed side lights, rounded corners and pressed reveals echo the
    # procession of little square openings behind the blisters in hind-2.
    for side in (-1.,1.):
        for z in (-3.315,-2.585,-1.847,-1.148):
            y=-.296
            a=np.arange(20)*np.pi/10
            path=np.stack((a*0.+.975,y+.198*signed_pow(np.sin(a),.35),z+.204*signed_pow(np.cos(a),.35)),axis=1)
            path[:,0]-=(path[:,1]-y)*.029
            path[:,0]*=side
            centre=[side*.978,y,z]
            face=np.stack((path,np.roll(path,-1,axis=0),np.tile(centre,(len(path),1))),axis=1)
            # A shallow curved pane in front of a dark liner: the sky moves
            # with the camera, while the interior shadow stays behind the seal.
            outward=np.array([side,0.,0.])
            face=face[:,::-1] if side>0 else face
            trim.add(face+outward*.003,(17,25,24))
            panes=face+outward*.017
            panes[:,:,0]+=side*.021*(np.abs(panes[:,:,2]-z)<.01)*(np.abs(panes[:,:,1]-y)<.01)
            parts.append(surface(panes,'glass'))
            path=np.vstack([path,path[0]])
            trim.tube(path,.037,(53,56,42))
            trim.tube(path+[.021*side,.015,0.],.015,(164,154,120))
            trim.tube(path[3:9]+[.002*side,-.031,0],.011,(99,121,129))
        # Paired softly polished shoulders behind the rear bubble.
        centre=[.38*side,.867,-3.938]
        parts.append(surface(rounded(centre,[.357,.396,.758],20,.91),'skin',1.1))
        a=np.linspace(0,np.pi*2,31)
        for dz in (-.51,-.367):
            radius=(1.-abs(dz/.758)**(2./.91))**.455
            loop=np.stack((.361*radius*signed_pow(np.cos(a),.91),.4*radius*signed_pow(np.sin(a),.91),a*0.+dz),axis=1)+centre
            trim.tube(loop,.015,(73,73,62))
            trim.tube(loop+[0,0,.015],.009,(166,161,131))


def storm(parts,trim):
    # Carry the broken side highlight into a clipped chin and a short chine;
    # avoid the long pointed end and flat deck of the original shell.
    p=parts[6].xyz
    x,y,z=np.moveaxis(p,-1,0)
    weight=np.clip((-5.56-z)/1.25,0.,1.)
    y[:]+=(.27+(y+.75)*.54)*weight
    z[:]+=.245*weight
    x[:]*=1.+.09*weight
    parts.append(surface(rounded([0,-.62,-6.219],[.448,.466,.48],20,.79),'skin',.98))
    # Seat-well lining and a dark partition behind the front seat.
    trim.form([0,-.495,-4.632],[.419,.27,.77],SEAL)
    trim.form([0,-.118,-2.903],[.498,.32,.911],SEAL)
    trim.form([0,.143,-3.917],[.384,.513,.146],(48,50,44))
    trim.form([0,.912,-2.023],[.54,.44,.114],(50,53,48))
    for sign in (-1.,1.):
        crease=np.array([[.485,-.49,-5.935],[.597,-.479,-5.46],[.679,-.443,-4.52],
            [.717,-.268,-3.67],[.844,-.132,-2.379],[.985,-.067,-1.87]])*[sign,1,1]
        trim.tube(crease,.048,(79,83,73))
        trim.tube(crease+[0,.033,0],.021,(152,149,124))
        # Painted corner fillets and the inset door pulls break the broad
        # flat sheets into the angular outline visible in both photographs.
        for x,y,z in ((.588,-.291,-4.706),(.68,.332,-2.598)):
            handle=np.array([[x,y,z-.12],[x+.044,y+.022,z-.096],[x+.049,y+.021,z+.101],[x,y,z+.119]])
            trim.tube(handle*[sign,1.,1.],.023,SEAL)
            trim.tube(handle[1:3]*[sign,1.,1.]+[0,.014,0],.011,SATIN)


def wheels(trim, name):
    # Roll the silhouette of the faceted tyres. The original leg positions
    # and stance stay fixed. A recessed hub catches light through the rim.
    for x,y,z,r,w in {'apache':[(1.042,-1.651,-2.,.363,.126)],
            'hind':[(.188,-2.243,-4.56,.265,.103),(.538,-2.046,-.631,.507,.398)]}.get(name,()):
        a=np.arange(28)*2*np.pi/28
        for s in (-1.,1.):
            centre=[s*x,y,z]
            for profile,rgb in (([(-.8,.46),(-1.,.63),(-.96,.85),(-.68,.98),(-.39,1.),(.39,1.),(.68,.98),(.96,.85),(1.,.63),(.8,.46)],RUBBER),
                                ([(-.96,.12),(-.96,.52),(.96,.52),(.96,.12)],SATIN)):
                depth,radius=np.asarray(profile).T[:,:,None]
                rings=np.stack(np.broadcast_arrays(depth*w,r*radius*np.cos(a),r*radius*np.sin(a)),axis=-1)
                trim.add(grid(rings)+centre,rgb)
            for depth,radius,tone in ((1.,.49,EDGE),(1.,.411,SEAL),(1.01,.256,SATIN),(1.03,.137,SEAL)):
                loop=np.stack((a*0.+s*w*depth,r*radius*np.cos(a),r*radius*np.sin(a)),axis=1)+centre
                trim.tube(np.vstack((loop,loop[0])),.052*r,tone)


def detail(name, parts):
    trim=Trim()
    # Convert the original single-tone bright metal beads into the same
    # vertex colour space as the added coaming and seat material.
    for part in parts:
        if part.finish=='trim':
            part.tint=part.tint[:,:,None]*np.array([.648,.667,.633],'f')
    if name in ('apache','cobra'):
        shoulders(name,parts,trim)
    if name=='hind':
        hind(parts,trim)
    elif name=='storm':
        storm(parts,trim)
    elif name=='falcon':
        # Sink the flat upper sheet into the well so the bead clears it.
        for part in parts:
            x,y,z=np.moveaxis(part.xyz,-1,0)
            weight=np.interp(z,[-4.3,-3.82,-1.45,-.85],[0.,1.,1.,0.])
            y[:]-=.105*weight*np.clip((.71-abs(x))/.28,0.,1.)*np.clip((y-.27)/.26,0.,1.)
        blown(parts,trim,[(-4.03,.027,.553,.02),(-3.819,.286,.587,.183),(-3.419,.409,.639,.387),
            (-2.928,.462,.654,.554),(-2.473,.452,.662,.581),(-2.017,.399,.671,.508),
            (-1.639,.337,.683,.377),(-1.196,.17,.709,.159),(-1.009,.021,.72,.029)],[-1.928])
    elif name=='chengdu':
        blown(parts,trim,[(-5.943,.06,.595,.041),(-5.723,.257,.621,.224),(-5.269,.366,.674,.467),
            (-4.996,.408,.702,.554),(-4.521,.43,.746,.617),(-4.156,.438,.788,.603),
            (-3.686,.443,.84,.519),(-3.247,.416,.863,.426),(-2.937,.371,.908,.311),
            (-2.682,.278,.947,.164),(-2.435,.119,1.015,.057)],[-5.018,-3.203])
        trim.form([0,.945,-3.261],[.307,.162,.476],(56,61,58),.71,16)
        trim.form([0,1.084,-3.411],[.247,.054,.219],(90,93,81),.62,12)
    elif name=='flanker':
        # Bright rolled inlays over the two dark donor arches. Both bends
        # in the forward light follow its slanted division, not a vertical hoop.
        a=np.linspace(0.,np.pi,21)
        for rear,z,width,base,rise in ((False,-5.865,.47,.769,.512),(True,-4.646,.451,.82,.553)):
            station=z+(0. if rear else .224)*np.sin(a)
            ridge=np.stack((width*np.cos(a),base+rise*np.sin(a),station),axis=1)
            trim.tube(ridge,.034,SEAL)
            trim.tube(ridge+[0,.014,-.017],.018,EDGE)
        trim.form([0,.881,-4.323],[.308,.121,.267],(42,48,47),.56,16)
    elif name=='phantom':
        # The original tube protrudes forward above the outer fuselage.
        x,y,z=np.moveaxis(parts[7].xyz,-1,0)
        x[:]*=.89
        y[:]=np.minimum(y,.61+.083*(z+7.))
        blown(parts,trim,[(-6.31,.08,.708,.072),(-6.07,.355,.718,.264),(-5.548,.489,.763,.582),
            (-5.234,.514,.797,.646),(-4.676,.554,.875,.611),(-4.11,.555,.954,.568),
            (-3.741,.559,1.027,.548),(-3.296,.576,1.113,.478),(-2.838,.581,1.215,.362),
            (-2.445,.577,1.275,.27),(-2.135,.542,1.34,.132)],[-5.487,-4.223,-4.061,-2.887])
    elif name in ('apache','cobra'):
        # Trace the open donor window edges, never the triangulation.
        glass=next(a.xyz for a in parts if a.finish=='glass')
        p,ix=np.unique(glass.reshape(-1,3).round(5),axis=0,return_inverse=True)
        f=ix.reshape(-1,3)
        pairs=np.stack((f,np.roll(f,-1,axis=1)),axis=2).reshape(-1,2)
        edges,count=np.unique(np.sort(pairs,axis=1),axis=0,return_counts=True)
        for path in p[edges[count==1]]:
            trim.tube(path,.026,SEAL)
            trim.tube(path+[.011*np.sign(path[:,0].mean()),.012,0.],.014,(142,138,105))
    emboss(name,parts,trim)
    seating(trim,name)
    wheels(trim,name)
    parts.append(trim.collect())
