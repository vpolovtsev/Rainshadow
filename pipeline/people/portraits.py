"""Paint bind-space portraits and matching tangent-space relief, 2 pixels/mm.

Twenty faces share one projection over the lids and inset corneas. Alpha on
portraits is signed 1/16 mm displacement about 128, not transparency. Skin is
linear XY normal / roughness. No photographs or captured faces are sampled.
"""
# [FICTIONAL] Skin detail, lighting response and face variation are authored.
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from rig import OUT, smooth

# Complexion, hair, beard, upper lip, age, expression, chin/jaw/nose/cheek (mm).
CAST = [
    ((204,152,125),(86,59,41),.10,.14,.17, .75,(-3.1,-5.4, 2.1,-1.6)),
    ((149, 97, 74),(40,29,24),.35,.61,.37,-.43,( 1.9, 3.2,-4.2, 3.6)),
    ((184,130,105),(54,39,31),.89,.86,.59, .24,( 2.1, 1.4, 3.2,-2.7)),
    ((176,119, 85),(45,34,28),.16,.31,.25, .53,(-1.7,-4.2,  .3, 3.1)),
    ((196,140,112),(76,63,54),.61,.57,.93,-.21,( 1.8, 3.6,-2.5, 1.9)),
    # [FICTIONAL] A further three rows. Color, hair, contour and age are
    # independent of the outfit. All of these are invented game characters.
    ((163,108, 76),(38,28,26),.78,.61,.42,-.12,(-1.4, 2.8, 1.1, 2.3)),
    ((217,163,143),(115,79,58),.09,.11,.24, .74,( 3.4,-2.8,-2.8, 1.9)),
    ((117, 72, 51),(28,24,23),.25,.77,.33,-.37,(-2.9,-3.1,-3.8, 3.6)),
    ((182,137,104),(44,35,28),.38,.84,.79, .12,( 2.3, 4.1, 3.6,-1.4)),
    ((191,127,102),(70,48,43),.16,.16,.54,-.58,(-3.7, 3.6,  .7,-2.9)),
    ((172,126, 94),(42,31,26),.37,.19,.27, .18,( 1.3,-.7,-2.6, 3.9)),
    ((198,135,104),(72,51,34),.83,.74,.75,-.14,(-2.5, 4.1, 4.2,-2.9)),
    ((215,157,125),(118,72,40),.21,.53,.46, .36,(1.7,-3.2, 1.5,-2.7)),
    ((127, 86, 69),(35,28,28),.62,.67,.59,-.34,( 3.7, 3.7,-3.7, 1.5)),
    ((186,134,101),(51,33,25),.11,.09,.22, .82,(-1.9,-4.3,-1.2, 3.5)),
    ((212,155,121),(94,62,39),.24,.94,.71, .47,( 3.4, 3.9, 3.4,-2.1)),
    ((142, 91, 72),(39,29,27),.12,.13,.25,-.05,( .9,-3.4,-3.2,-1.4)),
    ((188,132, 94),(42,30,22),.08,.17,.22,-.42,(-1.2, 2.3, 1.7, 2.4)),
    ((189,140,114),(68,60,54),.82,.8,.94, -.5,( .8,-1.3, 2.7,-3.6)),
    ((153,101, 75),(36,27,25),.42,.71,.47, .56,(-3.7,-2.4,-1.4, 2.8)),
]


