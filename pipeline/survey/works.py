# [FICTIONAL] Building dimensions, staging, foliage and lighting are artistic choices.
"""Run Blender 4.5 in background with factory settings and --python.
Optional asset names after -- select parts to rebuild. Frame is Z up,
front positive Y. Export is Y up, front negative Z. [FICTIONAL] The
buildings and reusable launcher are original art in compressed scale.
See reference/spaceport for the NASA photographs used in this pass.
"""
from pathlib import Path
from math import pi, sin, cos, atan2, hypot
import bpy, bmesh, random, sys
from mathutils.bvhtree import BVHTree
from mathutils import Vector, Matrix

src = Path(__file__).parent
out = src.parents[1]/'assets/survey'
rand = random.Random(7021)
selected = set(sys.argv[sys.argv.index('--')+1:]) if '--' in sys.argv else set()
bpy.ops.wm.read_factory_settings(use_empty=True)

def finish(name, color, metal=0, rough=.64, scan=None, luminous=0, tile=2.9):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    bs = nodes['Principled BSDF']
    rgb = [c**2.2 for c in color]
    bs.inputs['Base Color'].default_value = (*rgb, 1)
    bs.inputs['Metallic'].default_value = metal
    bs.inputs['Roughness'].default_value = rough
    if luminous:
        bs.inputs['Emission Color'].default_value = (*rgb, 1)
        bs.inputs['Emission Strength'].default_value = luminous
    if scan:
        for kind in ('diff','nor_dx','rough'):
            img = bpy.data.images.load(str(src/(scan+'_'+kind+'_1k.png')),check_existing=True)
            image = nodes.new('ShaderNodeTexImage'); image.image = img
            if kind=='diff':
                tint = nodes.new('ShaderNodeMixRGB'); tint.blend_type='MULTIPLY'; tint.inputs[0].default_value=1.
                tint.inputs[2].default_value = (*rgb,1)
                links.new(image.outputs['Color'],tint.inputs[1]);links.new(tint.outputs[0],bs.inputs['Base Color'])
            if kind=='nor_dx':
                img.colorspace_settings.name='Non-Color'
                if not img.get('gl_normal'):
                    import numpy as np
                    a=np.empty(len(img.pixels),dtype='f');img.pixels.foreach_get(a);a[1::4]=1.-a[1::4];img.pixels.foreach_set(a);img.update();img['gl_normal']=True
                normal = nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=.59
                links.new(image.outputs['Color'],normal.inputs['Color']);links.new(normal.outputs['Normal'],bs.inputs['Normal'])
            if kind=='rough':
                img.colorspace_settings.name='Non-Color';links.new(image.outputs['Color'],bs.inputs['Roughness'])
    m['tile']=tile
    return m

concrete = finish('Pitted cast concrete',(.94,.93,.90),scan='concrete_wall_009',tile=3.4)
oxide = finish('Galvanised oxide',(1.,.99,.94),.44,scan='worn_corrugated_iron',tile=2.66)
steel = finish('Treadplate',(.76,.79,.79),.58,scan='metal_plate_02',tile=1.9)
cobalt = finish('Blue slate',(.31,.37,.39),.54)
frame = finish('Cold zinc',(.57,.60,.59),.74,.34)
orange = finish('Faded international orange',(.79,.33,.16),.23)
cream = finish('Chalk enamel',(.77,.78,.74),.16,.45)
white = finish('Ceramic',(.85,.85,.81),.16,.36)
bitumen = finish('Pitch',(.11,.117,.12),.08,.89)
stripes = finish('Safety ochre',(.93,.70,.22),.31,.52)
screen = finish('Solar glass',(.094,.16,.19),.47,.18)
lamp = finish('Sodium',(.98,.54,.21),luminous=4.0)
red = finish('Clearance light',(.99,.15,.045),luminous=3.8)
rubber = finish('Vulcanised rubber', (.135,.139,.136),.03,.71)
trim = finish('Glazing rubber',(.078,.089,.096),.17,.41)
gasket = finish('Painted seal',(.37,.37,.34),.09,.74)
freight = finish('Faded marine blue',(.22,.32,.34),.23,.77)
frost = finish('Backed window',(.257,.346,.359),.54,.29)
ochre = finish('Cargo amber',(.92,.47,.12),.13,.57)

# Build independently lit batches. Mesh-space box UVs preserve the scale of
# the scan through the rolled edges and across modules of different widths.
batches={}
def shape(mat,center,dim,form='box',rot=None,bevel=0.,sides=16):
    bm=batches.setdefault(mat,bmesh.new()) if mat not in batches else batches[mat]
    if form=='box': vs=bmesh.ops.create_cube(bm,size=1.)['verts']
    elif form=='sphere':vs=bmesh.ops.create_uvsphere(bm,u_segments=32,v_segments=16,radius=.5)['verts']
    else:vs=bmesh.ops.create_cone(bm,cap_ends=True,cap_tris=False,segments=sides,radius1=.5,radius2=.5 if form=='pipe' else form*.5,depth=1.)['verts']
    r=Matrix.Identity(3) if rot is None else rot
    for v in vs:
        v.co=Vector(center)+r@Vector((v.co.x*dim[0],v.co.y*dim[1],v.co.z*dim[2]))
    if bevel:
        edges = list({e for v in vs for e in v.link_edges})
        bmesh.ops.bevel(bm,geom=edges,offset=min(bevel,min(dim)*.215),segments=2,affect='EDGES',clamp_overlap=True)
    if form=='sphere':
        for f in {f for v in vs for f in v.link_faces}: f.smooth=True

def stem(mat,a,b,d,n=8):
    v=Vector(b)-Vector(a)
    shape(mat,(Vector(a)+Vector(b))*.5,(d,d,v.length),'pipe',v.to_track_quat('Z','Y').to_matrix(),sides=n)

def ladder(x,y,z,height):
    for dx in (-.29,.29):stem(frame,(x+dx,y,z),(x+dx,y,z+height),.048)
    for i in range(int(height/.3)):stem(frame,(x-.28,y,z+i*.3),(x+.28,y,z+i*.3),.032)

def block_mark(label, xyz, height, tone, up=False):
    # Die-cut labels on the sides of constructed scenery and cargo.
    face = bpy.data.curves.new('Stencils', 'FONT')
    face.body=label; face.size=height; face.align_x='CENTER'; face.align_y='CENTER'
    face.resolution_u=3
    obj=bpy.data.objects.new('Numbering',face)
    bpy.context.scene.collection.objects.link(obj)
    face.materials.append(tone)
    obj.location=xyz
    if not up:obj.rotation_euler=(pi/2,0,pi)
    dg=bpy.context.evaluated_depsgraph_get()
    mesh=bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    matrix=obj.matrix_world.copy()
    mesh.transform(matrix)
    if tone not in batches:batches[tone]=bmesh.new()
    batches[tone].from_mesh(mesh)
    bpy.data.meshes.remove(mesh)
    bpy.data.objects.remove(obj,do_unlink=True)

