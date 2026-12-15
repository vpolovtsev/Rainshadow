"""[FICTIONAL] Offline review of F4 cover using captured boundary transforms.
Use the two sets of section grids, studio ground maps, and boundary.gd first.
The preview has dry lighting and approximates canopy colour and masonry.
"""
from pathlib import Path
from functools import lru_cache
import sys, subprocess, time, json
import bpy
import numpy as np
from mathutils import Matrix
sys.path.insert(0,str(Path(__file__).resolve().parent))
import studio as land

ROOT=land.ROOT
DEST=ROOT/'.work/cards/cover'
INFO=json.loads((DEST/'poses.json').read_bytes())
LENGTH=INFO['steps']
IMPACT=INFO['start']
scene=land.scene
scene.cycles.samples=10
scene.cycles.max_bounces=2
scene.cycles.transparent_max_bounces=10
SPACE=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))
args=land.ARGS


def transform(values):
    return Matrix(np.vstack([np.array(values).reshape(4,3).T,[0.,0.,0.,1.]]).tolist())


@lru_cache(None)
def arrays(key):
    with (DEST/(key+'.mesh')).open('rb') as file:
        def take(n,code='<f4'):
            size=int.from_bytes(file.read(4),'little')
            return np.frombuffer(file.read(size),dtype=code).reshape(-1,n)
        p=take(3)
        f=take(3,'<i4')
        if not len(f): f=np.arange(len(p)).reshape(-1,3)
        return p,f[:,::-1],take(2),take(2),take(4),take(3)


@lru_cache(None)
def finish(kind):
    mat=bpy.data.materials.new(str(kind))
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    edge=mat.node_tree.links.new
    bsdf=nodes.get('Principled BSDF')
    bsdf.inputs['Roughness'].default_value=.77
    ink=nodes.new('ShaderNodeVertexColor')
    ink.layer_name='Shade'
    tint=ink.outputs['Color']
    if kind in ('hedge','stone_far'):
        file=DEST/(kind+'.png')
    elif isinstance(kind,int):
        file=DEST.parent/f'layer{kind}.png'
    else:
        file=None
    if file:
        img=nodes.new('ShaderNodeTexImage')
        img.image=bpy.data.images.load(str(file),check_existing=True)
        if kind=='hedge':
            mask=nodes.new('ShaderNodeMath')
            mask.operation='GREATER_THAN'
            mask.inputs[1].default_value=.45
            edge(img.outputs['Alpha'],mask.inputs[0])
            edge(mask.outputs[0],bsdf.inputs['Alpha'])
        mix=nodes.new('ShaderNodeMixRGB')
        mix.blend_type='MULTIPLY'
        mix.inputs[0].default_value=1.
        edge(ink.outputs['Color'],mix.inputs[1])
        edge(img.outputs['Color'],mix.inputs[2])
        tint=mix.outputs['Color']
        bump=nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value=.45
        bump.inputs['Distance'].default_value=.002 if kind=='hedge' else .018
        edge(img.outputs['Color'],bump.inputs['Height'])
        edge(bump.outputs[0],bsdf.inputs['Normal'])
    edge(tint,bsdf.inputs['Base Color'])
    return mat


def paint(data,colors):
    attr=data.color_attributes.new(name='Shade',type='FLOAT_COLOR',domain='POINT')
    rgba=np.c_[colors[:,:3],np.ones(len(colors))]
    attr.data.foreach_set('color',np.ascontiguousarray(rgba,'f').ravel())


def component(key,scan=False):
    p,faces,uv,layers,c,n=arrays(key)
    obj=land.geometry(key,p,faces,smooth=scan)
    data=obj.data
    if scan:
        shade=(.52+.48*c[:,:1])*([.81,.91,.75] if key=='hedge' else [1.05,1.,.96])
        data.materials.append(finish(key))
        data.normals_split_custom_set_from_vertices(n.tolist())
    else:
        shade=c[:,:3]**2
        uv=uv.copy()
        if np.all(layers[:,1]==17):
            top=n[:,1]>.5
            uv[:]=np.c_[p[:,0]+p[:,2],-p[:,1]]/1.44
            uv[top]=p[top][:,[0,2]]*.5
            shade*=[.77,.83,.76]
        elif np.all(layers[:,1]==18):
            shade*=[.044,.068,.026]
        if key.startswith('loose'): shade*=[.69,.644,.579]
        m=np.rint(layers[faces[:,0],0]).astype('i')%16
        kinds,idmap=np.unique(m,return_inverse=True)
        for k in kinds:
            data.materials.append(finish('hedge core' if np.all(layers[:,1]==18) else int(k)))
        data.polygons.foreach_set('material_index',np.ascontiguousarray(idmap,'i').ravel())
    paint(data,shade)
    mapping=data.uv_layers.new(name='Surface')
    coords=uv[faces.ravel()]*[1.,-1.]+[0.,1.]
    mapping.data.foreach_set('uv',np.ascontiguousarray(coords,dtype='f').ravel())
    return obj


def group(record,template):
    root=component(record['key'])
    trims=[]
    for pose,seed in record['trim']:
        inst=land.link('Coping',template.data)
        inst.parent=root
        inst.matrix_local=transform(pose)
        trims.append(inst)
    def show(i):
        root.hide_render=i is None or (template is not None and template.name.startswith('hedge'))
        for child in trims: child.hide_render=i is None
        if i is not None: root.matrix_world=SPACE@transform(record['poses'][min(i,len(record['poses'])-1)])
    return [root,*trims],show


