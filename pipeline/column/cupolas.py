"""[FICTIONAL] Rolling display art for the four raised roof silhouettes.

These are exterior props. Each pose offset registers a game mesh to the
inspection camera and common animation rig. Sources in reference/patrol.
"""
from math import pi
import numpy as np
from scipy.spatial import cKDTree

from coach import plate, border
from column import Original, groups
from source import Panel
from foundry import (spin, rgb, Skin, DULL, DARK, BOOT,
                     PIN, PRISM, CASTING, RUBBER, COAT, FIXED, merged)
from motor import PEAT, stud
from stations import finish, circle, sight
from steelparts import cable, grab, ring

# Roof plane and turntable centre. The second pair registers the pivot
# on the split GLB. The static render and both motion tests share them.
DISPLAY = {130:(2.476,.079,3.012,-.193),
           131:(1.895,-.148,2.357,-.222),
           132:(2.268,.284,2.791,-.063),
           133:(2.524,-.071,3.027,-.413)}


def painted(k):
    # Repose the same licensed art used on three tank roofs. Omit
    # plinths and ground stands. The fourth casting is by SiMaI.
    obj=Original({130:'kumar',131:'nth',132:'86bda8015',133:'hensyu'}[k])
    a=Skin()
    tex={}
    for i,p in enumerate(obj.panels):
        lo,hi=p.position.min(0),p.position.max(0)
        if k==130:
            if lo[1]<=.09 or hi[1]<=.169 or i in range(187,194): continue
            turn=spin('y',-pi/2)
            p.position=(p.position-[.547,.256,.0])@turn.T*.744+[.0009,.0069,0.]
            p.normal=p.normal@turn.T
        if k==131:
            p.position+=[.0058,-.2057,.0]
            a.donor(p,[rgb('464641'),rgb('5f604e'),rgb('544f35')][i],CASTING)
            continue
        if k==132:
            if lo[1]<19.07: continue
            p.position=(p.position-[.0,21.,.0])@spin('y',pi).T*.023+[-.0002,.0019,.0]
            p.normal=p.normal@spin('y',pi).T
            source=obj.materials[p.material].get('pbrMetallicRoughness',{})
            base=np.array(source.get('baseColorFactor',[.09,.087,.072])[:3])
            a.donor(p,np.clip(base*.483+rgb('332a23')*.421,.011,.102),CASTING)
            continue
        if k==133:
            g,low,high=groups(p)
            mask=(low[:,1]>4.92)&(high[:,1]>5.)
            if not mask.any(): continue
            p=p.crop(mask[g])
            p.position=(p.position-[.0,6.39,3.08])@spin('y',pi).T*.092+[.0,.0077,-.514]
            p.normal=p.normal@spin('y',pi).T
        finish(a,obj,p,tex,DULL)
    return a


def sculpt(k,rack,offset):
    # Bake colour before reducing the small surface. Protect the
    # silhouette by keeping the outer metalwork samples in 3D.
    import fast_simplification
    import trimesh
    art=painted(k)
    p=merged(art.parts)
    c=np.vstack(art.colours)
    size=len(p.faces)
    if size>17600:
        # Keep the tip intact. A detached sun shade or end cap can
        # otherwise disappear despite looking large in the close view.
        g,low,high=groups(p)
        # The narrow supports tend to have far fewer triangles than
        # their end caps. Keep complete groups so decimation cannot
        # strand the high-density lenses in midair.
        at_end=(np.bincount(g,minlength=len(low))[g]<224) | (high[g,2]<-.859)
        lookup=cKDTree(p.position)
        if at_end.any():
            end=p.crop(at_end)
            rack.donor(Panel(end.position+offset,end.normal,end.uv,end.faces,0),
                       c[lookup.query(end.position)[1]],CASTING)
            p=p.crop(~at_end)
        _,idx,remap=np.unique((p.position*25000).round().astype('i'),axis=0,
                              return_index=True,return_inverse=True)
        pos=p.position[idx]
        faces=remap[p.faces]
        faces=faces[(faces!=np.roll(faces,1,axis=1)).all(1)]
        v,f=fast_simplification.simplify(pos,faces.astype('i'),target_count=13200 if k==132 else 9380,agg=7)
        skin=trimesh.Trimesh(v,f,process=False)
        skin.update_faces(skin.nondegenerate_faces(height=1.e-6))
        skin.remove_unreferenced_vertices()
        v,f=np.asarray(skin.vertices),np.asarray(skin.faces)
        normals=np.array(skin.vertex_normals)
        holes=np.linalg.norm(normals,axis=1)<.1
        normals[holes]=p.normal[cKDTree(p.position).query(v[holes])[1]]
        queries=lookup.query(v,k=3)[1]
        c=c[queries].mean(axis=1)
        p=Panel(v,normals,np.zeros((len(v),2)),f,0)
    p.position=p.position+offset
    rack.donor(p,c,CASTING)
    art=merged(rack.parts)
    print(k,'casting',size,'to',len(art.faces),'front',round(art.position[:,2].min(),4))