def grime():
    # A short object-space hemisphere integral. Creases at junctions darken
    # even when the small parts are outside the screen contact-shadow radius.
    source=bmesh.new()
    for bm in batches.values():
        mesh=bpy.data.meshes.new('Survey')
        bm.to_mesh(mesh); source.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
    tree=BVHTree.FromBMesh(source)
    source.free()
    rays=[]
    for i in range(9):
        a=i*2.39996
        z=(i+.65)/9.3
        d=(1-z*z)**.5
        rays.append(Vector((d*cos(a),d*sin(a),z)))
    return tree,rays

def tint(mesh,tree,rays,name):
    attr=mesh.color_attributes.new(name='Weather',type='BYTE_COLOR',domain='POINT')
    mesh.color_attributes.active_color=attr
    for v in mesh.vertices:
        p=v.co
        n=v.normal
        if n.length_squared < .01:n=Vector((0,0,1))
        basis=n.to_track_quat('Z','Y')
        start=p+n*.018
        loss=0.
        for ray in rays:
            hit=tree.ray_cast(start,basis@ray,.78)[3]
            if hit is not None:loss+=1.-hit/.78
        wear=.025*sin(p.x*3.1+sin(7.*p.y))+.024*cos(p.y*10.+p.z*.51)
        dirt=max(0.,min(1.,1.-p.z/1.27)) if name!='orbiter' else 0.
        value=min(1.,max(.27,.948+wear-.18*dirt-.051*loss-.12*max(0.,-n.z)))
        # Track the longitudinal shadow beneath the fairing seam, dirt
        # along the lower return and variation between the white panels.
        if name=='orbiter':
            angle=atan2(p.x,p.y)
            smear=.54+.17*sin(angle*47.)+.113*sin(angle*71.+p.z*.47)+.12*cos(angle*19.)
            dirt=(.46+.41*smear)*max(0.,1.-(p.z-.35)/5.46)**2
            value*=1.-dirt*.69
        attr.data[v.index].color=(value,value*(1.-.04*dirt),value*(1.-.13*dirt),1.)

def save(name):
    if selected and name not in selected:
        for bm in batches.values(): bm.free()
        batches.clear()
        return
    tree,rays=grime()
    for mat,bm in batches.items():
        bmesh.ops.triangulate(bm,faces=list(bm.faces),quad_method='BEAUTY',ngon_method='BEAUTY')
        bm.normal_update()
        uv=bm.loops.layers.uv.new()
        for face in bm.faces:
            direction = max(range(3),key=lambda i:abs(face.normal[i]))
            a,b = ((1,2),(0,2),(0,1))[direction]
            for loop in face.loops:
                p = loop.vert.co;loop[uv].uv = (p[a]/mat['tile'],p[b]/mat['tile'])
        mesh = bpy.data.meshes.new(mat.name);bm.to_mesh(mesh);bm.free()
        tint(mesh,tree,rays,name)
        obj = bpy.data.objects.new(mat.name,mesh);bpy.context.scene.collection.objects.link(obj);mesh.materials.append(mat)
    print(f'{name}: {len(batches)} finishes, {sum(len(o.data.polygons) for o in bpy.context.scene.objects):,} triangles',flush=True)
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',export_yup=True,export_cameras=False,export_lights=False,export_materials='EXPORT',export_tangents=True,export_vertex_color='ACTIVE',export_animations=False)
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    batches.clear()

def foundation(w,h):
    shape(concrete,(0,0,-.63),(w,h,1.5),bevel=.079)
    for k in (-.32,0.,.32):shape(bitumen,(k*w,0,.124),(.018,h,.009))
    for d in (-1,1):
        for i in range(9):shape(stripes,((i-4)*w/9,d*(h/2-.20),.127),(w*.047,.097,.012))
    for sign in [-1,1]:
        y=sign*(h*.5-.52)
        for x in [-.34*w,.34*w]:
            shape(bitumen,(x,y,.127),(.89,.37,.009))
            for j in range(15):shape(gasket,(x-.407+j*.058,y,.137),(.017,.349,.013))

def shipping_box(x,y,z,w,d,h,color,code):
    shape(color,(x,y,z+h*.5),(w,d,h),bevel=.034)
    for sign in (-1,1):
        front=y+sign*(d/2+.013)
        for ex in (-1,1):
            shape(frame,(x+ex*w*.44,front,z+h*.5),(.044,.026,h*.98))
        for hz in (.09,h-.09):
            shape(gasket,(x,front,z+hz),(w*.96,.033,.029))
        for k in range(7):
            shape(color,(x+sign*(w*.5+.008),y+(k-3)*d*.13,z+.5*h),(.036,d*.054,.86*h))
    shape(cream,(x-.16*w,y+d*.5+.026,z+h*.68),(w*.4,.018,h*.21))
    block_mark(code,(x-.16*w,y+d*.5+.037,z+h*.68),min(h*.175,w*.104),bitumen)

def cage(x,y,z):
    for k in range(8):
        a=k*pi/8.
        b=(k+1)*pi/8.
        stem(frame,(x+cos(a)*.43,y-sin(a)*.55,z),(x+cos(b)*.43,y-sin(b)*.55,z),.022)


silver=finish('Rolled alloy',(.655,.677,.68),.73,.31)
airframe=finish('Pearl finish',(.936,.941,.929),.21,.326)
enamel=finish('Insulated jacket',(.879,.881,.862),.12,.412)
coal=finish('Carbon fairing',(.103,.107,.129),.16,.43)
scuff=finish('Edge seal',(.189,.194,.22),.25,.36)
chrome=finish('Polished annulus',(.719,.747,.753),.92,.21)
ink=finish('Transfer blue',(.075,.197,.279),.25,.38)
teal=finish('Sea glass',(.096,.586,.607),.22,.461)
cyan=finish('Dock light',(.57,.77,.87),luminous=6.51)
flood=finish('Arc lamp',(.94,.979,1.),luminous=12.13)


def lathe(mat,rings,amount=96,center=(0.,0.),cap=True):
    """Smooth revolved skin. Rings run from bottom to top."""
    if mat not in batches: batches[mat]=bmesh.new()
    bm=batches[mat]
    prior=None
    for z,r in rings:
        row=[bm.verts.new((center[0]+r*cos(i*2*pi/amount),
                           center[1]+r*sin(i*2*pi/amount),z)) for i in range(amount)]
        if prior:
            for i in range(amount):
                f=bm.faces.new((prior[i-1],prior[i],row[i],row[i-1]))
                f.smooth=True
        elif cap:
            bm.faces.new(row[::-1])
        prior=row
    if cap: bm.faces.new(prior)