def paint(i, cast):
    skin, hair, beard, upper, age, smile, shape = cast
    rng = np.random.default_rng(991+i)
    v,u = np.mgrid[:512,:512].astype('f')
    x=(u-255.5)*.5; y=1944.-(v+.5)*.5; a=np.abs(x)
    side=np.tanh(x*.12)
    cant=side*[.82,-.72,1.19,.67,-1.13][i%5]
    color=np.broadcast_to(np.array(skin,dtype='f'),x.shape+(3,)).copy()

    def noise(scale):
        grain=rng.standard_normal(x.shape,dtype='f')
        if scale: grain=gaussian_filter(grain,scale)
        return grain/grain.std()

    def spot(dx,dy,w,h):
        return np.exp(-(dx/w)**2-(dy/h)**2)

    def glaze(mask,rgb):
        color[:] += mask[...,None]*np.asarray(rgb,dtype='f')

    def tint(mask,rgb):
        color[:] += (np.asarray(rgb,dtype='f')-color)*mask[...,None]

    pores=noise(0); stipple=noise(.68); patch=noise(2.9); flush=noise(13.)
    # Broken vascular colour, sun on the zygoma and nose, cooler thinner
    # orbital skin. Keep the broad value masses after mip filtering.
    sun=spot(a-44.,y-1838.+cant,24.,17.)+.77*spot(x,y-1828.,14.,16.)
    glaze(flush,(4.1,2.,1.2)); glaze(patch,(3.3,3.,2.9))
    glaze(stipple*2.3+pores*1.7,(1.,.92,.86))
    ducts=smooth((stipple-1.06)/1.66)
    glaze(sun*ducts,(-19.,-16.,-13.))
    lentigines=smooth((noise(1.88)-1.68)/1.39)*sun
    glaze(lentigines*(.42+age),(-28.,-32.,-26.))
    freckles=smooth((noise(1.19)-1.51)/1.35)*sun
    glaze(freckles*[1.22,.3,.41,.56,.88][i%5],(-39.,-43.,-32.))
    cheek=spot(a-46.,y-1837.+cant,24.,18.)
    hollow=spot(a-55.,y-1808.-.53*(a-41.)-cant,19.,19.)
    glaze(cheek*(1.+flush*.21),(13,-1,-2))
    glaze(spot(a-62.,y-1802.,19.,33.),(-11,-9,-7))
    glaze(hollow*(.75+age*.48),(-17,-15,-11))
    glaze(spot(a-42.,y-1842.+cant,21.,8.),(10,9,7))
    glaze(spot(a-31.,y-1868.,23.,14.),(-20,-19,-14))
    glaze(spot(a-17.,y-1854.,7.,19.),(-9,-7,-4))
    # Relief is in mm. Only broad, low-gradient features displace vertices;
    # a fine field adds furrows, follicles and creases to the normals alone.
    detail=.031*stipple+.026*patch-.062*sun*ducts
    for row in range(3):
        wrinkle=y-1892.-row*5.+np.sin(x*.15+i)*.56+.33*patch-.035*x
        line=spot(x,wrinkle,36.,.84)*age
        glaze(line,(-15.,-12.,-9.)); detail-=.21*line
    # Alar fold and nostril. The soft sidewall is the major value change,
    # not an outline all the way around the tip of the nose.
    wing=[-.7,1.6,-.6,.8,1.2][i%5]
    bridge=spot(x+.5*cant,y-1845.,7.5,24.)
    nose=spot(x,y-1822.,16.+wing,15.)
    alar=spot(a-14.-wing-.6*cant,y-1821.+cant,6.,7.6)
    nostril=spot(a-10.-.48*wing-.43*cant,y-1811.-.21*a+.31*cant,4.9+wing*.38,2.3)
    edge=spot(a-19.-wing+.13*(y-1822.),y-1820.+cant,2.2,7.7)
    glaze(bridge,(9,9,6)); glaze(nose,(9,-3,-5)); glaze(alar,(7,5,3))
    glaze(spot(a-14.,y-1838.,6.,14.),(-10,-10,-8))
    glaze(spot(x,y-1826.,8.,6.),(10,9,6))
    glaze(edge,(-21,-18,-14)); detail-=edge*.47
    glaze(spot(x,y-1810.-a*.17,16.,4.8),(-23,-22,-17))
    tint(smooth(nostril*1.21)*.85,(56,26,20)); detail-=nostril*.51
    philtrum=spot(x,y-1802.,3.5,6.)
    glaze(philtrum,(-13,-12,-8)); detail-=philtrum*.28
    glaze(spot(a-5.,y-1802.,2.2,6.),(7,6,5))
    fold=a-19.-(1813.-y)*.61-.39*patch-wing+.54*cant
    line=spot(fold,y-1801.,2.3,19.)*(.35+age)
    glaze(line,(-21,-17,-12)); detail-=.43*line
    glaze(spot(fold-3.9,y-1797.,2.9,16.)*age,(10,8,7))
    # Tear trough and broken lower-lid crease. No static iris or lash: those
    # follow the moving upper lid, down to the last reflected highlight.
    d=a-35.; lid=1856.+d*d*.016+d*.08+.21*patch+cant*.83
    socket=spot(d,y-1872.-cant,21.,8.)
    bag=spot(d,y-lid-2.1,14.,3.7)
    crease=spot(d,y-lid,14.5,1.1)*(.45+age)
    glaze(socket,(-14,-13,-9)); glaze(bag,(-9,-12,-6))
    glaze(crease,(-22,-17,-13)); detail+=.34*bag-.32*crease
    glaze(spot(d,y-lid+2.,14,1.55)*(.44+age),(10,8,7))
    for j in range(3):
        line=spot(a-55.,y-1866.+(a-47.)*(j*.34-.23)+.41*patch,7.1,.92)*age
        glaze(line,(-21,-17,-13)); detail-=.19*line
    brow_y=1881.+cant*1.51-(a-38.)**2*.009+1.57*np.sin(i+a*.13)
    brow_y+=[0.,-1.2,-1.9,.67,-1.1][i%5]+.12*patch
    brow=spot(a-35.,y-brow_y,24.,[3.6,4.6,5.7,3.5,4.9][i%5])
    brow*=smooth((a-9.-cant)/8.)*smooth((65.-a)/12.)
    frown=spot(a-9.+.16*(y-1887.),y-1885.,1.7,7.6)*age
    glaze(frown,(-21,-17,-12)); detail-=.28*frown
    # Cupid's bow, unequal lip fullness, a lightly parted seam and corners
    # anchored to the neutral sculpt rather than a straight horizontal slit.
    radius=[27.,30.,29.,26.,29.][i%5]
    arc=1792.33-.96*np.exp(-((a-10.)/6.)**2)+.26*np.sin(x*.23+i)
    arc+=(.92*smile-.58)*smooth((a-14.)/13.)+.051*x+.53*cant
    width=smooth((radius+3.5-a)/8.5)
    fullness=[.86,1.2,1.,1.12,.89][i%5]
    top=spot(x,y-arc-2.65-1.58*np.exp(-((a-6.)/4.5)**2),radius*1.14,3.38*fullness)*width
    bottom=spot(x,y-arc+4.38,radius*.83,4.86*fullness)*width
    opening=[1.06,1.61,1.44,1.86,1.16][i%5]+.45*np.exp(-(x/10.)**2)
    seam=np.exp(-((y-arc)/(opening+.08*patch))**2)*width
    corners=spot(a-radius,y-arc,3.6,2.6)
    glaze(top,(-26,-40,-33)); glaze(bottom,(0,-23,-15))
    glaze(spot(x+1.,y-arc+4.8,11.,1.38),(14,11,9))
    glaze(spot(x,y-1779.,17.,4.),(-21,-19,-16))
    glaze(spot(x,y-1766.,18.,8.),(10,9,7))
    tint(seam*.86,(57,28,24)); glaze(corners,(-37,-31,-24))
    detail+=.25*top+.21*bottom-.37*seam-.34*corners
    detail+=.049*noise((1.98,.45))*(bottom+top)
    # Tilt and cluster short hairs in the direction of growth, out along the
    # brow arch, down around the mouth and back under the jaw. Keep a soft
    # pigment mass underneath; that survives even at a few pixels per cheek.
    clumps=noise((4.6,2.3)); roots=noise(.36)
    beard_line=1792.+np.maximum(a-26.,0.)*.68+.003*(a-31.)**2+2.6*cant
    jaw=smooth((beard_line-y+patch*2.2+flush*2.9+clumps*3.)/24.)
    jaw*=smooth((y-1716.)/26.)*smooth((89.-a)/22.)
    chin_hair=spot(x,y-1759.,31.,20.)
    underlip=spot(x,y-1777.,11.,5.8)
    shadow=np.maximum(.86*jaw,.77*chin_hair+.61*underlip)
    if i%5==1: shadow*=.58+.47*spot(x,y-1766.,32.,36.)
    if i%5==4: shadow*=1.04-.41*spot(a-32.,y-1777.,13.,13.)
    whisker=spot(a-13.,y-1802.6+.21*a+.36*cant,16.9,6.2)
    whisker*=smooth((a+1.)/6.)*smooth((34.-a)/11.)
    growth=np.maximum(shadow*beard,whisker*upper)
    growth*=1.-smooth((top+bottom+seam+nostril)*1.39)
    growth=np.maximum(growth,brow*[.76,.86,.97,.86,.91][i%5])
    angle=np.where(y>1850.,1.73-(a-29.)*.022,.43-.012*a+whisker*.88)
    angle+=.17*patch
    du=side*np.sin(angle); dv=np.cos(angle)
    strands=sum(map_coordinates(roots,[v+dv*q,u+du*q],order=1,mode='nearest') for q in range(-3,4))
    strands/=strands.std()
    base=np.clip(growth*(.86+.093*clumps+.078*flush),0.,.86)
    tint(base*.47,np.array(hair)+[9.,15.,21.])
    density=np.clip(growth*(.82+.31*strands+.24*roots+.14*clumps),0.,.97)
    grey=smooth((strands+.59*clumps-1.43)/1.31)*age*89.
    tint(density,np.array(hair)+(strands*6.+grey+pores*6.)[...,None])
    detail+=.105*density*strands+.055*roots*base
    # [FICTIONAL] Irregular brow hairs and the creases around a moving
    # eye. The character's own lid occludes the globe in the vertex shader.
    ridge=spot(a-35.,y-1875.-.17*(a-33.)+cant,15.,1.9)
    glaze(ridge*(.62+.41*age),(-11,-10,-10))
    detail-=ridge*(.12+.18*age)
    for j in range(4):
        s=(a-47.)*(.18-.27*j)
        furrow=spot(a-57.-j*.88,y-1867.-s+.31*patch+cant,9.-j*.57,.66+.12*j)
        furrow*=smooth((a-44.)/10.)*smooth((age-.13)/.7)
        detail-=.285*furrow
        glaze(furrow,(-14.,-15.,-12.))
    # Dry lips have short nearly vertical cracks and a softer wet edge.
    grain=noise((2.3,.41))
    splits=(top+bottom)*smooth((-grain-.31)/1.49)
    glaze(splits,(-11.,-17.,-14.))
    detail-=.144*splits
    lower_edge=spot(x,y-arc+2.,16.,.98)*bottom
    glaze(lower_edge*(.45+stipple*.16),(23.,14.,13.))
    detail+=.13*lower_edge
    # Pigment follows creases across the cheek. Keep the main plane
    # relatively quiet so the pores do not turn into painted gravel.
    mouth_line=spot(a-radius-.164*(1792.-y),y-1787.,2.7,6.3)
    glaze(mouth_line*(.31+age),(-11.,-9.,-7.))
    detail-=mouth_line*.29*age
    sideburn=spot(a-65.,y-1827.,8.,24.)*beard
    glaze(sideburn*(1.+.35*roots),(-54,-42,-33))
    # A few sun spots and broken highlights along the sweat channels.
    # The fourth surface channel stores where a bead can form. Motion
    # and rain control the strength of this layer in cloth.gdshader.
    zone=(.79*spot(a-52.,y-1875.,18.,43.)+.67*spot(a-56.,y-1839.,16.,33.)
          +.81*spot(x,y-1897.,34.,14.)+.78*spot(x,y-1821.,14.,13.))
    area=np.clip(zone*(1.-.94*growth)*(1.-.85*socket),.0,1.)
    dot=smooth((noise((1.27,.81))-1.67)/1.56)
    tracks=noise((11.,1.1))
    wet=area*np.clip(.13+.48*dot+1.21*dot**2+.37*smooth((tracks-.79)/1.53),.0,.99)
    salt=area*smooth((noise((1.21,1.56))-1.86)/1.74)
    glaze(salt,(18.,14.,11.))
    detail+=.056*salt
    # Resolve identity-dependent planes in light as well as in silhouette.
    chin=spot(x,y-1752.,29.,23.)
    jawbone=spot(a-61.,y-1783.,26.,41.)
    contour=chin*shape[0]+jawbone*shape[1]+nose*shape[2]+cheek*shape[3]
    contour+=cant*(.89*jawbone+.87*cheek+.97*nose)
    contour+=bridge*[1.4,-1.8,1.9,-1.3,-.9][i%5]+alar*wing
    contour+=spot(d,y-1886.,25.,9.)*[.2,1.4,2.,-.4,1.2][i%5]
    contour+=spot(a-43.,y-1852.,18.,11.)*(age*1.96-.67)
    contour+=spot(a-41.,y-1792.,16.,24.)*[-2.4,1.7,-2.,2.1,-3.3][i%5]
    contour+=(.86*bottom+.62*top)*(fullness-.71)+1.63*smile*spot(a-28.,y-1792.,9.,9.)
    breadth=np.sin(i*2.421+.85)
    plane=np.cos(i*1.701-.857)
    contour+=1.68*breadth*spot(a-54.,y-1808.,21.,22.)
    contour+=1.21*plane*spot(x,y-1812.,12.,22.)-.91*breadth*hollow
    contour+=.62*plane*spot(a-9.,y-1881.,8.,11.)
    # Preserve the moving clearance between the lid and eye. The rim
    # thickness is smaller than the full range of the cheek contours.
    contour*=1.-smooth((18.-abs(a-35.6))/6.)*smooth((14.-abs(y-1867.))/6.)
    # Bright narrow highlights along the nose, lips and brow pad contrast
    # with the broad, dry return from fine hair and the jawline.
    matte=.697+.025*patch+.023*stipple+.018*flush+.12*base
    matte-=.145*nose+.108*bridge+.089*cheek+.148*bottom+.048*top
    matte+=.06*seam-.074*spot(d,y-1884.,22.,8.)
    dy,dx=np.gradient(.79*contour+detail,.5)
    scale=127.5/np.sqrt(1.+dx*dx+dy*dy)
    surface=np.dstack((127.5-dx*scale,127.5+dy*scale,255.*np.clip(matte,.4,.88),7.+247.*wet))
    mid=gaussian_filter(color,(1.54,1.54,0.))-gaussian_filter(color,(5.75,5.75,0.))
    color+=np.clip(mid*.27,-8.,8.)
    portrait=np.dstack((color,128.+contour*16.))
    return np.clip(portrait,0,255).astype('uint8'),surface.round().astype('uint8')


if __name__=='__main__':
    import argparse
    from pathlib import Path
    parser=argparse.ArgumentParser()
    parser.add_argument('--out',type=Path,default=OUT)
    args=parser.parse_args()
    args.out.mkdir(exist_ok=True,parents=True)
    assert len(CAST)==20
    plates=[paint(i,cast) for i,cast in enumerate(CAST)]
    for name,tiles in zip(('portraits','skin'),zip(*plates)):
        grid=np.concatenate([np.concatenate(tiles[j:j+5],axis=1) for j in range(0,20,5)])
        assert grid.shape==(2048,2560,4)
        Image.fromarray(grid).save(args.out/(name+'.png'),compress_level=4)
        print(name,grid.shape,flush=True)
