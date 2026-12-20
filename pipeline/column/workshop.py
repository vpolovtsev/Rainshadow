"""Individual fictional factory treatments: freight bodies, luggage and cab furniture."""
# [FICTIONAL] These exterior variations represent invented game roles.
from math import pi
import numpy as np
from scipy.spatial.transform import Rotation
from detail import rgb
from drape import canopy, satchel, roll, cloth_grid, SHALE, WEB, BRASS, MOSS, KHAKI
from cab import coachwork


RUBBER = rgb('2c2b28')
FADED = rgb('ada182')
OCHRE = rgb('ac7542')
BLUE = rgb('545c5e')


def plate(art,key,point,normal,scale=1.):
    # Hand-sized worn fleet tags on a metal backing. A negative integral offset in V
    # selects the shared, repeating depot sheet within the existing trim material.
    center = np.asarray(point)
    n = np.array(normal)
    u = np.cross([0.,1.,0.],n)*.206*scale
    v = np.array([0.,.061,0.])*scale
    size = (.123, .154*scale, .447*scale) if n[0] else (.447*scale,.154*scale,.123)
    art.case(center-n*.058,size,SHALE,.014)
    center = center+n*.008
    art.face((center-u-v,center+u-v,center+u+v,center-u+v),np.ones(3))
    col,row = int(key[1]),'239'.index(key[0])
    art.parts[-1].uv = (np.array([[0,1],[1,1],[1,0],[0,0]])+[col,row])/[4,3]-[0,12]


def rack(art,x,y,a,b,height,colour):
    for sign in (-1,1):
        for z in (a,b,(a+b)/2):
            art.rod((sign*x,y-.08,z),(sign*x,y+height,z),.021,colour)
        for h in (0,height):
            art.rod((x*sign,y+h,a),(x*sign,y+h,b),.019,colour)
    for z in np.linspace(a,b,5):
        art.case((0,y,z),(x*2,.041,.07),colour,.008)
    art.rod((-x,y+height,b),(x,y+height,b),.019,colour)


def slats(art,x,y,z,width,height,count,paint):
    # Pressed sides of a travelling locker: inset slats and two raised clips.
    side = np.sign(x)
    art.case((x,y,z),(.123,height,width),paint,.026)
    art.case((x+.062*side,y,z),(.012,height*.77,width-.16),SHALE,.005)
    for yy in np.linspace(y-.32*height,y+.33*height,count):
        art.case((x+.078*side,yy,z),(.039,.038,width-.18),paint*.87,.008,
                 Rotation.from_euler('z',side*.56).as_matrix())
    for dz in (-1,1):
        art.case((x+.073*side,y+height*.22,z+dz*(width*.5-.061)),(.039,.08,.034),BRASS,.004)


def hamper(art,center,dims,stain):
    # A hand-carried slatted trunk. Dark gaps and diagonal battens distinguish
    # the straight, woody breaks in silhouette from the bags alongside them.
    x,y,z = center
    w,h,d = dims
    art.case(center,(w-.036,h-.036,d-.036),SHALE,.014)
    for i in range(3):
        art.case((x,y+(i-1)*h/3,z),(w,h/3-.012,d),stain*(.76+.163*i),.009)
    for sign in (-1,1):
        for end in (-1,1):
            art.case((x+sign*(w-.051)*.5,y,z+end*(d-.051)*.5),(.104,h+.035,.104),stain*.66,.01)
        art.case((x+sign*w*.5,y,z),(.043,.069,np.hypot(d-.155,h-.11)),stain*1.14,.008,
                 Rotation.from_euler('x',sign*np.arctan2(h-.11,d-.155)).as_matrix())
        art.case((x+sign*w*.32,y+h*.5,z),(.067,.033,d+.039),WEB,.008)
        art.case((x,y,z+sign*d*.5),(.203,.061,.044),RUBBER,.008)


def tie(art,cloth,x,y,z,wide,drop,dye):
    # Hanging hank of spare cord, with overlapping loops rather than a torus.
    # One textile strip per loop keeps the silhouette continuous around the bend.
    side = np.sign(x)
    for j in range(3):
        a = np.linspace(0,2*np.pi,27)[:,None]
        t = np.arange(6)*2*np.pi/6
        depth = .014*np.sin(t)
        yy = y+(drop*.5+.014*np.cos(t)+j*.013)*np.cos(a)-drop*.5
        zz = z+(wide*.5+.014*np.cos(t)+j*.022)*np.sin(a)+.023*np.sin(a*2+j)
        xx = x+side*(depth+.019*np.cos(3*a+j)+.019*j)
        cloth_grid(cloth,np.stack((xx,yy,zz),axis=2),dye*(1-.13*j),1.,True)
    art.case((x,y,z),(.141,.117,.104),WEB,.011)
    art.rod((x-side*.17,y,z),(x+side*.081,y,z),.023,BRASS)


