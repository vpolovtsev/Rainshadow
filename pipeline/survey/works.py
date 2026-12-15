# [FICTIONAL] Building dimensions, staging, foliage and lighting are artistic choices.
"""Run with the local Blender in background / factory-startup. Units: metres."""
from pathlib import Path
from math import pi, sin, cos, atan2, hypot
import bpy, bmesh, mathutils, random
from mathutils.bvhtree import BVHTree
from mathutils import Vector, Matrix

src = Path(__file__).parent
out = src.parents[1]/'assets/survey'
rand = random.Random(7021)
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
        attr.data[v.index].color=(value,value*(1.-.04*dirt),value*(1.-.13*dirt),1.)

def save(name):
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

foundation(13,11)
shape(oxide,(0,-1,2.91),(11.8,7.7,5.43),bevel=.093)
shape(cobalt,(0,-1,.65),(12,8.,.93),bevel=.039)
for i in (-1,1):
    shape(oxide,(i*3.,-1,6.1),(6.19,8.52,.22),rot=Matrix.Rotation(i*.159,3,'Y'))
    for y in (-5,3):
        stem(frame,(i*6.1,y,5.58),(0,y,6.54),.16)
    for j in range(-2,3):
        shape(frame,(j*2.85,i*3.94-1,2.97),(.11,.26,5.61))
    for j in range(7):
        at=j*1.07-4.23
        shape(trim,(i*5.92,at,4.33),(.074,.978,1.49))
        shape(frost if rand.random()<.43 else screen,(i*5.961,at,4.33),(.022,.92,1.38))
        shape(frame,(i*5.984,at,4.54),(.042,.99,.071))
        shape(frame,(i*5.984,at,4.33),(.042,.047,1.42))
        shape(cobalt,(i*5.963,at,3.59),(.231,1.07,.061))
    shape(cobalt,(i*3.,3.02,2.57),(5.04,.21,4.94),bevel=.041)
    for j in range(13):shape(frame,(i*3.,3.14,1.07+j*.294),(4.9,.098,.063))
    shape(screen,(i*3.,3.21,3.47),(4.8,.09,.45))
    for j in range(5):shape(frame,(i*3.+(j-2)*.94,3.26,3.47),(.085,.075,.52))
    shape(lamp,(i*3.,3.32,5.42),(2.9,.23,.098))
    for j in (-1,1):
        x=i*3.+j*2.53
        stem(stripes,(x,3.67,.12),(x,3.67,1.25),.158)
        stem(bitumen,(x,3.67,.71),(x,3.67,.99),.174)
    shape(freight,(i*3.,3.185,4.43),(2.42,.062,.60))
    block_mark('BAY  0'+str(1 if i>0 else 2),(i*3.,3.221,4.43),.43,cream)
    shape(trim,(i*3.,3.156,.31),(4.96,.08,.071))
    for x in (-.81,.81):
        stem(frame,(i*3.+x-.18,3.239,.83),(i*3.+x+.18,3.239,.83),.045)
    for j in range(18):
        shape(frame,(i*(.23+.327*j),-1.,6.704-(.23+.327*j)*.16),(.054,8.54,.054),rot=Matrix.Rotation(i*.159,3,'Y'))
    shape(gasket,(i*6.14,-1.,5.545),(.209,8.59,.143))
    for y in (-4.82,2.81):
        stem(frame,(i*6.12,y,.45),(i*6.12,y,5.57),.113)
        stem(frame,(i*6.12,y,.45),(i*6.35,y,.29),.126)
        for z in (.58,1.93,3.28,4.63):stem(cobalt,(i*5.86,y,z),(i*6.19,y,z),.051)
    for k in range(4):
        shape(gasket,(i*5.981,-3.98+k*.54,1.92),(.14,.47,1.24))
        for hz in range(10):
            shape(frame,(i*6.064,-3.98+k*.54,1.51+hz*.093),(.052,.423,.032))
shape(cobalt,(0,-1.,6.712),(.24,8.64,.08))
shape(trim,(0,3.232,5.64),(4.43,.06,.604))
block_mark('RAINSHADOW   /   CARGO',(0,3.265,5.64),.289,cream)
for j in range(5):cage(4.77,-5.25,2.7+.942*j)
for j in range(5):
    angle=(j+1)*pi/6
    x,y=4.77+cos(angle)*.43,-5.25-sin(angle)*.55
    stem(frame,(x,y,2.7),(x,y,6.47),.025)