def tube(mat,x,y,z0,z1,r,n=32):
    lathe(mat,[(z0,r),(z1,r)],n,(x,y))


def wrap(label,theta,z,r,height,mat):
    """Bend the actual outlines of the printed characters over the skin."""
    face=bpy.data.curves.new('Transfers','FONT')
    face.size=height
    face.body=label
    face.align_x=face.align_y='CENTER'
    face.resolution_u=4
    obj=bpy.data.objects.new('Transfer',face)
    bpy.context.scene.collection.objects.link(obj)
    dg=bpy.context.evaluated_depsgraph_get()
    mesh=bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)
    bpy.data.objects.remove(obj,do_unlink=True)
    edges=[e for e in bm.edges if e.calc_length()>.092]
    bmesh.ops.subdivide_edges(bm,edges=edges,cuts=4,use_grid_fill=True)
    for v in bm.verts:
        x,y,_=v.co
        a=theta+x/r
        v.co=(r*cos(a),r*sin(a),y+z)
    tmp=bpy.data.meshes.new('Outline')
    bm.to_mesh(tmp)
    bm.free()
    if mat not in batches: batches[mat]=bmesh.new()
    batches[mat].from_mesh(tmp)
    bpy.data.meshes.remove(tmp)


def radial_box(mat,angle,d,u,z,size,bevel=.0):
    spin=Matrix.Rotation(angle,3,'Z')
    shape(mat,spin@Vector((d,u,z)),size,rot=spin,bevel=bevel)


def panel(mat,angle,profile):
    """Faceted fairing over a cylinder, width and depth vary with height."""
    if mat not in batches: batches[mat]=bmesh.new()
    bm=batches[mat]
    spin=Matrix.Rotation(angle,3,'Z')
    last=None
    for z,w,d,r in profile:
        cross=[(r,-w),(r+d*.75,-w*.77),(r+d,-w*.36),(r+d,w*.36),(r+d*.75,w*.77),(r,w)]
        row=[bm.verts.new(spin@Vector((x,y,z))) for x,y in cross]
        if last:
            for k in range(len(row)):
                bm.faces.new((last[k-1],last[k],row[k],row[k-1]))
        else: bm.faces.new(row[::-1])
        last=row
    bm.faces.new(last)


def launcher():
    # Multiple finishes meet at narrow joints. The folds break the
    # silhouette in side light and throw moving shadows across the skin.
    lathe(coal,[(.38,.741),(.48,.859),(.71,.888),(1.14,.877)])
    lathe(enamel,[(1.12,.878),(1.19,.876),(18.63,.876),(18.73,.872)])
    lathe(coal,[(18.715,.88),(18.82,.891),(21.41,.891),(21.51,.874)])
    lathe(airframe,[(21.485,.876),(25.941,.876),(26.,.858)])
    for z in (1.19,1.45,2.162,3.984,5.68,8.72,11.817,14.915,18.518,21.674,23.88,25.66):
        tube(white,0,0,z-.013,z+.013,.881,96)
        tube(gasket,0,0,z+.013,z+.019,.88,96)
    for z in (.51,.82,1.13,18.79,19.,21.39,21.5,25.917):
        tube(scuff if z<21.5 else silver,0.,0.,z-.026,z+.029,.896,96)
    # Satellite fairing. Taper the lower skirt. Small rings and
    # flush access covers run along the split line.
    lathe(airframe,[(25.95,.882),(26.07,.889),(26.71,1.203),(26.78,1.218),
        (29.643,1.218),(29.964,1.215),(30.314,1.197),(30.641,1.156),
        (30.99,1.075),(31.364,.941),(31.715,.762),(32.011,.555),
        (32.2,.391),(32.315,.256),(32.38,.143),(32.397,.057),(32.401,.004)])
    for z,r,d in [(26.031,.905,.092),(26.812,1.225,.044),(27.087,1.224,.024),(29.731,1.224,.012)]:
        tube(white if z>26.1 else silver,0.,0.,z-d*.5,z+d*.5,r,96)
    for i in range(9):
        a=i*pi/4
        x,y=(.55*cos(a),.55*sin(a)) if i<8 else (0.,0.)
        lathe(bitumen,[(.0,.184),(.046,.18),(.225,.143),(.345,.094),(.421,.114)],24,(x,y),False)
        tube(orange,x,y,.0,.016,.188,24)
        for z,r in ((.109,.172),(.209,.152),(.325,.113)):
            tube(gasket,x,y,z,z+.012,r,24)
    for k in range(2):
        a=k*pi
        radial_box(white,a,1.218,.0,28.35,(.041,.092,3.17))
        for i in range(19): radial_box(gasket,a,1.241,.0,26.923+i*.157,(.012,.012,.019))
        # External cable housings run the length of the first stage.
        for z,length in ((10.1,16.86),(23.211,3.16)):
            radial_box(silver,a,.881,.0,z,(.095,.144,length),.019)
            radial_box(enamel,a,.93,.0,z,(.039,.11,length-.07),.012)
            for j in range(int(length/.827)):
                radial_box(cream,a,.93,.0,z-length*.5+.365+j*.827,(.065,.178,.064))
        az=a+pi*.5
        for i,c in enumerate('RAINSHADOW'):
            wrap(c,az,16.786-i*.708,.886,.704,ink)
        wrap('RS   •   09',az,8.094,.885,.224,coal)
        wrap('MERIDIAN',az,27.671,1.227,.269,ink)
        wrap('COASTAL SURVEY',az,27.348,1.224,.094,ink)
        for i in range(2):
            for edge in (-1,1):
                for j in range(10):
                    u=j*.046
                    t=az+edge*(u+.010)/1.229
                    value=28.86-u*.77-i*.295
                    radial_box(teal if i else ink,t,1.229,0.,value,(.017,.052,.138))
        for z in (5.422,9.211,17.899,22.24,25.18):
            for sign in (-1,1):
                for r,d in ((.887,.114),(.899,.086)):
                    t=az+sign*.34
                    stem(gasket if d>.1 else silver,((r-.012)*cos(t),(r-.012)*sin(t),z),
                         (r*cos(t),r*sin(t),z),d,14)
    for k in range(4):
        a=pi*.25+k*pi/2
        panel(coal,a,[(.624,.329,.127,.807),(.803,.398,.24,.785),
            (1.776,.363,.246,.792),(3.627,.281,.183,.858),(6.191,.092,.119,.872),
            (6.69,.039,.032,.872)])
        panel(scuff,a,[(1.051,.148,.043,1.024),(1.72,.121,.026,1.037),
                        (4.06,.083,.026,1.027),(6.275,.015,.038,.97)])
        for sign in (-1,1):
            mat=Matrix.Rotation(a,3,'Z')
            stem(silver,mat@Vector((.964,.314*sign,.913)),mat@Vector((.958,.16*sign,4.917)),.034)
            radial_box(scuff,a,1.008,.279*sign,.811,(.109,.112,.302),.038)
        # Folded lattice panels and their dark hinge sockets.
        radial_box(coal,a,.91,0.,18.749,(.197,.368,.414),.059)
        radial_box(frame,a,1.037,.0,18.69,(.153,.739,.232),.035)
        for sign in (-1,1):
            radial_box(scuff,a,1.028,sign*.432,17.989,(.204,.092,1.17),.019)
            radial_box(scuff,a,1.028,.0,17.989+sign*.579,(.204,.937,.083),.011)
        for j in range(5): radial_box(gasket,a,1.044,(j-2)*.136,17.989,(.16,.02,1.1))
        for j in range(7): radial_box(gasket,a,1.044,.0,17.989+(j-3)*.139,(.157,.839,.019))
        for section in range(8):
            t=section*pi/16+a
            radial_box(chrome,t,.897,.0,19.097,(.023,.047,.063))
            radial_box(cream,t,.881,.0,22.113,(.041,.068,.249))
            radial_box(silver,t,.91,.0,.838,(.039,.084,.103))
    save('orbiter')


