# [FICTIONAL] Rendered vehicle fittings, shape and finish are game art.
"""Sun visors, weather seals, steps and pressed cab trim, in body space."""
from scipy.spatial.transform import Rotation
from detail import rgb
from drape import SHALE, BRASS


SEAL = rgb('272827')
AMBER = rgb('cc8131')
NICKEL = rgb('938e7c')


def _grille(art,paint,key):
    # Set the whole inset back along the rake of the nose, including the lips.
    if key=='91':
        origin,w,h,rake,count = (0,1.383,-2.558),1.294,.369,.441,4
    else:
        origin,w,h,rake,count = (0,1.528,-3.454),1.428,.519,.071,6
    basis = Rotation.from_euler('x',rake).as_matrix()
    art.case(origin,(w+.087,h+.068,.112),paint,.032,basis)
    art.case(origin+basis@[0,0,-.063],(w,h,.026),SEAL,.011,basis)
    for i in range(count):
        p = origin+basis@[0,h*((i+.5)/count-.5),-.096]
        art.case(p,(w-.043,.032,.059),paint*1.19,.009,basis)
    for sign in (-1,1):
        p = origin+basis@[sign*w*.293,0,-.117]
        art.case(p,(.032,h+.036,.033),SHALE,.009,basis)


def _visor(art,paint,key):
    # Low rain channel on the smaller cars; broader, cantilevered sun brows on
    # the two freight cabs. The faded enamel edge catches a line of sky.
    width,y,z,reach = {'90':(2.071,1.92,-.866,.152),'91':(1.94,2.233,-1.189,.194),
                       '92':(2.343,2.848,-3.061,.397),'93':(2.106,2.594,-2.382,.292)}[key]
    basis = Rotation.from_euler('x',-.157).as_matrix()
    center = (0,y,z)
    art.case(center,(width,.051,reach),paint*1.27,.017,basis)
    art.case(center+basis@[0,-.018,-reach*.5],(width+.013,.049,.032),SHALE,.007,basis)
    art.case(center+basis@[0,.011,-reach*.5],(width+.023,.022,.037),NICKEL,.006,basis)
    for sign in (-1,1):
        x = sign*(width*.5-.125)
        art.rod((x,y-.083,z+reach*.38),(x,y,z-reach*.364),.015,SHALE)
        if key in ('91','92'):
            art.case((x,y+.049,z-.037),(.163,.072,.105),SEAL,.017)
            art.case((x,y+.053,z-.089),(.128,.051,.031),AMBER,.011)


def _wipers(art,key):
    y,z,tilt,w = {'91':(1.728,-1.359,.395,.91),'92':(2.152,-3.237,.413,1.052),
                  '93':(1.994,-2.46,.296,.875)}[key]
    for s in (-1,1):
        def pane(x,h,d):
            outward = .041*x if key=='92' else 0.
            return (s*x*w,y+h,z+h*tilt+outward-d)
        art.rod(pane(.78,-.018,-.012),pane(.78,-.018,.069),.029,SHALE)
        art.rod(pane(.78,-.018,.055),pane(.485,.098,.058),.012,NICKEL)
        art.rod(pane(.168,.084,.035),pane(.865,.113,.035),.014,SEAL)
        art.rod(pane(.302,.095,.049),pane(.695,.111,.049),.009,SHALE)


def coachwork(art,key,paint):
    _visor(art,paint,key)
    if key!='90':
        _wipers(art,key)
    if key in ('91','92'):
        _grille(art,paint,key)
    for s in (-1,1):
        if key=='90':
            # Bright folded step and two dark rubber pads, just outside the doors.
            art.case((s*1.192,.613,-.147),(.042,.061,1.934),NICKEL,.009)
            for z in (-.58,.383):
                art.case((s*1.115,.642,z),(.177,.029,.492),SEAL,.007)
            continue
        x,y,z = {'91':(1.132,1.478,-.268),'92':(1.204,1.921,-2.193),
                 '93':(1.232,1.787,-1.519)}[key]
        # Recessed finger cups with an overhanging chrome bail, and a scuffed sill.
        art.case((s*x,y,z),(.039,.101,.216),SHALE,.014)
        art.rod((s*(x+.037),y+.013,z-.082),(s*(x+.037),y+.013,z+.082),.019,NICKEL)
        for k in (-1,1):
            art.rod((s*x,y+.013,z+k*.081),(s*(x+.037),y+.013,z+k*.081),.018,NICKEL)
        if key=='91':
            art.case((s*1.129,1.122,-.595),(.056,.458,.781),paint*.78,.021)
            art.case((s*1.164,1.128,-.595),(.027,.348,.661),paint,.011)
            art.rod((s*1.167,.823,-1.043),(s*1.167,.823,-.057),.024,SHALE)
            for h in (.948,1.394):
                art.case((s*1.154,h,-1.081),(.073,.074,.126),BRASS*.71,.012)
            # The original projection was flat paint; give the corner a shadowed
            # housing and a warm, unlit lens instead.
            rake = Rotation.from_euler('x',.441).as_matrix()
            art.case((s*.924,1.409,-2.537),(.337,.261,.116),SEAL,.032,rake)
            art.case((s*.886,1.426,-2.593),(.201,.158,.038),NICKEL*1.55,.014,rake)
            art.case((s*1.049,1.427,-2.591),(.075,.162,.046),AMBER,.011,rake)
        else:
            large = key=='92'
            zz = -2.535 if large else -1.797
            yy = 1.615 if large else 1.529
            art.case((s*x,yy,zz),(.034,.319,.866 if large else .603),paint*.82,.012)
            for dh in (-.119,.119):
                art.case((s*(x+.023),yy+dh,zz),(.021,.028,.787 if large else .551),paint*1.21,.006)
            rail = -2.918 if large else -2.175
            low = 1.414 if large else 1.425
            art.rod((s*(x+.064),low,rail),(s*(x+.064),1.916,rail),.021,SHALE)
            for h in (low,1.916):
                art.rod((s*(x+.064),h,rail),(s*(x-.066),h,rail),.022,SHALE)
            art.case((s*(x+.021),1.381,rail+.167),(.053,.074,.13),AMBER,.011)
            if large:
                art.case((s*.904,1.051,-3.468),(.327,.079,.121),SHALE,.02)
            else:
                art.case((s*.913,1.735,-2.818),(.159,.069,.064),AMBER,.015)
                art.rod((s*1.193,1.294,-2.11),(s*1.193,1.294,-1.442),.026,NICKEL)
