"""Headless Cycles studio. Production UI and offline pose checks. Never substitute for a game replay."""
# [FICTIONAL] Offline previews show staged poses and lighting.
import bpy
from mathutils import Vector
from math import radians
from pathlib import Path
import json, sys, time
import numpy as np
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'pipeline/cards'))
from finish import surface
WORK=ROOT/'.work/cards'
DEST=WORK/'stills'
DEST.mkdir(exist_ok=True)
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
command='--command' in args
if command:
    args.remove('--command')
    WORK=WORK/'command'
    DEST=WORK/'stills'
    DEST.mkdir(exist_ok=True)
detail='--detail' in args
if detail: args.remove('--detail')
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.device='CPU'
scene.cycles.samples=14
scene.cycles.use_denoising=True
scene.cycles.max_bounces=3
scene.cycles.use_adaptive_sampling=True
scene.cycles.adaptive_threshold=.08
scene.render.resolution_x=400
scene.render.resolution_y=250
scene.render.resolution_percentage=300 if detail else 100
if args and args[0].startswith(('jobs/2-f','walk/reader-','decay/1-f')):
    scene.render.resolution_percentage=256
    scene.cycles.samples=12
scene.render.image_settings.file_format='PNG'
scene.render.image_settings.color_mode='RGB'
scene.render.film_transparent=command
if command:
    # An unassociated silhouette can sit in a small group tab and in
    # a large identity plate with different lights behind each subject.
    scene.render.image_settings.color_mode='RGBA'
    scene.render.resolution_percentage=160
    scene.cycles.samples=25
    scene.cycles.adaptive_threshold=.048
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
scene.view_settings.exposure=.23 if command else .33
scene.world.use_nodes=True
scene.world.node_tree.nodes['Background'].inputs['Color'].default_value=(.36,.428,.517,1.)
scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value=.47
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)


def link(name,data):
    node=bpy.data.objects.new(name,data)
    scene.collection.objects.link(node)
    return node


def aim(node,target=(0,0,0)):
    node.rotation_euler=(Vector(target)-node.location).to_track_quat('-Z','Y').to_euler()


def lamp(name,pos,watts,tint,radius):
    data=bpy.data.lights.new(name,'AREA')
    data.shape='DISK'
    data.energy=watts
    data.color=tint
    data.size=radius
    light=link(name,data)
    light.location=pos
    aim(light)


def prop(tag):
    model=np.load(WORK/(tag+'.npz'))
    vertices=model['pos']
    face=model['tri']
    n=len(face)
    mesh=bpy.data.meshes.new('Card')
    mesh.vertices.add(len(vertices))
    mesh.vertices.foreach_set('co',vertices.ravel())
    mesh.loops.add(3*n)
    mesh.loops.foreach_set('vertex_index',face.ravel())
    mesh.polygons.add(n)
    mesh.polygons.foreach_set('loop_start',np.arange(0,3*n,3,dtype='i'))
    mesh.update()
    subject=link(tag,mesh)
    col=mesh.color_attributes.new(name='Tint',type='FLOAT_COLOR',domain='POINT')
    col.data.foreach_set('color',model['color'].astype('f').ravel())
    uv=mesh.uv_layers.new()
    uv.data.foreach_set('uv',model['uv'][face].astype('f').ravel())
    for texture,roughness in json.loads(str(model['materials'])):
        mesh.materials.append(surface(texture,roughness,textile=command))
    mesh.polygons.foreach_set('material_index',model['mat'])
    if 'normal' in model:
        # Keep authored hard edges and deformation normals where present.
        mesh.polygons.foreach_set('use_smooth',np.ones(n,dtype=bool))
        mesh.normals_split_custom_set_from_vertices(model['normal'].tolist())
    mesh.update()
    return subject,vertices