if not selected or 'orbiter' in selected: launcher()

def service_rail(a,b,height=.73,tone=stripes):
    a=Vector(a)
    b=Vector(b)
    up=Vector((0,0,height))
    steps=max(1,int((a-b).length/.94))
    for j in range(steps+1):
        p=a.lerp(b,j/steps)
        stem(tone,p,p+up,.034,6)
    for h in (.51,1.):
        stem(tone,a+up*h,b+up*h,.034,6)


def mast(x,y,height):
    # Lightning towers. Six tapering bays and a white upper rod.
    def station(side,k):
        r=.596-.334*k/6.
        a=side*2*pi/3.+.137
        return (x+r*cos(a),y+r*sin(a),.18+height*.663*k/6.)
    for side in range(3):
        stem(silver,station(side,0),station(side,6),.092)
        for j in range(6):
            a,b=station(side,j),station(side+1,j)
            c,d=station(side,j+1),station(side+1,j+1)
            stem(frame,a,b,.05,6)
            stem(gasket,a,d,.043,5)
            stem(gasket,b,c,.043,5)
    z=.125+height*.664
    tube(bitumen,x,y,z,z+.162,.481,16)
    tube(white,x,y,z+.161,height,.133,16)
    tube(chrome,x,y,height,height+.84,.044,12)
    tube(red,x,y,height-.05,height+.14,.169,12)
    for j in range(7):
        tube(scuff,x,y,z+.358+j*height*.036,z+.419+j*height*.036,.139,16)
    shape(concrete,(x,y,.326),(1.52,1.52,.431),bevel=.051)


def beacon(x,y,z,angle):
    tube(frame,x,y,.133,z,.066,12)
    shape(cobalt,(x,y,.4),(.28,.32,.627))
    arm=Vector((cos(angle),sin(angle),0))
    base=Vector((x,y,z))
    stem(gasket,base-arm*.47,base+arm*.47,.067)
    for i in (-1,0,1):
        center=base+arm*i*.32
        r=Matrix.Rotation(angle,3,'Z')@Matrix.Rotation(.87,3,'X')
        shape(scuff,center,(.302,.306,.151),rot=r)
        shape(flood,center+r@Vector((0.,0.,-.081)),(.253,.277,.029),rot=r)


def gantry():
    # Hinged service spine. Its own origin is the heel on the pad.
    for x in (-.653,.646):
        for sign in (-1.,1.):
            y=sign*.827
            stem(cream,(x,y,-.05),(x,y,25.082),.173,12)
            for i in range(12):
                z=i*2.083
                if x>0: stem(silver,(x,y,z),(-x,y,z),.092,8)
                stem(frame,(x,y,z),(-x,y,z+2.082),.073,7)
                stem(frame,(x,y,z),(x,-y,z+2.082),.082,7)
                if sign<.0: stem(cream,(x,y,z),(x,-y,z),.119)
                shape(white,(x,y,z),(.232,.227,.327))
    for x,y,d in ((-.36,-.43,.137),(.196,-.514,.144),(.473,-.526,.117),
                  (.34,.47,.266),(-.147,.438,.182),(.097,.454,.097)):
        stem(white if x>.0 else silver,(x,y,.051),(x,y,24.996),d,12)
        for i in range(8):
            z=1.33+i*3.14
            stem(gasket,(x,y,z),(x,y,z+.082),d*1.33,12)
    for k in (0,3,6,9,12):
        z=k*2.083
        shape(gasket,(.061,.0,z+.075),(1.715,2.15,.118),bevel=.016)
        shape(cream,(.66,.0,z+.179),(.117,2.205,.139))
        for s in (-1,1):
            shape(silver,(.059,1.054*s,z+.117),(1.733,.06,.163))
            if k:
                service_rail((-.728,1.033*s,z+.195),(.828,1.033*s,z+.195),.656,cream)
            shape(cyan,(.545,s*.792,z+.069),(.37,.104,.101))
        if k: service_rail((.866,-1.013,z+.122),(.866,1.013,z+.122),.71,cream)
    # Short interfaces clear the fairing when the whole frame leans.
    for k,z in enumerate((1.27,7.063,15.516,20.536,24.734)):
        for s in (-1,1):
            y=s*.601
            stem(white,(-.636,y,z-.712),(-1.502,y*.67,z-.044),.068)
            stem(cream,(-.631,y,z),(-1.438,y*.579,z),.102)
            stem(gasket,(-1.438,y*.579,z),(-1.543,y*.535,z),.132)
            for r in range(2):
                y=s*(.393-.17*r)
                stem(silver,(-.33,y,z+.35),(-1.132,y,z+.322),.057)
                stem(silver,(-1.132,y,z+.322),(-1.335,y,z+.118),.057)
        shape(coal,(-1.372,0,z),(.38,.71,.239),bevel=.066)
        shape(ochre,(-1.532,0,z+.082),(.08,.519,.064))
    ladder(.168,-.962,.064,24.922)
    for i in range(4):
        x=-.533+i*.354
        stem(frame,(x,.0,25.016),(x,.0,25.524),.065)
        shape(red if i%3==0 else flood,(x,.0,25.592),(.126,.141,.162))
    for s in (-1.,1.):
        stem(scuff,(-.235,s*.83,0),(-.235,s*1.19,0),.291,16)
    save('umbilical')