def freight(art,cloth,key):
    # A full arched body with a closed rear and a shorter, partly unrolled delivery van.
    big = key=='92'
    half, y, a, b = (1.431,1.861,-1.157,3.431) if big else (1.145,1.593,-.673,3.1)
    h = 1.602 if big else 1.329
    paint = MOSS if big else rgb('796449')
    z = (a+b)*.5
    length = b-a
    bottom = 1.334 if big else 1.138
    art.case((0,bottom,z),(half*1.965,.116,length),SHALE,.02)
    for s in (-1,1):
        art.case((s*(half-.065),y-.017,z),(.071,.261,length),SHALE,.016)
        for j in range(3):
            art.case((s*(half-.048),bottom+.094+j*.143,z),(.064,.131,length),
                     paint*(.82+.098*j),.012)
        for zz in np.linspace(a+.043,b-.043,5):
            art.case((s*(half-.011),y-.246,zz),(.068,.594,.064),paint*.75,.01)
        for yy in (bottom+.06,y-.094):
            art.rod((s*(half-.055),yy,a),(s*(half-.055),yy,b),.024,SHALE,6)
    art.case((0,y-.243,b),(half*1.967,.47,.058),paint,.024)
    plate(art,key,(half*.593,y-.244,b+.071),(0,0,1),.913)
    for s in (-1,1):
        art.case((s*half*.91,y-.244,b+.049),(.106,.441,.054),SHALE,.011)
        art.case((s*half*.91,y-.159,b+.078),(.091,.102,.042),BRASS,.006)
        art.rod((s*.297,y-.416,b+.053),(s*.297,y-.134,b+.053),.018,WEB)
        art.case((s*.297,y-.159,b+.08),(.074,.064,.015),paint,.004)
    if not big:
        # The shaded open end contains packed textiles, not an empty hollow shell.
        art.case((0,1.827,2.138),(2.13,1.365,.09),RUBBER,.025)
        for i in (-1,1):
            satchel(art,cloth,(i*.496,1.767,2.65),(.988,.554,.701),KHAKI if i==-1 else MOSS)
        roll(art,cloth,(-.12,2.123,2.59),1.645,.13,WEB)
    canopy(art,cloth,(0,y,z),(half*2,h,length),6 if big else 5,
           rgb('737966') if big else rgb('ac9270'),.419 if big else .29,
           truck=True,open_back=not big,slope=.018 if big else -.245)
    for s in (-1,1):
        if big:
            # Canvas tool pockets and a tarnished toe rail over the long rear bed.
            satchel(art,cloth,(s*1.467,1.632,-.513),(.892,.353,.228),KHAKI,pi*.5)
            art.rod((s*1.447,1.433,.072),(s*1.447,1.433,3.339),.017,WEB)
            tie(art,cloth,s*1.471,1.792,2.633,.491,.317,KHAKI)
        else:
            tie(art,cloth,s*1.217,1.551,2.372,.628,.37,FADED)
            art.case((s*1.141,1.192,.215),(.178,.094,1.443),SHALE,.012)
            satchel(art,cloth,(s*1.158,1.387,.201),(1.312,.404,.221),MOSS,pi*.5)
    # Keep the inherited paired tall roof cues on the load's exposed forward corners.
    for s in (-1,1):
        x = s*(half-.128)
        art.rod((x,y-.33,a-.068),(x,y+h-.29,a-.068),.029,SHALE)
        art.rod((x,y+h-.29,a-.068),(x+.035*s,y+h+.544,a+.032),.012,WEB)
        art.rod((x+.035*s,y+h+.544,a+.032),(x+.035*s,y+h+.607,a+.039),.015,BRASS)
        art.case((x,y-.245,a-.032),(.12,.24,.11),paint,.01)