shipping_box(-4.69,4.37,.14,1.73,1.10,1.22,orange,'D34')
shipping_box(-3.23,4.57,.14,.95,1.,.74,freight,'12')
shipping_box(-4.77,4.33,1.38,1.42,.97,.53,freight,'UN-8')
shipping_box(5.57,4.53,.14,1.29,1.11,.99,gasket,'04')
for j in range(3):
    stem(gasket,(-5.43+j*.1,3.22,1.06),(-5.43+j*.1,3.22,5.12),.047)
shape(freight,(-5.3,3.33,1.81),(.78,.23,1.32),bevel=.038)
for j in range(8):shape(trim,(-5.30,3.45,1.34+.043*j),(.64,.03,.019))
for x in (-5,-2,2,5):
    shape(frame,(x,-1,6.73-abs(x)*.16),(1.04,1.,.64),'pipe')
    shape(cobalt,(x,-1,7.06-abs(x)*.16),(1.31,1.31,.15),'pipe')
ladder(4.77,-5.25,.29,6.43)
shape(white,(-2.9,-2.3,7.17),(2.16,2.16,1.8),'pipe',sides=32)
shape(cream,(-2.9,-2.3,8.19),(4.1,4.1,3.94),'sphere')
for z in (8.12,8.26):shape(frame,(-2.9,-2.3,z),(4.125,4.125,.04),'pipe',sides=40)
save('observatory')

foundation(11.8,11.8)
shape(steel,(0,0,.35),(6.59,6.59,.4),'pipe',sides=40)
for i in range(16):
    a=2*pi*i/16
    shape(orange if i%2 else cream,(3.322*cos(a),3.322*sin(a),.35),(.16,1.11,.33),rot=Matrix.Rotation(a,3,'Z'))
for k in range(8):
    z=k*2.64+.22
    for x in (2.83,5.14):
        for y in (-3.61,-1.21):
            stem(orange if k%2 else cream,(x,y,z),(x,y,z+2.68),.211)
            stem(frame,(x,y,z),(7.97-x,y,z+2.64),.093)
            stem(frame,(x,y,z),(x,-4.82-y,z+2.64),.093)
    shape(steel,(3.99,-2.41,z+.024),(2.83,2.78,.19))
    for i in (-1,1):
        stem(cream,(4.+1.36*i,-3.79,z+.9),(4.+1.36*i,-1.03,z+.9),.05)
        for j in (-1,1):stem(cream,(4.+1.36*i,-2.41+j*1.38,z),(4.+1.36*i,-2.41+j*1.38,z+.91),.05)
    if k in (3,6):
        shape(steel,(1.74,-1.35,z+.12),(3.95,.74,.35))
        for y in (-1.71,-.99):
            stem(stripes,(-.23,y,z+1.1),(3.58,y,z+1.1),.056)
            for t in range(5):stem(stripes,(-.23+t*.91,y,z+.16),(-.23+t*.91,y,z+1.1),.044)
    shape(lamp,(3.98,-1.13,z+2.34),(.74,.32,.17),'pipe')
shape(steel,(4,-2.4,21.42),(2.78,2.83,.21))
ladder(4.,-.85,.29,21.95)
for x in (3.,5.):
    stem(frame,(x,-3.,21.45),(x,-3.,24.),.07)
    shape(red,(x,-3.,24.),(.17,.17,.2),'sphere')
for y in (-3,-1,1,3):
    shape(cream,(-4.48,y,1.16),(1.27,1.29,1.99),'pipe',bevel=.04)
    stem(cobalt,(-4.48,y,2.08),(-4.48,y,2.42),.22)
    shape(orange,(-4.48,y,1.56),(1.29,1.31,.19),'pipe')
    for sign in (-1,1):
        stem(steel,(-4.48,y,1.11+sign*.66),(-4.48,y,1.20+sign*.66),1.294,28)
for k in range(14):
    a=2*pi*k/14.
    shape(gasket,(3.66*cos(a),3.66*sin(a),.155),(.41,.236,.05),rot=Matrix.Rotation(a,3,'Z'))
    shape(ochre,(3.66*cos(a),3.66*sin(a),.185),(.30,.189,.022),rot=Matrix.Rotation(a,3,'Z'))
for y in (-2.61,-2.28,-1.97):
    stem(cobalt,(4.12,y,.52),(4.12,y,21.76),.12)
shipping_box(4.51,3.94,.15,1.71,2.72,1.51,orange,'072')
shipping_box(3.03,4.27,.15,.83,1.67,1.24,freight,'32')
block_mark('R S    /    0 1',(0,4.51,.136),.74,gasket,True)
for i in range(19):
    shape(cream,(i*.49-4.41,5.18,.137),(.329,.204,.018),rot=Matrix.Rotation(-.43,3,'Z'))