def platform():
    foundation(15.7,14.4)
    # Flat blackened pad, open shadow beneath the steel launch stand.
    tube(gasket,0.,0.,.139,.178,3.239,64)
    tube(coal,0.,0.,.189,.231,2.309,64)
    tube(trim,0.,0.,.218,.96,1.275,48)
    for i in range(18):
        a=i*pi/9.
        radial_box(steel,a,1.7,0.,.868,(1.31,.66,.249))
        radial_box(scuff,a,1.053,0.,.953,(.147,.389,.205))
        radial_box(white if i%3 else orange,a,2.398,.0,.839,(.11,.764,.255))
        radial_box(frame,a,2.093,.0,.417,(.245,.199,.511))
        if i%2==0:
            radial_box(gasket,a,1.436,.0,1.299,(.444,.397,.623),.059)
            radial_box(silver,a,1.206,.0,1.653,(.767,.278,.24),.033)
            radial_box(ochre,a,1.508,.0,1.665,(.193,.296,.118))
    for side in (-1.,1.):
        shape(steel,(2.45,side*.92,.808),(1.277,.336,1.198),bevel=.056)
        stem(frame,(2.45,side*.372,1.127),(2.45,side*1.174,1.127),.222,16)
        for j in range(3):
            z=.59+j*.219
            y=side*(1.541+j*.323)
            stem(silver,(1.993,y,z),(6.374,y,z),.113+(.047*j),12)
            for k in range(4): stem(scuff,(3.34+k*.826,y,z),(3.399+k*.826,y,z),.17+j*.063,12)
        shape(gasket,(4.342,side*2.255,.411),(4.84,.164,.529))
    # The static side of the hydraulic pivots stays on the ground.
    for y in (-.624,.624):
        stem(scuff,(2.811,y,.774),(5.432,y,1.041),.383,16)
        stem(chrome,(4.352,y,1.012),(5.294,y,1.048),.257,16)
        for x in (3.593,4.908,5.632):
            shape(steel,(x,y,.493),(.372,.524,.714))
    for j,(x,y) in enumerate(((-5.916,.273),(-5.94,2.62),(-5.914,4.901),(-3.531,4.872))):
        height=[3.221,4.189,4.18,3.718][j]
        mat=airframe if j else silver
        tube(concrete,x,y,.12,.336,.982)
        lathe(mat,[(.354,.613),(.397,.754),(.516,.851),(.733,.892),
                   (height-.412,.892),(height-.245,.861),(height-.12,.73),
                   (height-.027,.491),(height,.117)],44,(x,y))
        tube(gasket,x,y,height-.716,height-.588,.899,44)
        tube(silver,x,y,height,height+.421,.107,12)
        tube(orange if j==0 else teal,x,y,1.482,1.651,.897,44)
        for h in (.791,height-.806): tube(silver,x,y,h,h+.048,.909,44)
        stem(cobalt,(x,y,height+.316),(x+1.211,y,height+.316),.111)
        stem(gasket,(x+1.211,y,height+.316),(x+1.211,y,.496),.119)
        stem(silver,(x+1.211,y,.496),(-1.618,y*.36,.496),.115)
    service_rail((-7.552,-1.357,.177),(-7.552,5.956,.177))
    service_rail((-7.468,6.249,.177),(-3.042,6.249,.177))
    # A vent gallery, conduit runs, stairs and the distributor cabinet.
    shape(concrete,(2.976,4.741,.719),(5.843,2.249,1.109),bevel=.065)
    shape(steel,(2.967,4.717,1.338),(6.019,2.53,.147))
    for sign in (-1,1):
        y=4.714+1.19*sign
        service_rail((.037,y,1.421),(5.848,y,1.421))
        stem(silver,(.09,y,.473),(5.95,y,.473),.161,12)
        for i in range(8):
            x=.378+i*.599
            shape(gasket,(x,y,.735),(.376,.157,.467))
            for j in range(4):
                shape(cobalt,(x,y+sign*.084,.539+j*.107),(.39,.155,.035))
    for i in range(8):
        shape(steel,(-1.91+i*.259,4.211,.215+i*.158),(.279,1.077,.109))
    for y in (3.687,4.738):service_rail((-1.91,y,.252),(.12,y,1.448))
    for i in range(4):
        x=.667+i*1.373
        shape(gasket,(x,4.77,1.643),(.929,1.072,.474),bevel=.054)
        tube(cream,x,4.77,1.801,2.401,.398)
        tube(scuff,x,4.77,2.401,2.431,.366)
        for j in range(-3,4):
            shape(frame,(x+j*.098,4.77,2.454),(.021,2*max(.0,.373**2-(j*.098)**2)**.5,.017))
    for i in range(3):
        shipping_box(-5.016+i*1.003,-3.238,.151,.996,1.511,1.068,
                     freight if i!=1 else cream,'D0'+str(3+i))
    shipping_box(4.83,-4.477,.171,2.613,1.107,1.831,gasket,'E   2')
    for x in (-4.56,4.56):
        beacon(x,-5.18,4.545,(1 if x>0 else -1)*.819)
        for k in range(3):
            z=.188+k*.149
            stem(cobalt,(x,-5.,z),(x,-1.931,z),.108)
    block_mark('P A D    /    09',(0,-5.371,.156),.551,cream,True)
    for x in (-2.19,2.19):
        for i in range(6):
            shape(white,(x,-6.904+i*.533,.169),(.103,.31,.014))
    mast(-6.889,-5.974,34.23)
    mast(6.923,5.826,35.123)
    save('platform')


if not selected or 'umbilical' in selected: gantry()
if not selected or 'platform' in selected: platform()