def render(tag):
    start=time.monotonic()
    ruin=tag.startswith('decay/1-f')
    job=tag.startswith('jobs/') or ruin
    site=tag.startswith('site') or job
    reader=tag.startswith('walk/reader-')
    k=10 if reader else (int(tag.split('/')[1].split('-')[0]) if job else int(tag.rsplit('-',1)[1]))
    f=0 if reader else (-1 if site else int(tag.split('-')[1]))
    infantry=not site and k in [0,1,10,11,12]
    wing=not site and 4<=k<=8
    subject,pts=prop(tag)
    elevation=.31
    u=.865
    if infantry: u=.291; elevation=.101
    if infantry and k==10: u=.622; elevation=.21
    if command and infantry:
        u={0:.446,1:.713,10:-.615,11:.59,12:-.562}[k]
        elevation=.055 if k!=10 else .148
    if site: u=.556; elevation=.47 if k<=4 else .82
    if wing: u=.774; elevation=.58 if k!=8 else .284
    if k==7 and site: elevation=.389
    if job: u=.45; elevation=.316
    if 'detail' in tag: u=-.73; elevation=.241
    if 'sacks' in tag:
        u=.64 if int(tag[-2:])<8 else -.64
        elevation=.37
    sec=int(tag[-3:])/24. if tag.startswith('jobs/2-f') else -1.
    insert=1.6<=sec<6.2
    if sec>=0.:
        u=.525-.029*sec
        elevation=.41-.006*sec
        if insert:
            u=-.747+.062*(sec-1.6)
            elevation=.268
        elif 11.<sec<15.25:
            u=1.515-.154*(sec-11.)
            elevation=.286+.019*(sec-11.)
        elif 15.25<=sec<16.5:
            u=-1.25+.17*(sec-15.25)
            elevation=.344
        elif sec>=16.5:
            u=-.72+.018*(sec-10.7)
            elevation=.342
    if ruin:
        sec_r=int(tag[-3:])/24.
        u=.65-.097*sec_r
        elevation=.37+.019*sec_r
    if reader:
        phase=int(tag[-3:])/24.
        if phase<2.34:
            eye=Vector([.78-.19*phase,-1,.076]).normalized()
        elif phase<5.54:
            eye=Vector([-1.,-.12+.192*(phase-2.34),.44]).normalized()
        else:
            eye=Vector([.64+.28*(phase-5.54),-1,.12]).normalized()
    else:
        eye=Vector([u,-1,elevation]).normalized()
    camera.location=eye*13
    aim(camera)
    basis=np.array(camera.rotation_euler.to_matrix())
    top=pts[:,2].max()
    if (site or not wing) and tag!='site-5': pts=pts[pts[:,2]>-.09]
    frame=pts@basis
    low,high=frame.min(0),frame.max(0)
    if site or not wing and not infantry and k not in [13,14,15]:
        high[1]=min(high[1],np.quantile(frame[:,1],.997)+.079)
    dim=high-low
    size=max(dim[0]*1.096,dim[1]*(1.756 if not infantry else (1.05 if k==10 else 1.29)))
    center=(high+low)*.5
    if infantry: center[1]=high[1]-size*.286
    if command and infantry:
        # A chest-up pose for the small roster strip. The role icon shares
        # the same frame. Keep the tool in the crop for the three specialists.
        size=1.581 if k==0 else (1.822 if k==1 else (1.427 if k==10 else 1.764))
        center[0]=np.median(frame[pts[:,2]>top-.344,0])
        center[0]=center[0]*.451+.549*np.mean([low[0],high[0]])
        center[1]=high[1]-size*.282
    elif command and site and k<5:
        size*=1.083
        center[1]-=.023*size
    center=basis@center
    if job:
        size=(21.6 if k==3 else (10.8 if k==4 else 18.9))
        center=np.array([0.,-1.15,1.91])
        if 'detail' in tag:
            size=4.74 if int(tag[-2:]) in [3,8] else 3.75
            center=np.array([3.38 if int(tag[-2:])<3 else (1.1 if int(tag[-2:]) in [3,8] else -.2),-7.51,1.04])
    if 'sacks' in tag:
        side=-1 if int(tag[-2:])<8 else 1
        size=4.2
        center=np.array([side*(6.76 if int(tag[-2:])<2 else 5.63),-7.24,.985])
    if insert:
        pan=np.clip((sec-1.66)/2.59,0.,1.)
        pan=pan*pan*(3.-2.*pan)
        center=np.array([2.75-2.88*pan,-7.58,1.02])
        size=4.63-.57*pan
    elif sec>=0:
        if 11.<sec<15.25:
            track=np.clip((sec-11.22)/2.58,0.,1.)
            track=track*track*(3.-2.*track)
            size=4.96-.326*(sec-11.)
            center=np.array([-7.32+1.752*track,-8.35+1.2*track,1.-track*.096])
        elif 15.25<=sec<16.5:
            size=3.67+.22*(sec-15.25)
            center=np.array([5.6,-7.15,.916])
        elif sec>=16.5:
            size=19.65-.094*(sec-10.7)
            center=np.array([0.,-1.65+.04*(sec-10.7),2.21])
        else:
            size=20.35-.09*sec
            center=np.array([0.,-1.42,2.46])
    if ruin:
        size=17.8-.19*sec_r
        center=np.array([0.,-.33,2.32-1.51*np.clip((sec_r-3.83)/1.51,0.,1.)])
    if reader:
        center=np.array([0.,0.,1.02])
        size=3.56
        if 2.34<=phase<5.54:
            center=np.array([0.,-.22,1.39])
            size=1.49
        elif phase>=5.54:
            size=3.83
    fit=4./size
    subject.scale=(fit,)*3
    subject.location=Vector(-center*fit)
    if wing:
        floor.location.z=(pts[:,2].min()-center[2])*fit-1.04
    else:
        floor.location.z=((pts[:,2].min() if infantry or tag=='site-5' else 0.)-center[2])*fit-.003
    scene.render.filepath=str((WORK if detail or job or reader else DEST)/(tag+'.png'))
    bpy.ops.render.render(write_still=True)
    for child in list(subject.children):
        bpy.data.objects.remove(child,do_unlink=True)
    bpy.data.objects.remove(subject,do_unlink=True)
    bpy.data.orphans_purge(do_recursive=True)
    print('Rendered',tag,round(time.monotonic()-start,2),flush=True)


