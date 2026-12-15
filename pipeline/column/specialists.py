"""[FICTIONAL] Original closed cargo, patrol and recovery silhouettes on credited cab art."""
from concurrent.futures import ProcessPoolExecutor
from math import pi, atan2
from functools import partial
import sys
import numpy as np
from scipy.spatial.transform import Rotation
from detail import Detail, rgb
from column import body, coat
from workshop import utility, hamper, rack, tie, slats, plate, OCHRE, RUBBER, FADED
from drape import satchel, canopy, roll, MOSS, WEB, SHALE, KHAKI
from export import Exhibit

# Keep the wheel profiles in code/column.gd paired with these artist meshes.
FAMILIES = {13: ('90','91','93','93'), 14: ('92','92','92','93'), 15: ('93','92','92','93')}
PALETTE = list(map(rgb,['baa077','6f785a','555947','a88760']))
LIGHT = rgb('dbd7ba')
ORANGE = rgb('d87c2e')
METAL = rgb('7b7771')


def lamp(a,p):
    x,y,z = p
    for level,r,color in [(0,.107,SHALE),(.034,.085,ORANGE),(.108,.073,rgb('ffb039'))]:
        a.rod((x,y+level,z),(x,y+level+.061,z),r,color,12)


def compact(a,cloth,key,colour):
    w,y,front,end = (.89,2.003,-.39,.76) if key=='90' else (.91,2.364,-.65,2.16)
    rack(a,w,y,front,end,.11,SHALE)
    for i in range(6):
        x = (i-2.5)*.237
        a.case((x,y+.09,front-.029),(.204,.155,.185),SHALE,.023)
        a.case((x,y+.092,front-.119),(.179,.129,.035),METAL,.009)
        a.case((x,y+.093,front-.139),(.145,.107,.01),LIGHT,.003)
    if key=='91':
        for s in (-1,1):
            a.case((s*.52,1.532,2.597),(.993,1.373,.081),colour,.021)
            a.rod((s*.093,1.244,2.686),(s*.093,1.683,2.686),.02,SHALE)
            slats(a,s*1.138,1.6,1.398,1.671,.473,5,colour)
        hamper(a,(0,2.584,1.304),(1.432,.36,1.129),colour*.71)
    else:
        roll(a,cloth,(-.066,y+.151,.48),1.531,.116,WEB)
        for sign in [-1,1]:
            a.rod((sign*1.064,1.217,-.51),(sign*1.064,1.217,.872),.023,WEB)
            tie(a,cloth,sign*1.094,1.263,.118,.285,.456,KHAKI)
    satchel(a,cloth,(-.428,y+.178,front+.392),(.623,.285,.528),MOSS,.065)
    satchel(a,cloth,(.385,y+.144,front+.393),(.748,.249,.539),colour,-.04)


def flatbed(a,key,colour):
    w,base,start,end = (1.39,1.384,-1.103,3.432) if key=='92' else (1.121,1.231,-.597,3.054)
    z,length = (start+end)*.5,end-start
    a.case((0,base-.064,z),(w*2,.16,length),SHALE,.026)
    for j in range(11):
        a.case((0,base+.023,start+(j+.5)*length/11),(w*1.96,.028,length/11-.009),WEB*(.89+.07*(j%3)),.006)
    for s in (-1,1):
        a.case((s*(w-.063),base+.062,z),(.16,.288,length),colour,.026)
        for zz in np.linspace(start+.152,end-.124,8):
            a.case((s*(w+.009),base+.062,zz),(.036,.15,.066),SHALE,.006)
        a.case((s*w*.751,base-.062,end+.022),(.419,.131,.091),RUBBER,.012)
        a.case((s*w*.751,base-.056,end+.074),(.36,.094,.032),rgb('882715'),.008)
    plate(a,key,(w*.263,base-.033,end+.047),(0,0,1),.862)
    return w,base+.081,start,end


