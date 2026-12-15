"""Textile studies made from tensioned cloth strips. X right, Z rear, Y up."""
# [FICTIONAL] Fabric tension and folding are modeled for appearance.
from math import pi, sin, tau
import numpy as np
from scipy.spatial.transform import Rotation
from source import Panel
from detail import rgb


CORD = rgb('504736')
WEB = rgb('594d39')
BRASS = rgb('ad9264')
SHALE = rgb('383732')
KHAKI = rgb('918467')
MOSS = rgb('67674f')


def cloth_grid(art, xyz, dye, tone, closed=False):
    # Share vertices inside each strip, not across sewn hems or sharp corners.
    n, m = xyz.shape[:2]
    rows = np.arange(n*m).reshape(n,m)
    if closed:
        rows = np.c_[rows, rows[:,0]]
    a,b = rows[:-1,:-1],rows[1:,:-1]
    c,d = rows[1:,1:],rows[:-1,1:]
    tri = np.stack((a,b,c,a,c,d),-1).reshape(-1,3)
    p = xyz.reshape(-1,3).astype('f')
    normal = np.zeros_like(p)
    area = np.cross(p[tri[:,1]]-p[tri[:,0]],p[tri[:,2]]-p[tri[:,0]])
    for col in tri.T:
        np.add.at(normal,col,area)
    normal /= np.maximum(1e-9,np.linalg.norm(normal,axis=1,keepdims=True))
    uv = np.indices((n,m),dtype='f').reshape(2,-1).T / (n-1,m-1)
    art.parts.append(Panel(p,normal,uv,tri,0))
    art.colours.append(dye*np.broadcast_to(tone,(n,m)).reshape(-1,1))


def roll(art, cloth, center, length, radius, dye, yaw=0.):
    # Compressed webbing, curled layers at the exposed ends and a rumpled selvedge.
    # Run the strip through the fabric material, not the glossy hard luggage.
    basis = Rotation.from_euler('y',yaw).as_matrix()
    u = np.array([-.5,-.48,-.433,-.36,-.323,-.3,-.26,-.24,-.152,-.051,.077,
                  .19,.24,.26,.3,.323,.36,.431,.482,.5])[:,None]
    t = -np.arange(18)*tau/18
    phase = center[0]*5.4+center[2]*3.2
    folds = np.sin(t*4+3*u+phase)+.72*np.sin(t*3+16*u)+.44*np.cos(t*8+phase-5*u)
    pinch = (abs(u)>=.26)&(abs(u)<=.3)
    radius_at = radius*(.99-.162*pinch+.038*np.cos(u*42)+.052*folds)
    offset = np.stack((length*u+folds*.006, radius_at*np.cos(t)*.89,
                       radius_at*np.sin(t)),axis=-1)
    strip = offset@basis.T+center
    tone = (1.+.086*folds)*np.where(abs(u)>.48,.73,1.)
    cloth_grid(cloth,strip,dye,tone,True)
    for i,end,sign in ((5,0,-1),(13,-1,1)):
        band = offset[i:i+2]*[1.,1.065,1.065]
        cloth_grid(cloth,band@basis.T+center,WEB*.73,1.,True)
        clasp = np.mean(band[:,0],axis=0)
        art.case((clasp+[0,.009,0])@basis.T+center,(.07,.019,.088),BRASS,.005,basis)
        art.case((clasp+[0,.019,0])@basis.T+center,(.042,.009,.05),WEB,.003,basis)
        cap = offset[end].copy()
        rings = np.array([1.,.87,.76,.71,.53,.41,.35,.03])[:,None]
        depth = np.array([0.,.008,-.013,.002,.006,-.009,.004,-.009])[:,None]
        face = np.stack((cap[:,0]+depth*sign,cap[:,1]*rings,cap[:,2]*rings),axis=-1)
        shade = np.array([.71,1.,.32,.85,.82,.31,.65,.32])[:,None]
        cloth_grid(cloth,face[:,::sign]@basis.T+center,dye,shade,True)