def cargo_bay():
    # The freight vehicle actually fits through the opening. Front is
    # positive Y, so the bay faces down the painted road after export.
    foundation(17.7,17.8)
    shape(bitumen,(0,-1.673,.131),(14.137,12.243,.021))
    for side in (-1.,1.):
        x=side*7.157
        shape(oxide,(x,-.931,4.27),(.207,13.177,8.331),bevel=.039)
        shape(cobalt,(x+side*.065,-.941,.639),(.227,13.14,1.061),bevel=.047)
        shape(oxide,(side*5.038,5.586,4.232),(4.268,.24,8.176))
        shape(trim,(side*2.886,5.643,2.604),(.358,.411,5.021))
        for j in range(6):
            z=1.124+j*.736
            shape(cobalt,(side*3.30,5.858,z),(.558,.081,.634))
            shape(stripes,(side*3.30,5.918,z),(.57,.081,.162),rot=Matrix.Rotation(side*.144,3,'Y'))
        # Fall on the standing-seam roof, gutters and downpipes.
        spin=Matrix.Rotation(side*.141,3,'Y')
        shape(oxide,(side*3.661,-.959,8.836),(7.554,13.887,.25),rot=spin)
        for j in range(21):
            x0=.217+j*.354
            shape(frame,(side*x0,-.974,9.474-.142*x0),(.059,13.95,.062),rot=spin)
        shape(gasket,(side*7.425,-.931,8.302),(.209,13.861,.214))
        for y in (-7.305,5.211):
            stem(frame,(side*7.405,y,.302),(side*7.405,y,8.313),.143)
            stem(silver,(side*7.405,y,.493),(side*7.624,y,.213),.149)
            for z in (.73,3.68,6.617):
                stem(cobalt,(side*7.204,y,z),(side*7.489,y,z),.071)
        # Upper clerestory and actual freestanding interior ribs.
        for j in range(10):
            y=j*1.241-6.55
            shape(trim,(side*7.273,y,6.373),(.063,1.167,1.961))
            shape(screen if rand.random()<.3 else frost,(side*7.317,y,6.382),(.028,1.115,1.811))
            shape(cobalt,(side*7.388,y,5.451),(.31,1.204,.083))
            shape(silver,(side*7.332,y,6.768),(.062,1.15,.064))
            shape(frame,(side*7.333,y,6.335),(.054,.063,1.798))
        for j in range(6):
            y=j*2.539-7.232
            shape(gasket,(side*7.021,y,4.191),(.218,.186,8.327))
            stem(gasket,(side*7.,y,8.195),(0,y,9.09),.173)
            stem(cobalt,(side*7.,y,7.213),(0,y,7.213),.15)
            stem(scuff,(side*7.,y,7.212),(side*4.139,y,8.434),.112)
            shape(cyan,(side*3.526,y,7.08),(1.66,.191,.106))
        # Light channels along both inside walls.
        for i in range(3):
            x=side*(5.88+i*.34)
            stem(cream,(x,-7.1,5.187),(x,4.882,5.187),.112)
        # Personnel entrance, inspection grille, handles and access panel.
        x=side*5.464
        shape(gasket,(x,5.778,1.566),(1.799,.204,2.87))
        shape(freight,(x,5.911,1.524),(1.62,.118,2.761))
        shape(screen,(x,5.978,2.039),(1.288,.064,.691))
        shape(trim,(x,5.973,.393),(1.626,.069,.439))
        stem(frame,(x-.237,6.069,1.231),(x+.321,6.069,1.231),.071)
        shape(cream,(x,5.934,3.271),(1.706,.12,.391))
        block_mark('CREW  0'+str(1 if side>0 else 2),(x,6.008,3.275),.283,ink)
        shape(white,(x,6.195,3.623),(2.384,1.267,.178))
        shape(lamp,(x,6.528,3.519),(1.413,.177,.085))
        for j in (-1,1):
            stem(cobalt,(x+.961*j,5.656,3.997),(x+.961*j,6.724,3.634),.046)
        for j in range(12):
            y=-5.694+j*.229
            shape(cobalt,(side*7.295,y,3.264),(.207,.073,1.245))
        for i in range(10):
            z=2.726+i*.114
            shape(gasket,(side*7.303,-4.464,z),(.208,2.83,.051))
        # Corner beacons, bumper guards, hose racks and service signs.
        shape(cyan,(side*3.06,5.921,5.344),(.621,.346,.144))
        for x in (side*2.827,side*4.268):
            stem(stripes,(x,6.381,.16),(x,6.381,1.39),.173)
            for z in (.573,1.081): stem(bitumen,(x,6.381,z),(x,6.381,z+.163),.18)
        for x in (side*2.464,side*1.219):
            shape(cream,(x,1.318,.151),(.052,12.972,.011))
        for j in range(13):
            shape(stripes,(side*2.074,.113+.61*j,.162),(.452,.178,.012),rot=Matrix.Rotation(side*.714,3,'Z'))
        for k in range(3):
            shipping_box(side*5.141,-4.466+k*2.81,.144,2.49,1.824,1.551,freight if k%2 else orange,'A%d'%k)
        for y in (-5.25,-1.51,2.23):
            z=8.998
            shape(steel,(side*4.344,y,z),(2.144,1.861,.519),bevel=.065)
            shape(cream,(side*4.344,y,9.243),(2.05,1.782,.284),bevel=.032)
            tube(trim,side*4.344,y,9.296,9.527,.688,32)
            for j in range(15):
                dx=(j-7)*.087
                shape(silver,(side*4.344+dx,y,9.541),(.031,2*(.668**2-dx**2)**.5,.032))
        for y in (5.711,-7.453):
            stem(white,(0,y,9.359),(side*7.248,y,8.349),.183)
            for j in range(16):
                extent=j*.448+.217
                height=1.102-extent*.143
                shape(white,(side*extent,y,8.227+height*.5),(.463,.117,height))
    shape(frame,(0,-.945,9.417),(.361,13.936,.159))
    shape(oxide,(0,-7.442,4.231),(14.202,.238,8.202))
    shape(oxide,(0,5.641,6.778),(6.024,.279,3.198))
    shape(white,(0,5.811,6.941),(13.921,.264,2.299),bevel=.061)
    block_mark('R A I N S H A D O W',(0,5.959,7.294),1.135,ink)
    block_mark('O R B I T A L     W O R K S    /    0 4',(0,5.96,6.401),.436,ink)
    shape(freight,(0,5.996,5.469),(5.816,.513,.514),bevel=.017)
    block_mark('B A Y     0 1',(0,6.27,5.496),.327,cream)
    for x in (-1.981,1.981):
        shape(lamp,(x,6.206,5.265),(.978,.162,.124))
    # Two bridge rails with a suspended service beam.
    for x in (-3.39,3.39):
        shape(scuff,(x,-1.134,5.733),(.143,11.67,.289))
    shape(ochre,(0,.0,5.921),(7.264,.86,.332),bevel=.047)
    shape(gasket,(.073,.0,5.614),(1.572,.876,.681),bevel=.062)
    for x in (-7.719,-4.731,4.731,7.719):
        y=-7.749
        shape(freight,(x,y,1.884),(1.218,1.169,3.511))
        for z in (1.181,2.154,3.224): shape(cream,(x,y,z),(1.26,1.217,.082))
    ladder(1.637,-7.767,.128,9.416)
    for k in range(8):cage(1.637,-7.763,2.537+k*.971)
    for j in range(5):
        a=(j+1)*pi/6
        x,y=1.639+.431*cos(a),-7.765-.55*sin(a)
        stem(frame,(x,y,2.524),(x,y,9.48),.031)
    beacon(-7.531,7.488,5.391,-.887)
    beacon(7.531,7.488,5.391,.887)
    # Low roof radio dome offset from the front elevation.
    tube(gasket,-1.68,-4.02,9.01,9.986,1.427,48)
    shape(airframe,(-1.68,-4.02,10.37),(3.638,3.638,3.431),'sphere')
    tube(white,-1.68,-4.02,10.25,10.38,1.827,64)
    for x in (-6.502,6.502):
        stem(silver,(x,.151,8.361),(x,.151,10.411),.062)
        shape(red,(x,.151,10.471),(.153,.153,.174),'sphere')
    save('observatory')