save('platform')

shape(white,(0,0,6.),(2.,2.,11.96),'pipe',sides=48)
for i in (1.1,1.5,5.7,6.,9.44,10.15,11.8):
    shape(orange if i<2. else cobalt,(0,0,i),(2.035,2.035,.2 if i<11 else .52),'pipe',sides=48)
shape(cream,(0,0,12.4),(2.02,2.02,.92),1.19,sides=48)
shape(white,(0,0,14.),(2.42,2.42,2.3),'pipe',sides=48)
shape(cream,(0,0,15.1),(2.42,2.42,4.87),'sphere')
for i in range(5):
    a=i*2*pi/5
    stem(frame,(cos(a),sin(a),.18),(cos(a),sin(a),8.54),.064)
for i in range(16):
    a=2*pi*i/16
    shape(orange if i%4==0 else cobalt,(1.003*cos(a),1.003*sin(a),9.79),(.026,.203,.49),rot=Matrix.Rotation(a,3,'Z'))
for j,glyph in enumerate('ORBIT'):
    block_mark(glyph,(0,1.005,8.84-.53*j),.60,freight)
save('orbiter')

# Electric transporter, four axles. Wheel hubs are animated about local X.
shape(cobalt,(0,0,.75),(2.76,6.3,.57),bevel=.06)
shape(steel,(0,0,1.07),(2.88,6.42,.16),bevel=.04)
for i in (-1,1):
    shape(orange,(i*1.34,0,.61),(.29,1.52,.69),bevel=.04)
    shape(red,(i*1.21,-3.14,.82),(.31,.17,.16))
    shape(lamp,(i*1.21,3.14,.82),(.31,.17,.16))
    for n in range(12):shape(stripes,(i*1.45,n*.51-2.8,1.07),(.026,.28,.12))
shape(cream,(0,0,2.05),(2.05,4.7,1.76),bevel=.19)
for i in range(5):shape(orange,(0,-2.+i,2.06),(2.11,.105,1.803),bevel=.022)
shape(screen,(0,2.37,2.13),(1.73,.08,.56),bevel=.018)
shape(steel,(0,2.71,1.34),(2.03,.64,.42))
shape(trim,(0,2.421,2.128),(1.78,.033,.54))
shape(frost,(0,2.445,2.15),(1.68,.03,.47))
for x in (-.032,.032):shape(gasket,(x,2.461,2.15),(.052,.029,.49))
for sign in (-1,1):
    for y in (-2.42,-1.36,1.36,2.42):
        shape(gasket,(sign*1.18,y,.963),(.68,.969,.045),bevel=.012)
    for y in (-1.26,-.55,.12,.87,1.40):
        shape(trim,(sign*1.04,y,2.),(.07,.42,1.18),bevel=.032)
        shape(gasket,(sign*1.075,y,2.),(.058,.394,1.126),bevel=.043)
        for z in range(8):shape(cobalt,(sign*1.108,y,2.18+.041*z),(.019,.35,.02))
    shape(ochre,(sign*1.05,1.71,3.05),(.131,.131,.24),'pipe')
    stem(trim,(sign*.82,2.5,2.),(sign*.48,2.5,2.34),.021)
    stem(gasket,(sign*.91,2.21,2.2),(sign*1.37,2.02,2.3),.051)
    shape(trim,(sign*1.35,2.02,2.31),(.112,.174,.311),bevel=.04)
    shape(frame,(sign*1.39,1.97,2.34),(.061,.142,.28),bevel=.04)
    for y in (-2.42,2.42):shape(ochre,(sign*1.444,y,.97),(.039,.24,.08))
shape(freight,(0,0,2.971),(1.9,2.81,.129),bevel=.056)
block_mark('04',(0,0,3.043),1.31,cream,True)
block_mark('RS  04',(0,2.395,2.68),.261,freight)
save('freight')

stem(bitumen,(-.31,0.,0.),(.31,0.,0.),.91,32)
stem(frame,(.18,0.,0.),(.35,0.,0.),.57,24)
stem(orange,(.19,0.,0.),(.36,0.,0.),.32,16)
for j in range(24):
    a=j*pi/12
    shape(rubber,(.03,.452*cos(a),.452*sin(a)),(.538,.022,.089),rot=Matrix.Rotation(a,3,'X'))
for j in range(8):
    a=j*pi/4
    stem(gasket,(.345,.209*cos(a),.209*sin(a)),(.379,.209*cos(a),.209*sin(a)),.058,6)
save('freight-wheel')
