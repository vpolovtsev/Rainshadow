"""[FICTIONAL] Original recovery vehicles on credited cab art."""
from concurrent.futures import ProcessPoolExecutor
from math import pi
from functools import partial
import sys
import numpy as np
from scipy.spatial.transform import Rotation
from detail import Detail, rgb
from column import body, coat
from workshop import utility, hamper, tie, plate, OCHRE, RUBBER
from drape import roll, MOSS, WEB, SHALE, KHAKI
from export import Exhibit

# Keep the wheel profiles in code/column.gd paired with these artist meshes.
FAMILIES = {15: ('93','92','92','93')}
PALETTE = list(map(rgb,['baa077','6f785a','555947','a88760']))
LIGHT = rgb('dbd7ba')
ORANGE = rgb('d87c2e')
METAL = rgb('7b7771')


def lamp(a,p):
    x,y,z = p
    for level,r,color in [(0,.107,SHALE),(.034,.085,ORANGE),(.108,.073,rgb('ffb039'))]:
        a.rod((x,y+level,z),(x,y+level+.061,z),r,color,12)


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


def bed(a,cloth,key,f):
    colour = PALETTE[f]
    w,y,start,end = flatbed(a,key,colour)
    z,length = (start+end)*.5,end-start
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
    utility(art,cloth,key,partial(bed,f=f))
    art.surface(out)
    cloth.surface(out,'textile')
    out.write()
    print(code,'using',key,flush=True)


if __name__=='__main__':
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(build,list(map(int,sys.argv[1:])) or [role*10+f for role in FAMILIES for f in range(4)]))