def bed(a,cloth,key,f,role):
    colour = PALETTE[f]
    if key in ('90','91'):
        compact(a,cloth,key,colour)
        return
    w,y,start,end = flatbed(a,key,colour)
    z,length = (start+end)*.5,end-start
    if role==13:
        for s in (-1,1):
            for i in range(3):
                a.case((s*(w-.054),y+.145+i*.187,z),(.067,.18,length-.013),colour*(1.-.08*i),.009)
            for zz in np.linspace(start+.06,end-.04,5):
                a.case((s*w,y+.347,zz),(.076,.716,.076),colour*.77,.012)
            satchel(a,cloth,(s*(w+.091),y+.259,z+.48),(.799,.447,.223),MOSS,pi*.5,.015*s)
        canopy(a,cloth,(0,y+.61,z-.758),(1.98*w,.84,1.898+f*.025),4,colour*.82,.227,truck=True,open_back=True)
        hamper(a,(.362,y+.22,z+.834),(.84,.414,.658),KHAKI)
        roll(a,cloth,(-.56,y+.24,z+.74),1.477,.225,MOSS,pi*.5)
        lamp(a,(-.783,y+1.832,start-.574))
    elif role==14:
        # Sealed fictional game prop, inert and opaque. The two shipping cases
        # are differentiated by their weathering, straps and sleeve panels.
        a.case((0,y+.247,z),(w*1.819,.501,length-.32),WEB,.038)
        for s in (-1,1):
            slats(a,s*w*.951,y+.285,z,2.847,.394,4,colour)
        cover_y = y+.48
        for side in (-1,1):
            x = side*w*.465
            half = w*.435
            h = [1.526,1.606,1.457,1.293][f]
            a.case((x,cover_y+h*.5,z),(half*2,h,length-.165),colour*.67,.065)
            for level in range(3+(f%2)):
                height = h/(3+(f%2))
                a.case((x+side*half,cover_y+height*(level+.5),z),(.049,height-.021,length-.32),colour*(.85+.06*level),.014)
            for j in range(4):
                zz = start+.254+j*((length-.508)/3)
                a.case((x,cover_y+h*.5,zz),(half*2+.115,h+.075,.116),colour*.672,.019)
                a.case((x+side*(half+.066),cover_y+h*.43,zz),(.038,.19,.135),SHALE,.011)
            for sign in (-1,1):
                zz = z+sign*(length-.124)*.5
                a.case((x,cover_y+h*.499,zz),(half*1.82,h*.92,.067),colour,.019)
                a.case((x,cover_y+h*.499,zz+.039*sign),(half*1.566,h*.788,.022),colour*.85,.007)
                a.case((x+.18,cover_y+h*.242,zz+.058*sign),(.268,.162,.009),LIGHT*.53,.002)
                for i in range(4):
                    a.case((x+.15,cover_y+h*.24+i*.016,zz+.066*sign),(.178,.006,.004),SHALE,.001)
            for k in range(3):
                a.rod((x+(k-1)*.17,cover_y+h,z-length*.36),(x+(k-1)*.17,cover_y+h,z+length*.36),.022,colour*.74,5)
        roll(a,cloth,(0,y+.63,end-.023),w*1.639,.141,KHAKI)
    else:
        # Closed workshop drawers and a folded towing frame with a cloth sling.
        for s in (-1,1):
            x = s*(w-.341)
            a.case((x,y+.405,z),(.692,.882,length-.027),colour,.034)
            for j in range(4):
                zz = start+(j+.5)*length*.25
                a.case((x+s*.352,y+.432,zz),(.048,.749,length*.25-.053),SHALE,.016)
                a.case((x+s*.384,y+.432,zz),(.04,.689,length*.25-.107),colour*.931,.013)
                a.case((x+s*.414,y+.661,zz),(.039,.046,.257),METAL,.011)
            a.rod((x,y+.853,z-.266),(x,y+1.535,z-.266),.073,SHALE)
            a.rod((x,y+.866,z+.54),(x,y+1.509,z-.266),.055,colour)
            lamp(a,(x,y+1.62,z-.266))
            for j in range(6):
                a.case((x+s*.426,y+.167,start+.26+j*.181),(.01,.114,.094),ORANGE if j%2 else LIGHT,.002)
        a.rod((-w+.34,y+1.57,z-.266),(w-.34,y+1.57,z-.266),.08,OCHRE)
        a.case((0,y+.61,z-.578),(.739,1.108,.726),SHALE,.046)
        theta = -.277
        a.case((0,y+1.52,z+.573),(.477,.566,length*.815),colour,.054,Rotation.from_euler('x',theta).as_matrix())
        for s in (-1,1):
            a.rod((s*.228,y+.719,z+.016),(s*.21,y+1.66,z+1.44),.09,OCHRE)
        a.rod((-.211,y+1.959,end+.108),(.21,y+1.959,end+.108),.196,SHALE,16)
        tie(a,cloth,.18,y+1.94,end+.217,.337,.735,WEB)
        roll(a,cloth,(w-.34,y+1.,z+.824),1.19,.187,KHAKI,pi*.5)
        hamper(a,(-w+.341,y+1.099,z-.975),(.511,.473,.74),MOSS)


def build(code):
    role,f = divmod(code,10)
    key = FAMILIES[role][f]
    v = body(key)
    out = Exhibit('body'+str(code))
    coat(v,key,out)
    art,cloth = Detail(),Detail()
    utility(art,cloth,key,partial(bed,f=f,role=role))
    art.surface(out)
    cloth.surface(out,'textile')
    out.write()
    print(code,'using',key,flush=True)


if __name__=='__main__':
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(build,list(map(int,sys.argv[1:])) or [role*10+f for role in FAMILIES for f in range(4)]))