def utility(art,cloth,key,fitout=None):
    paint = {'90':KHAKI,'91':MOSS,'92':rgb('61634c'),'93':rgb('82755d')}[key]
    xyz = {'90':(-.439,.867,-2.514),'91':(.546,1.093,-2.604),
           '92':(-.229,.852,-3.566),'93':(.599,.792,-3.139)}[key]
    plate(art,key,xyz,(0,0,-1),.964)
    coachwork(art,key,paint)
    if fitout:
        fitout(art,cloth,key)
    elif key=='90':
        rack(art,.826,2.02,-.41,.771,.228,WEB)
        satchel(art,cloth,(-.299,2.24,.053),(.819,.426,.748),MOSS,.03)
        hamper(art,(.478,2.262,.056),(.637,.417,.799),rgb('886c45'))
        roll(art,cloth,(-.034,2.374,.631),1.448,.146,WEB)
        roll(art,cloth,(-.296,2.485,.058),.897,.119,KHAKI)
        for s in (-1,1):
            satchel(art,cloth,(s*1.094,1.134,.431),(.621,.413,.208),
                    rgb('786849') if s>0 else MOSS,pi*.5,.049*s)
            art.rod((s*1.089,1.369,.084),(s*1.089,1.369,.794),.017,WEB)
            for z in (.124,.727):
                art.rod((s*1.089,1.369,z),(s*1.013,1.369,z),.024,WEB)
    elif key=='91':
        rack(art,.882,2.367,-.62,2.126,.215,SHALE)
        art.case((0,2.425,1.239),(1.758,.186,1.742),WEB,.045)
        canopy(art,cloth,(0,2.493,1.242),(1.791,.443,1.757),3,MOSS,.147)
        satchel(art,cloth,(-.247,2.579,-.098),(.956,.342,.645),KHAKI,.115)
        for s in (-1,1):
            roll(art,cloth,(s*1.002,2.307,1.18),2.568,.112,KHAKI,pi*.5)
            slats(art,s*1.145,1.598,1.827,1.134,.409,4,paint)
            art.case((s*1.123,1.636,.583),(.123,.447,.965),paint,.033)
            satchel(art,cloth,(s*1.21,1.612,.588),(.868,.441,.215),MOSS,pi*.5)
            # Framed doors and step, not a featureless flat rear.
            art.case((s*.52,1.532,2.597),(.993,1.373,.081),paint,.021)
            art.case((s*.523,1.523,2.64),(.893,1.265,.023),paint*.77,.009)
            art.rod((s*.093,1.244,2.686),(s*.093,1.683,2.686),.021,SHALE)
            for yy in (1.005,1.899):
                art.case((s*.939,yy,2.67),(.214,.086,.064),SHALE,.01)
            art.case((s*.891,.848,2.675),(.192,.084,.045),OCHRE,.009)
        art.case((0,.671,2.633),(2.273,.171,.192),SHALE,.024)
        plate(art,key,(-.566,1.126,2.678),(0,0,1))
    else:
        freight(art,cloth,key)
    # Creased running boards, shaded wheel gaps and stepped sills. All trim belongs
    # to the sprung exterior; wheels and their contact patches are separate instances.
    width, front, rear = {'90':(.92,-1.82,1.59),'91':(.97,-2.04,1.498),
                          '92':(1.15,-2.14,2.544),'93':(.96,-1.786,1.733)}[key]
    for s in (-1,1):
        art.case((s*width*.54,.647,(front+rear)*.5),(.247,.249,rear-front+.398),SHALE,.035)
        art.case((s*width,.597,rear+.655),(.448,.666,.045),RUBBER,.014)
        if key in ('90','91'):
            art.case((s*(width+.137),.594,-.131),(.241,.072,1.902),SHALE,.021)
            for j in (-1,1):
                art.rod((s*width,.588,j*.639),(s*(width+.161),.779,j*.639),.034,paint)
        if key!='90':
            xx,yy,zz = {'91':(1.06,1.94,-1.05),'92':(1.097,2.15,-3.04),'93':(1.11,1.94,-2.42)}[key]
            art.rod((s*xx,yy-.095,zz),(s*(xx+.27),yy-.023,zz-.03),.019,SHALE)
            mount = .898 if key=='93' else xx-.083
            art.rod((s*mount,yy+.314,zz+.126),(s*(xx+.27),yy+.116,zz),.014,SHALE)
            art.case((s*(xx+.27),yy,zz),(.162,.297,.055),SHALE,.02)
            art.case((s*(xx+.27),yy,zz+.03),(.14,.26,.012),rgb('898f88'),.007)
        if key=='92':
            for j in range(2):
                art.case((s*1.15,.58+j*.207,-2.925),(.385,.036,.405),SHALE,.011)
            art.rod((s*1.109,1.945,-2.8),(s*1.109,1.945,-2.493),.024,WEB)
            art.rod((s*1.145,.56,-3.09),(s*1.145,1.035,-3.09),.024,WEB)
        if key in ('92','93'):
            h,z = (2.902,-2.955) if key=='92' else (2.661,-2.312)
            art.case((s*.739,h,z),(.183,.054,.103),SHALE,.011)
            art.case((s*.739,h+.027,z-.024),(.136,.058,.086),OCHRE,.02)
    if not fitout and key in ('90','91'):
        # Long thin tips rise from real roof rack corners rather than hovering above it.
        for i,s in enumerate((-1,1)):
            a = np.array([s*.82,2.108,.736]) if key=='90' else np.array([s*.886,2.47,2.108])
            b = a + [.033*s,1.07+i*.32,.122]
            art.rod(a,a+[0,.197,0],.042,SHALE)
            art.rod(a+[0,.197,0],b,.011,SHALE)
            art.rod(b,b+[0,.049,.009],.014,BRASS)