def spray(src,masonry,earth=False):
    key=src['key']
    poses=np.fromfile(DEST/(key+'.bin'),'<f4').reshape(-1,19)
    n=len(poses)
    base,faces,*_=arrays(key)
    xyz=np.tile(base,(n,1,1))
    seed=((np.arange(n)*.618034)%1)[:,None]
    if masonry or earth:
        rough=np.round(base*90)*.011@np.array([11.17,6.51,13.38])
        xyz*=1.+.135*np.sin(rough+15.*seed)[:,:,None]
        xyz[:,:,1]+=.071*np.sin(xyz[:,:,0]*8.8+seed*19.)+.067*xyz[:,:,2]
    xyz=xyz@poses[:,3:12].reshape(-1,3,3)
    faces=(faces+np.arange(n)[:,None,None]*len(base)).reshape(-1,3)
    obj=land.geometry('Chips',xyz,faces,False)
    obj.matrix_world=SPACE@transform(src['pose'])
    paint(obj.data,np.repeat(poses[:,12:15],len(base),axis=0)*.86)
    obj.data.materials.append(finish('earth fragments'))
    def set_motion(i):
        obj.hide_render=i<0
        if i<0: return
        t=i/24.-seed*.093
        duration=poses[:,18:]
        pct=np.clip(t/duration,0,1)
        dest=poses[:,15:18]*(1.-pct)
        bounce=np.clip((t-duration)/.26,0.,1.)
        dest[:,1:2]+=4.905*duration**2*pct*(1.-pct)+.34*bounce*(1.-bounce)
        theta=(1.-pct)*(3.+seed*9)
        cos=np.cos(theta)
        sin=np.sin(theta)
        x,y,z=xyz.transpose(2,0,1)
        x,y=cos*x-sin*y,sin*x+cos*y
        y,z=cos*y-sin*z,sin*y+cos*z
        world=np.stack((x,y,z),-1)*(t>=0)[:,:,None]+(dest+poses[:,:3])[:,None]
        obj.data.vertices.foreach_set('co',np.ascontiguousarray(world,dtype='f').ravel())
        obj.data.update()
    return obj,set_motion


def subject(kind):
    study=INFO['studies'][kind]
    objects=[]
    model=None
    if kind!=2:
        model=component(['stone_far','hedge'][kind],True)
        model.hide_render=True
        objects.append(model)
    original,whole=group(study['whole'],model)
    pieces,settle=group(study['rest'],model)
    objects.extend(original+pieces)
    movers=[]
    for record in study['pieces']:
        loose,place=group(record,model)
        objects.extend(loose)
        movers.append(place)
    bits,fly=spray(study['bits'],kind==0)
    objects.append(bits)
    def update(i):
        intact_ground.hide_render=i>=0
        crater.hide_render=i<0
        whole(0 if i<0 else None)
        settle(0 if i>=0 else None)
        for place in movers: place(i if i>=0 else None)
        fly(i)
        soil(i)
    return objects,update


def lens(kind,i):
    u=i/(LENGTH-1)
    span=10.76-1.41*u
    yaw=-1.78+.45*u
    if kind==1: yaw=-1.36-.39*u
    x=.42 if kind!=2 else 1.58
    if kind==2: span=10.28-.62*u; x=1.37; yaw=-1.674+.221*u
    pitch=.78+.08*u
    r=22.
    land.pose(camera,(x,.87 if kind==2 else .44,.14),yaw,pitch,r)
    camera.data.lens=r*36./span


if __name__=='__main__':
    intact_ground=land.ground(land.WORK/'intact')
    crater=land.ground()
    soil_piece,soil=spray(INFO['earth'],False,True)
    sun=land.link('Daylight',bpy.data.lights.new('Sun','SUN'))
    sun.data.energy=4.24
    sun.data.color=(1.,.887,.722)
    sun.data.angle=.048
    land.pose(sun,(0.,0.,0.),-2.41,.82,10.)
    camera=land.link('Study',bpy.data.cameras.new('Camera'))
    scene.camera=camera
    frames=list(range(3*LENGTH)) if 'film' in args else [int(s) for s in args] or [0,32,64,91,148,173,225]
    current=-1
    old=[]
    for k in frames:
        filename=DEST/f'cover{k:03}.png'
        if 'resume' in args and filename.exists(): continue
        start=time.perf_counter()
        kind,i=divmod(k,LENGTH)
        if current!=kind:
            for node in old: bpy.data.objects.remove(node,do_unlink=True)
            old,animate=subject(kind)
            current=kind
        animate(i-IMPACT)
        lens(kind,i)
        scene.render.filepath=str(filename)
        bpy.ops.render.render(write_still=True)
        print('Saved cover',k,round(time.perf_counter()-start,3),flush=True)
    if 'film' in args:
        ffmpeg=next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
        movie=DEST.parent/'Cover-study.mp4'
        pending=DEST.parent/'pending-Cover.mp4'
        subprocess.run([str(ffmpeg),'-v','error','-y','-framerate','24','-i',str(DEST/'cover%03d.png'),
                        '-frames:v',str(3*LENGTH),'-vf','format=yuv420p','-c:v','libx264','-crf','16',
                        '-preset','slow','-threads','8','-movflags','faststart',str(pending)],
                       creationflags=subprocess.CREATE_NO_WINDOW,check=True,cwd=ROOT)
        pending.replace(movie)
        print('Completed',movie)