def cargo_panel():
    # Two sliding leaves use the same mesh. The sockets move below
    # the sign and outside the clear width of the transporter.
    shape(ink,(0.,.0,2.441),(2.762,.163,4.89),bevel=.023)
    for j in range(14):
        z=.223+j*.329
        shape(cobalt,(.0,.093,z),(2.693,.11,.189),bevel=.013)
    for x in (-1.296,1.296):
        shape(frame,(x,.191,2.425),(.058,.079,4.816))
    for x in (-.817,.0,.817):
        shape(gasket,(x,.204,3.11),(.789,.063,.662))
        shape(frost,(x,.249,3.11),(.763,.023,.598))
    shape(ochre,(.0,.215,.143),(2.741,.087,.203))
    shape(trim,(.0,.212,.017),(2.781,.093,.076))
    for x in (-1.06,1.06):
        stem(silver,(x,.246,1.234),(x,.246,1.641),.046)
    save('bay-door')


if not selected or 'observatory' in selected: cargo_bay()
if not selected or 'bay-door' in selected: cargo_panel()


def shuttle():
    """Four steerable wheel pairs with a low powered front module.
    Leave the exposed roller bed intact when the container is unloaded.
    """
    shape(cobalt,(0,0,.604),(1.78,6.684,.564),bevel=.071)
    shape(steel,(0,0,.928),(2.864,6.634,.143),bevel=.034)
    shape(ink,(0,.01,.819),(2.657,6.553,.115),bevel=.025)
    for i in (-1,1):
        shape(ochre,(i*1.442,0,.911),(.051,6.391,.146))
        for k in range(13):
            shape(bitumen,(i*1.474,-3.031+k*.496,.912),(.017,.273,.142),
                  rot=Matrix.Rotation(i*.577,3,'X'))
        shape(freight,(i*1.15,0,.512),(.624,1.529,.605),bevel=.067)
        for y in (-.386,.386):
            shape(frame,(i*1.473,y,.527),(.027,.657,.449),bevel=.017)
            for z in (.404,.476,.548,.62):
                shape(ink,(i*1.493,y,z),(.031,.542,.029))
        for j in (-2.42,-1.36,1.36,2.42):
            shape(trim,(i*1.206,j,.961),(.68,.991,.046),bevel=.012)
            for y in (-.37,.37):
                tube(frame,i*1.43,j+y,.987,1.018,.027,6)
        for v in [-1,1]:
            for y in (.837,2.965):
                shape(bitumen,(i*1.212,v*y,.568),(.492,.069,.496))
        shape(trim,(i*.937,-.759,1.032),(.35,4.659,.111))
        shape(ochre,(i*.888,-.761,1.112),(.253,4.654,.067))
    for y in (-2.579,-1.33,-.074,1.04):
        shape(bitumen,(.0,y,1.053),(2.73,.393,.111))
        for k in range(10):
            x=k*.263-1.19
            stem(frame,(x,y-.16,1.119),(x,y+.16,1.119),.136,12)
    for y in (-3.247,3.242):
        front=1 if y>.0 else -1
        shape(cobalt,(0,y,.629),(2.79,.258,.458),bevel=.045)
        shape(ink,(0,y+front*.147,.724),(2.53,.05,.248),bevel=.024)
        shape(ochre,(0,y+front*.175,.439),(2.606,.092,.126),bevel=.018)
        for i in [-1,1]:
            for k in range(3):
                stem((lamp if front>0 else red) if k<2 else ochre,
                     (i*(.862+.157*k),y+front*.17,.731),
                     (i*(.862+.157*k),y+front*.21,.731),.125,12)
            shape(frame,(i*.464,y+front*.164,.521),(.125,.148,.243),bevel=.018)
            shape(trim,(i*.464,y+front*.242,.527),(.081,.031,.137))
    # Split cab, door seals, side glass, steps, headlamps and mirrors.
    shape(white,(0,2.457,1.818),(2.649,1.539,1.773),bevel=.147)
    shape(freight,(0,2.461,1.394),(2.688,1.553,.53),bevel=.068)
    shape(trim,(0,3.238,2.082),(2.46,.084,.851),bevel=.046)
    for i in (-1,1):
        shape(frost,(i*.593,3.284,2.082),(1.117,.055,.752),bevel=.05)
        stem(trim,(i*1.111,3.341,1.696),(i*.618,3.341,2.071),.021)
        stem(trim,(i*.838,3.338,1.939),(i*.432,3.338,2.227),.023)
        shape(ink,(i*1.329,2.46,2.061),(.077,1.257,.836),bevel=.05)
        shape(frost,(i*1.371,2.466,2.061),(.026,1.188,.761),bevel=.04)
        shape(cream,(i*1.388,2.088,2.061),(.021,.051,.757))
        for y in (1.807,3.064):
            shape(trim,(i*1.344,y,1.486),(.023,.018,.318))
            stem(silver,(i*1.455,y-1.202,1.216),(i*1.455,y-1.202,1.767),.029)
        shape(white,(i*1.354,1.982,1.559),(.043,.213,.062),bevel=.014)
        shape(ochre,(i*1.35,2.934,1.349),(.044,.177,.087))
        for z in (2.04,2.462):
            stem(ink,(i*1.306,2.912,z),(i*1.596,2.74,z+.026),.035)
        shape(trim,(i*1.594,2.733,2.266),(.157,.149,.547),bevel=.05)
        shape(frame,(i*1.601,2.645,2.273),(.136,.042,.488),bevel=.02)
        for z in (1.273,1.389,1.505):
            shape(trim,(i*.785,3.253,z),(.875,.052,.066))
        tube(trim,i*1.038,1.922,2.722,2.877,.121)
        tube(ochre,i*1.038,1.922,2.862,3.072,.098)
        shape(lamp,(i*.944,3.258,2.627),(.336,.077,.069))
        for k in range(4):
            shape(white,(i*1.478,2.07+k*.25,1.068),(.105,.177,.045))
    shape(white,(0,2.451,2.744),(2.681,1.589,.195),bevel=.081)
    shape(freight,(0,2.25,2.858),(1.501,.591,.19),bevel=.091)
    for k in range(9):
        shape(trim,(-.616+k*.151,2.23,2.954),(.061,.459,.014))
    block_mark('RS    04',(0,3.277,1.388),.159,cream)
    save('freight')

    stem(bitumen,(-.254,0.,0.),(.254,0.,0.),.884,48)
    for k in [-1,1]:
        stem(rubber,(k*.227,0.,0.),(k*.257,0.,0.),.812,48)
    stem(ink,(.218,0.,0.),(.265,0.,0.),.648,48)
    stem(gasket,(.256,0.,0.),(.277,0.,0.),.544,32)
    stem(ochre,(.261,0.,0.),(.295,0.,0.),.401,32)
    stem(cobalt,(.272,0.,0.),(.314,0.,0.),.212,24)
    for j in range(32):
        a=j*pi/16
        for k in [-1,1]:
            rot=Matrix.Rotation(a,3,'X')@Matrix.Rotation(k*.36,3,'Y')
            shape(rubber,(k*.131,.445*cos(a),.445*sin(a)),(.239,.029,.068),rot=rot)
    for j in range(8):
        a=j*pi/4
        stem(frame,(.287,.158*cos(a),.158*sin(a)),(.316,.158*cos(a),.158*sin(a)),.043,6)
    save('freight-wheel')