def collar(m,center,w):
    a,b,c=m.base,m.upper,m.c
    ring(a,center,w+.044,c*.742,.045)
    circle(a,center+[0,.043,0],w+.021,.013,24,c*.84,.018)
    ring(b,center+[.0,.077,.0],w-.028,BOOT,.019)
    ring(b,center+[.0,.115,.0],w,c,.021)
    b.pin(center+[.0,.125,.0],center+[.0,.14,.0],w-.056,DARK,42,FIXED)
    b.pin(center+[.0,.135,.0],center+[.0,.146,.0],w-.076,PEAT*.539,42,CASTING)
    for s in (-1,1):
        grab(b,center+[w*.488*s,.138,w*.39],(.0,.0,.113),(.0,.063,.0),PIN*.72,.013)


def framed(m,center,w,h,c,rot,rise=.0):
    # Four returns around a genuine opening. The two outside raised
    # lips are metal, the stepped inner one is rubber. Use a physical
    # recess and the moving sky reflection instead of a painted glint.
    a=m.upper
    inner_w=w*.739
    inner_h=h*.551
    def pos(x,y,z):
        return center+rot@[x,y,z]
    def frame(left,bottom,right,top,z,wide,c,style):
        outer=np.array([pos(x,y,z) for x,y in [(left,bottom),(left,top),(right,top),(right,bottom)]])
        inner=np.array([pos(x,y,z) for x,y in [(-inner_w*.5,rise-inner_h*.5),
                        (-inner_w*.5,rise+inner_h*.5),(inner_w*.5,rise+inner_h*.5),
                        (inner_w*.5,rise-inner_h*.5)]])
        a.mode=style
        border(a,outer,inner,c,rot@[.0,.0,wide])
        a.mode=COAT
        return inner
    frame(-w*.5,-h*.5,w*.5,h*.5,-.011,.061,c,COAT)
    frame(-inner_w*.5-.029,rise-inner_h*.5-.027,inner_w*.5+.029,
          rise+inner_h*.5+.027,-.027,.019,c*.893,COAT)
    aperture=frame(-inner_w*.5-.016,rise-inner_h*.5-.014,inner_w*.5+.016,
                   rise+inner_h*.5+.014,-.034,.013,BOOT,RUBBER)
    # A second retainer faces inwards towards the occupant.
    frame(-inner_w*.5-.018,rise-inner_h*.5-.018,inner_w*.5+.018,
          rise+inner_h*.5+.018,.054,-.008,DULL,FIXED)
    m.glass(aperture+rot@[.0,.0,.014])
    m.guards.append(m.panes.pop())
    a.box(pos(.0,h*.478,-.024),(w+.006,.026,.115),c*.923,.007,rot)
    for i in [-1,1]:
        for j in [-1,1]:
            stud(a,pos(i*w*.432,j*h*.409,-.013),rot@[.0,.0,-.012],.009,PIN*.83)
            stud(a,pos(i*w*.432,j*h*.409,.047),rot@[.0,.0,.011],.009,DULL)
        # Extra fasteners along the long lower strip.
        for x in [-.273,.0,.273]:
            stud(a,pos(x*w,i*h*.427,-.012),rot@[.0,.0,-.009],.008,c*.751)


def holds(a,k,root,c):
    # Stable hand registration on the bed. The wrists ride the yaw
    # group, independent of the sliding and elevating top casting.
    for s in [-1.,1.]:
        x,h,z={130:(.188,.483,-.114),132:(.168,.464,-.047),133:(.193,.493,-.12)}[k]
        p=root+[x*s,h,z]
        a.pin(p-[.0,.081,.0],p+[.0,.081,.0],.019,BOOT,14,RUBBER)
        for d in [-1.,1.]:
            v=p+[.0,.078*d,.0]
            a.pin(v-[.0,.01,.0],v+[.0,.01,.0],.025,DULL,12)
            a.pin(v,v+[.0,.0,-.088],.015,DULL,9)
        v=p+[0,-.078,-.078]
        a.pin(v,root+[s*.127,.282,-.179],.023,c,9,COAT)
        a.pin(v,v+[.0,.156,.0],.014,PEAT,8)