def satchel(art, cloth, center, size, colour, yaw=0, tilt=0):
    # Squashed corners, a sag under the straps, webbing and a worn seam.
    # The closely-spaced rows form real valleys, visible even at grazing angles.
    width,height,depth = size
    basis = Rotation.from_euler('zy',[tilt,yaw]).as_matrix()
    phase = center[0]*7+center[2]*3.1
    r = np.array([-.5,-.485,-.45,-.398,-.353,-.33,-.285,-.258,-.2,-.105,
                  .018,.153,.258,.285,.33,.353,.395,.45,.485,.5])[:,None]
    angle = np.arange(20)*tau/20
    y,z = np.cos(angle),np.sin(angle)
    pinch = (abs(r)>=.285)&(abs(r)<=.33)
    folds = np.sin(angle*5+r*11+phase)+.58*np.cos(angle*8-r*25+phase)
    radius = (.5-.117*(2*r)**8-.045*pinch+.021*folds+.013*np.sin(37*r+phase))
    x = width*r+.008*folds
    y = height*(np.sign(y)*abs(y)**.52*radius-.045*np.cos(9*r+phase))
    z = depth*np.sign(z)*abs(z)**.52*radius
    strip = np.stack((x,y,z),-1)@basis.T+center
    shade = (1-.54*pinch+.053*folds)*(1-.21*(abs(r)>.47))
    cloth_grid(cloth,strip[:,::-1],colour,shade[:,::-1],True)
    for i,s,j in ((0,-1,5),(-1,1,13)):
        art.face(strip[i,::s],colour*.63)
        # Hang the clasps from the actual indented surface instead of a nominal
        # bounding box. Both flanks show the same strap over a different fold.
        web = strip[j:j+2]+np.stack((np.zeros_like(angle),np.cos(angle),np.sin(angle)),1)@basis.T*.011
        cloth_grid(cloth,web[:,::-1],WEB*.63,1.,True)
        outward = 1 if abs(yaw)<1. or center[0]>0 else -1
        buckle = web[:,4*outward].mean(axis=0)
        art.case(buckle,(.069,.068,.028),BRASS,.007,basis)
        art.case(buckle+basis@[0,0,.016*outward],(.042,.038,.01),WEB,.002,basis)
    # Soft hand loop between the two bindings.
    path = np.array([[-.158,.415,0],[-.13,.57,0],[.09,.57,0],[.16,.428,0]])*size@basis.T+center
    for a,b in zip(path,path[1:]):
        art.rod(a,b,.014,WEB,6)


def canopy(art, cloth, center, dims, ribs, dye, crown, *, truck=False, open_back=False, slope=0.):
    """Drape a crown and both long sides as one sheet, between uneven bow crests."""
    x,y,z = center  # hem height, not centre of the volume
    w,h,length = dims
    half = w*.5
    step = length/ribs
    phase = x*2.1+z*9
    drop = h-crown
    # The eased bends at both shoulders give a cloth rather than extruded-box section.
    levels = np.array([0,.028,.065,.114,.17,.23,.31,.40,.50,.6,.7,.82,.91,.97,1.])
    shoulder = np.array([.985,.945,.87,.74,.59,.4,.235,.11,0])
    ridge = (.20+.80*np.sqrt(1-shoulder**2)) if truck else (1-shoulder**2)**.65
    side = np.r_[1.0-np.maximum(levels-.91,0)*.088,shoulder]
    height = np.r_[levels*drop,drop+ridge*crown]
    profile_x = np.r_[-side,side[-2::-1]]
    profile_y = np.r_[height,height[-2::-1]]
    t = np.linspace(0,ribs,ribs*14+1)[:,None]
    fraction = t%1
    sag = np.sin(fraction*pi)**.8
    v = profile_y/h
    s = np.sign(profile_x)
    # Radiating diagonals at the eyelets; long vertical seams pull on the hem.
    skew = np.sin(4*t+phase+2*v)*v
    wrinkles = (np.sin(17*t+12*v+phase+4*skew)+.49*np.sin(31*t-18*v+s*3)+
                .65*np.sin(23*v+4*np.sin(t*4)+phase))
    tug = np.cos(t*tau+np.sin(6*v)*.42)
    ripple = (.014*wrinkles+.016*sag-.011*tug)*(1-v*.84)
    fall = np.minimum(.075,step*.10)*sag*(1+.22*np.sin(t*4+phase))
    field_x = x+half*profile_x+s*ripple*min(h,1)
    field_y = y+profile_y+(.044*(1-v)**3-.013*v)*sag-fall*v**3+.009*wrinkles
    field_y += v*(slope*(t/ribs-.5)+.016*np.cos(t*2.2+phase))
    field_z = z-length*.5+t*step+.009*np.sin(8*v+5*t+phase)
    shell = np.stack((field_x,field_y,field_z),-1)
    shading = (.94+.049*wrinkles+.043*sag+.042*np.cos(5*t+phase))
    shading *= np.where(v<.036,.68,1.)
    shading *= np.where((fraction<.035)|(fraction>.968),.79,1.)
    cloth_grid(cloth,shell,dye,shading)
    # Folded hem and bias tape atop each shoulder. The seam runs continuously
    # from one hoop to the next, even where the canvas sags between them.
    for sign in (-1,1):
        side_row = shell[:,::(-sign)]
        for k,hue in ((1,dye*.55),(13,dye*1.26)):
            seam = side_row[:,k] + [sign*.012,0,0]
            pair = np.stack((seam-[0,.021,0],seam+[0,.021,0]),axis=1)
            cloth_grid(cloth,pair[:,::-sign],hue,1.)
        if truck:
            # An overlaid reinforcing panel with two rows of binding on the flank.
            start = (1 if sign<0 else ribs-2)*14+2
            patch = side_row[start:start+11,3:9]+[sign*.011,0,0]
            worn = np.ones((11,6))
            worn[[0,-1]] *= .57
            worn[:,[0,-1]] *= .57
            cloth_grid(cloth,patch[:,::-sign],dye*1.39,worn[:,::-sign])
    # Straps follow the actual roof and side contours. Folded ends and tarnished tabs
    # stand proud of the fabric; the cord hangs in a shallow V below the scalloped edge.
    for j in range(ribs+1):
        row = shell[j*14]
        outward = np.stack([s*np.minimum(abs(profile_x)*2,1),v**4,np.zeros_like(v)],1)
        band = row+.014*outward
        outline = np.stack((band-[0,0,.021],band+[0,0,.021]))
        cloth_grid(cloth,outline,WEB*.7 if not truck else dye*.34,1.)
        for k,sign in ((0,-1),(-1,1)):
            a = band[k]+[.012*sign,.04,0]
            art.case(a,(.019,.076,.067),BRASS,.005)
            art.case(a+[sign*.011,0,0],(.01,.046,.037),CORD,.003)
            if j==ribs:
                continue
            b = shell[(j+1)*14,k]+[.024*sign,.04,0]
            peg = (a+b)*.5+[sign*-.029,-(.238 if truck else .125),.034*sin(phase+j)]
            art.rod(a,peg,.0105,CORD,6)
            art.rod(peg,b,.0105,CORD,6)
            art.rod(peg,peg-[sign*.112,0,0],.017,BRASS,7)
    # The front flap is gathered. The open version leaves room under the rolled back
    # flap to see bags in the shaded load bed when the view passes behind the carrier.
    for sign in (-1,1):
        row = shell[-1 if sign==1 else 0]
        ridge_row = row[len(levels)-1:len(row)-len(levels)+1]
        if sign<0:
            ridge_row = ridge_row[::-1]
        u = np.linspace(-1,1,len(ridge_row))[:,None]
        f = np.linspace(0,1,14)[None,:]
        hem = y-.054+.029*np.sin(7*u+phase)
        if open_back and sign>0:
            hem = hem+drop*.69
            roll(art,cloth,(x,y+drop*.72,z+length*.5+.026),w*.992,.112,dye*.82)
        top = ridge_row[:,None,:]
        wave = np.sin(u*20+f*1.3+phase)+.37*np.sin(u*30-f*5)
        flap = np.stack([top[:,:,0]+wave*.007,hem+(top[:,:,1]-hem)*f,
                         top[:,:,2]+sign*(1-f)*(.028+wave*.026)],-1)
        tone = (.94+wave*.106)*np.where(f<.06,.68,1.)*np.where(abs(u)<.026,.73,1.)
        cloth_grid(cloth,flap,dye*.86,tone)
        # A turned corner fills the gap between the wavy long hem and the flat
        # end. On the delivery body stop the binding at the raised rear curtain.
        for i in (0,-1):
            edge = (row if sign>0 else row[::-1])[::(1 if i==0 else -1)][:len(levels)]
            border = np.stack([np.interp(flap[i,:,1],edge[:,1],p) for p in edge.T],axis=1)
            fold = (border+flap[i])*.5+[np.sign(edge[0,0]-x)*.023,0,sign*.028]
            cloth_grid(cloth,np.stack((border,fold,flap[i])),dye*.73,1.)
        if sign>0 and not open_back:
            for strip in (4,-5):
                web = flap[strip]+[0,0,.017]
                cloth_grid(cloth,np.stack((web-[.023,0,0],web+[.023,0,0])),WEB,1.)
                art.case(web[2],[.079,.085,.031],BRASS,.005)