camera=link('Catalogue',bpy.data.cameras.new('Catalogue'))
camera.data.type='ORTHO'
camera.data.ortho_scale=4.
scene.camera=camera
if command:
    lamp('Key',(-3.67,-4.6,4.98),890,(1.,.839,.616),2.53)
    lamp('Softbox',(4.35,-3.04,1.26),278,(.584,.807,1.),4.1)
    lamp('Rim',(1.36,3.87,3.19),1183,(1.,.743,.425),1.55)
    lamp('Reflection',(-3.77,1.91,2.44),324,(.497,.866,1.),2.81)
else:
    lamp('Window',(-3.2,-4.55,5.62),780,(1.,.88,.691),3.36)
    lamp('Bounce',(4.25,-2.1,2.79),314,(.673,.835,1.),4.7)
    lamp('Edge',(1.28,3.18,4.06),740,(1.,.879,.726),2.01)
bpy.ops.mesh.primitive_plane_add(size=200)
floor=bpy.context.object
if command: floor.visible_camera=False
mat=bpy.data.materials.new('Floor')
mat.use_nodes=True
bsdf=mat.node_tree.nodes['Principled BSDF']
bsdf.inputs['Base Color'].default_value=(.065,.098,.11,1.)
bsdf.inputs['Roughness'].default_value=.78
floor.data.materials.append(mat)
for tag in args or sorted(x.stem for x in WORK.glob('*.npz')):
    render(tag)