def station(m):
    k=m.key
    a,b,c=m.upper,m.rack,m.c
    level,z,rise,fore=DISPLAY[k]
    root=np.array([.0,level,z])
    pivot=np.array([.0,rise,fore])
    glass=rgb('304850')
    width={130:.514,131:.353,132:.447,133:.501}[k]
    collar(m,root,width)
    if k!=131: holds(a,k,root,c)
    sculpt(k,b,pivot)
    # Each roof has a different screen profile and grouping. All four
    # turn with their own shoulder and pivot round the same local pose.
    # Connect the rotating casting to the cheeks on the centre of the
    # pitch axis. Do not leave the grip or its trailing foot detached.
    b.pin(pivot+[-.144,.0,.0],pivot+[.144,.0,.0],.046,DULL,16)
    b.box(pivot+[.0,-.038,.0],(.109,.059,.149),DULL,.014,style=CASTING)
    # Bridges between disconnected islands on the simplified castings.
    # They follow the pitch group, including when the station dips on loss.
    if k==131:
        b.box(pivot+[.074,-.097,.07],(.109,.156,.104),DULL,.012,style=CASTING)
        b.box(pivot+[.138,.043,-.121],(.223,.064,.083),DULL,.011,style=CASTING)
        for z0 in [-.117,.03]:
            b.box(pivot+[.256,.119,z0],(.128,.083,.033),c*.883,.008)
    if k==133:
        b.pin([.041,2.943,-.667],[.063,2.943,-.667],.008,DULL,9)
    if k==132:
        b.pin([-.035,2.93,.138],[-.035,2.93,.231],.034,DULL,16)
        b.pin([-.05,2.811,-.594],[-.05,2.846,-.594],.013,DULL,10)
        b.pin([-.132,2.791,-.165],[-.132,2.791,-.207],.011,DULL,9)
        b.box(pivot+[.004,-.023,.161],(.075,.047,.271),DULL,.009,style=CASTING)
    depth=rise-level
    if k in [130,133]:
        for s in [-1.,1.]:
            folded=k==133
            span=.517 if folded else .548
            center=root+[s*span,depth-.01,.031]
            side=spin('z',-s*.214 if folded else .0)@spin('y',-s*pi*.5)
            framed(m,center,.691 if folded else .724,.517 if folded else .579,c,side,.041)
            a.box(root+[s*.466,.214,.051],(.091,.162,.687),c*.784,.014)
            # Two cheeks with an open slot down the middle.
            xy=root+[s*.367,depth+.089,-.482]
            rot=spin('y',-.326*s)@spin('x',-.162 if folded else .0)
            if folded:
                a.box(xy,(.319,.609,.041),c,.021,rot)
                a.box(xy+rot@[.0,.28,.0],(.333,.046,.067),c*.731,.014,rot)
                for y1 in [-.246,.211]:
                    for x1 in [-.124,.124]:
                        stud(a,xy+rot@[x1,y1,-.017],rot@[.0,.0,-.019],.012,c*.558)
                grab(a,xy+[.0,.14,-.017],(.146,.0,.056*s),(.0,.0,-.057),c,.012)
            else:
                framed(m,xy,.351,.611,c,rot,.082)
            cable(a,[root+[s*.241,.105,-.249],center+[-s*.097,-.146,-.273],xy+[.0,-.168,.0]],.033,c,9)
            p=root+[.43*s,.284,.397]
            a.box(p,(.113,.274,.13),c*.916,.017,side)
            a.pin(p-[.0,.0,.144],p+[.0,.0,.087],.021,DULL,9)
            grab(a,p+[.0,.0,.054],(.0,.204,.0),(.0,.0,.092),PEAT,.012)
            a.box(root+[s*.349,.273,.457],(.307,.351,.054),c,.015,spin('y',s*.486))
        for s in [-1.,1.]:
            grab(a,root+[s*.199,.239,.521],(.122,.0,.0),(.0,.0,.057),c*.631,.012)
            for y1 in [.184,.429]:
                stud(a,root+[s*.26,y1,.523],(.0,.0,.022),.012,DULL)
        a.box(root+[.0,.302,.499],(.626,.351,.059),c*.899,.013)
        if k==133:
            a.box(root+[.0,.549,.487],(.551,.323,.038),c*.84,.01)
        else:
            framed(m,root+[.0,.462,.49],.631,.428,c*.936,spin('y',pi))
            for s in [-1,1]:
                a.box(root+[s*.395,.871,-.493],(.367,.183,.037),c,.011,spin('y',-.369*s))
                a.pin(root+[s*.395,.687,-.493],root+[s*.395,.838,-.493],.034,PEAT,8)
    if k==131:
        # Compact optical housing, rear box and the cable behind the left cheek.
        a.box(root+[.0,.211,.0],(.626,.141,.443),c,.029)
        a.box(root+[.0,.206,.232],(.542,.171,.161),c*.721,.012)
        for x in [-.211,.211]:
            a.box(root+[x,.31,.094],(.068,.321,.324),c,.021,spin('x',-.101))
        sight(b,pivot+[.31,.122,-.063],.168,.171,c,glass)
        b.box(pivot+[.259,.048,-.024],(.131,.072,.264),c*.771,.011)
        cable(a,[root+[.271,.171,.261],root+[.346,.221,.193],root+[.364,.346,.084],
                 root+[.304,.451,.029]],.021,BOOT)
    elif k==132:
        for s in [-1,1]:
            a.box(root+[s*.251,.241,-.182],(.276,.318,.092),c,.015,spin('y',-.32*s))
            plate(a,[root+[s*x,y,z] for x,y,z in [(.199,.355,-.303),(.413,.347,-.196),
                  (.453,.59,-.178),(.32,.66,-.262),(.192,.64,-.303)]],[.0,.0,.047],c,edge=.013)
            # A rolled upper lip, three washers and a folded edge return.
            q=root+[s*.194,.641,-.296]
            r=root+[s*.321,.662,-.256]
            a.pin(q,r,.012,c*.724,7,COAT)
            a.pin(r,root+[s*.454,.589,-.172],.012,c*.707,7,COAT)
            for x,y,z1 in [(.223,.38,-.292),(.369,.382,-.225),(.248,.598,-.279)]:
                at=root+[s*x,y,z1+.008]
                stud(a,at,(.007*s,.0,-.023),.013,DULL)
            a.pin(root+[s*.429,.139,.211],root+[s*.387,.494,-.178],.028,c,8)
            a.pin(root+[s*.448,.188,-.181],root+[s*.421,.153,.043],.032,c,8,COAT)
            grab(a,root+[s*.446,.186,-.078],(.0,.0,.149),(.071*s,.01,.0),DULL,.016)
        a.box(root+[.0,.161,.419],(.609,.113,.216),c*.783,.018)
        a.pin(root+[.0,.398,.489],root+[.0,.388,.523],.284,c*.912,28,COAT)
        a.pin(root+[.0,.406,.523],root+[.0,.396,.544],.219,c*.746,28)
        grab(a,root+[.0,.491,.528],(.176,.0,.0),(.0,.0,.068),c,.015)
    for s in [-1.,1.]:
        x=.127*s
        delta=.256 if k==131 else .229
        p=pivot+[x,.0,.0]
        a.box(p+[.0,-delta*.5,.096],(.061,delta+.047,.318),c*.81,.015,spin('x',-.262))
        a.box(p+[.0,-delta+.018,.083],(.115,.126,.281),c,.01)
        p=pivot+[x-s*.047,.0,.0]
        a.pin(p,p+[s*.097,.0,.0],.074,PEAT,16)
        a.pin(p+[s*.095,.0,.0],p+[s*.116,.0,.0],.059,c,16,COAT)
        stud(a,p+[s*.115,.0,.0],(.014*s,0.,0.),.025,DULL)
    a.box(pivot+[.0,-.211,.092],(.344,.137,.311),c*.771,.021)
    if k in [130,133]:
        a.box(root+[.0,.205,-.239],(.439,.171,.387),c*.79,.014)
        b.box(pivot+[-.2,-.064,-.097],(.143,.173,.29),rgb('625e44'),.012,style=FIXED)
        b.box(pivot+[-.2,.031,-.097],(.157,.033,.302),rgb('58503d'),.007,style=CASTING)
        for i in [-1.,1.]:
            b.box(pivot+[-.204,-.057,-.097+.087*i],(.148,.181,.011),PEAT,.002,style=CASTING)