def apron(art, cloth, x, y, z, width, height, dye, panels):
    # Loose hanging cover attached at the upper edge. Seams use a separate strip of
    # webbing, so they occlude and cast light over the lower fabric at a shallow angle.
    side = np.sign(x)
    u = np.linspace(0,panels,panels*12+1)[:,None]
    v = np.linspace(1,0,13)[None,:]
    if side<0:
        u = u[::-1]
    puckers = np.sin(u*15+v*6+z*6)+np.cos(u*11-v*8+side+np.sin(4*u))
    xx = x+side*(.018*puckers*v+.055*np.sin(v*pi)+.009*np.sin(7*u))
    yy = y-height*v+(.044*np.cos(u*tau)+.064*np.sin(4*u+z))*v**3
    zz = z+(u/panels-.5)*width+.017*v*puckers
    # Order the rows with the normal pointing towards the viewer on this flank.
    xyz = np.stack((xx,yy,zz),-1)[:,::-1]
    tone = 1.+.075*puckers-.34*(v>.91)-.32*(np.abs(u-u.round())<.05)
    tone *= .92+.18*np.sin(2.45*np.floor(u)+z)
    cloth_grid(cloth,xyz,dye,tone[:,::-1])
    for j in range(panels):
        strap = xyz[j*12+6]+[side*.013,0,0]
        band = np.stack((strap-[0,0,side*.023],strap+[0,0,side*.023]))
        cloth_grid(cloth,band,WEB*.72,1.)
        art.case(strap[9],(.021,.071,.073),BRASS,.006)
        art.case(strap[9]+[side*.014,0,0],(.01,.043,.041),CORD,.003)
    art.rod((x,y,z-width*.51),(x,y,z+width*.51),.024,WEB)
    for j in range(panels+1):
        p = xyz[j*12,0]
        art.rod(p,p-[side*.21,0,0],.022,WEB)
        art.case(p+[side*.012,-.045,0],(.023,.096,.064),BRASS,.008)