def clean_room():
    # Rounded environmental cover along the load axis. The upper half
    # has three different radii and a raised seam between each bay.
    def shell(mat,y,span,radius):
        if mat not in batches:batches[mat]=bmesh.new()
        bm=batches[mat]
        last=None
        for t in [y-span*.5,y+span*.5]:
            ring=[(-radius,.243),(radius,.243)]
            ring.extend([(radius*cos(j*pi/24),1.368+sin(j*pi/24)*radius*.813) for j in range(25)])
            row=[bm.verts.new((x,t,z)) for x,z in ring]
            if last:
                for j in range(len(row)):
                    face=bm.faces.new((last[j-1],row[j-1],row[j],last[j]))
                    face.smooth=j>2
            else: bm.faces.new(row)
            last=row
        bm.faces.new(row[::-1])
    shape(cobalt,(0,0,.094),(2.659,4.356,.191),bevel=.041)
    shape(gasket,(0,0,.205),(2.431,4.128,.153),bevel=.03)
    shell(white,.0,4.191,1.152)
    for y in [-2.092,-.883,.887,2.092]:
        shell(gasket,y,.102,1.182)
        shell(airframe,y,.074,1.197)
    for y in [-1.773,1.773]:
        shell(ochre,y,.08,1.201)
        for i in [-1,1]:
            shape(orange,(i*1.211,y,.191),(.087,.082,.339))
            shape(ink,(i*1.272,y,.316),(.079,.138,.238),bevel=.023)
    for i in [-1,1]:
        shape(freight,(i*1.168,0,.903),(.051,1.297,.741),bevel=.042)
        shape(cream,(i*1.201,0,.906),(.056,.913,.657),bevel=.022)
        for k in range(8):
            shape(cobalt,(i*1.246,-.099,.719+k*.052),(.018,.527,.024))
        for y in [-1.51,-1.01,1.1,1.528]:
            for z in [.363,1.407]:
                shape(frame,(i*1.171,y,z),(.041,.159,.078),bevel=.011)
        for y in [-1.22,-.552,.572,1.21]:
            shape(ochre,(i*1.347,y,.103),(.031,.367,.076))
        for k in range(10):
            shape(ink,(i*1.165,-.607+k*.135,.433),(.027,.057,.057))
    for y in [-2.166,2.166]:
        shape(ink,(0,y,1.029),(1.262,.064,1.307),bevel=.071)
        shape(airframe,(0,y*1.022,1.028),(1.181,.054,1.233),bevel=.058)
        for x in [-.506,.506]:
            shape(cobalt,(x,y*1.04,.995),(.064,.031,.759))
    block_mark('M E R I D I A N',(0,2.25,1.177),.142,ink)
    block_mark('04',(0,2.25,.864),.329,cobalt)
    for x in (-.39,.39):
        stem(frame,(x,-.641,2.309),(x,.641,2.309),.055)
    shape(white,(0,0,2.326),(.863,1.392,.062),bevel=.021)
    block_mark('04',(0,0,2.359),.537,ink,True)
    save('canister')


def receiver():
    # A low transfer dock just outside the circular paving. Retain a
    # visual connection between the ends even at command distance.
    shape(concrete,(.0,.0,-.084),(3.544,5.115,.519),bevel=.041)
    for side in (-1.,1.):
        shape(ink,(side*1.331,0,.657),(.261,4.726,.934))
        for k in range(4):
            shape(freight,(side*1.338,-1.726+k*1.152,.642),(.312,1.102,.748),bevel=.026)
    shape(cobalt,(0.,.0,1.059),(3.32,4.736,.169),bevel=.038)
    for j in [-1.847,-.598,.658,1.772]:
        shape(ochre,(.0,j,1.095),(3.284,.394,.132))
        for k in range(11):
            x=-1.48+k*.294
            stem(frame,(x,j-.149,1.15),(x,j+.149,1.15),.109,12)
    for side in (-1.,1.):
        for x in (-1.542,1.579):
            shape(ochre,(x,side*2.406,.821),(.247,.187,1.295))
            for z in [.641,.916,1.191]:shape(ink,(x,side*2.406,z),(.266,.205,.139))
        shape(cobalt,(-1.578,side*2.319,2.283),(.317,.309,4.178))
        shape(gasket,(-1.578,side*2.319,4.143),(.488,.429,.413),bevel=.03)
        shape(ochre,(-1.581,side*2.321,3.661),(.342,.332,.307))
        shape(red,(-1.583,side*2.32,4.532),(.116,.137,.174),'pipe')
        stem(cobalt,(-1.577,side*2.32,2.703),(-.263,side*2.32,4.131),.14)
        shape(lamp,(.571,side*2.317,3.928),(.718,.159,.099))
        block_mark('04',(-1.58,side*2.307+.184,3.223),.217,cream)
    shape(cobalt,(-.121,0.,4.129),(3.547,5.22,.216),bevel=.043)
    for k in range(21): shape(frame,(-1.809+k*.162,0.,4.277),(.04,5.217,.099))
    shape(ochre,(1.647,.0,4.094),(.113,5.092,.313))
    for k in range(11):
        shape(ink,(1.708,-2.343+k*.464,4.089),(.031,.237,.309),rot=Matrix.Rotation(.451,3,'X'))
    save('receiving')


if not selected or selected.intersection({'freight','freight-wheel'}): shuttle()
if not selected or 'canister' in selected: clean_room()
if not selected or 'receiving' in selected: receiver()
