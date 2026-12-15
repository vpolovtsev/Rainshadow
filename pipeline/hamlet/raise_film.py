"""[FICTIONAL] CPU view of a game building and the three construction workers.

Use the lift.gd pose export and the lift.py conversion first. The game supplies
the moving bodies, hand poses, construction stages, scaffold and hoist.
The skyline, yard, materials, lights and lenses are for review.
"""
import bpy
import json,sys,time,subprocess
from pathlib import Path
from functools import lru_cache
from math import pi
import numpy as np
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import shopfront as shop
from shopfront import porch,land,scene,args
ROOT=HERE.parents[1]
WORK=ROOT/'.work/cards/lift'
scene.cycles.samples=22
scene.cycles.max_bounces=4
scene.cycles.transparent_max_bounces=6
scene.cycles.adaptive_threshold=.046
scene.view_settings.exposure=.251
if 'draft' in args:
    scene.render.resolution_percentage=72
    scene.cycles.samples=6


@lru_cache(None)
def material(path,rough):
    m=porch.material(path,rough)
    if path!='@canvas' or abs(rough-.78)>.001: return m
    # Perforated screen fabric. The same coarse holes appear in front of
    # the wall in code/fieldwork.gdshader. Its UVs repeat 3.62 times per metre.
    tree=m.node_tree
    new=tree.nodes.new
    link=tree.links.new
    split=new('ShaderNodeSeparateXYZ')
    link(new('ShaderNodeTexCoord').outputs['UV'],split.inputs[0])
    def calc(mode,x,y):
        n=new('ShaderNodeMath')
        n.operation=mode
        for k,v in enumerate((x,y)):
            if isinstance(v,float): n.inputs[k].default_value=v
            else: link(v,n.inputs[k])
        return n.outputs[0]
    def gap(x):
        t=calc('MULTIPLY',x,22./3.62)
        return calc('ABSOLUTE',calc('SUBTRACT',calc('FRACT',t,0.),.5),0.)
    cover=calc('GREATER_THAN',calc('MAXIMUM',gap(split.outputs[0]),gap(calc('SUBTRACT',1.,split.outputs[1]))),.34)
    mask=new('ShaderNodeMixShader')
    link(cover,mask.inputs[0])
    link(new('ShaderNodeBsdfTransparent').outputs[0],mask.inputs[1])
    link(tree.nodes['Principled BSDF'].outputs[0],mask.inputs[2])
    link(mask.outputs[0],tree.nodes['Material Output'].inputs[0])
    return m


def model(data,name):
    body=porch.object_mesh(name,data['pos'],data['tri'],data['uv'],data['color'])
    for path,r in json.loads(str(data['materials'])):
        body.materials.append(material(path,r))
    body.polygons.foreach_set('material_index',data['mat'])
    body.normals_split_custom_set_from_vertices(data['normal'].tolist())
    return bpy.data.objects[name]


def stage():
    porch.walkway()
    with np.load(WORK.parent/'visits/street.npz') as data:
        backdrop=model(data,'Street')
        backdrop.location.y=5.81
    sky=scene.world.node_tree
    env=sky.nodes.new('ShaderNodeTexEnvironment')
    env.image=shop.image('sky.jpg')
    sky.links.new(env.outputs[0],sky.nodes['Background'].inputs[0])
    sky.nodes['Background'].inputs['Strength'].default_value=1.46
    sun=land.link('Site light',bpy.data.lights.new('Sun','SUN'))
    sun.data.energy=4.67
    sun.data.angle=.066
    sun.data.color=(1.,.891,.774)
    land.pose(sun,(0,0,0),-.918,.744,10.)
    fill=land.link('Light reflected by yard',bpy.data.lights.new('Fill','AREA'))
    fill.data.energy=58.
    fill.data.size=3.7
    fill.data.color=(.941,.96,1.)
    land.pose(fill,(-2.876,-7.31,3.227),-.474,.038,2.192)
    camera=land.link('Apron camera',bpy.data.cameras.new('Lens'))
    scene.camera=camera
    return camera


def lens(camera,i):
    if i<72:
        t=i/71.
        aim=(-.21-1.08*t,-6.39-.41*t,1.72+.21*t)
        angle=.344-.239*t
        elev=.419-.162*t
        width=14.19-5.26*t
        focus=-.41
    elif i<161:
        t=(i-72)/88.
        f=t*t*(3.-2.*t)
        aim=(-1.18-1.48*f,-6.921-.212*t,1.49+1.18*f)
        angle=.354-.247*t
        elev=.183-.073*t
        width=4.67+.33*t
        focus=-.114
    elif i<206:
        t=(i-161)/44.
        f=t*t*(3.-2.*t)
        aim=(-2.827-.041*f,-7.967+.353*f,2.951+.275*f)
        angle=-.843+.233*t
        elev=.264+.074*t
        width=5.279-1.739*f
        focus=.016
    elif i<257:
        t=(i-206)/50.
        u=max(0.,min(1.,(i-220.)/24.))
        drop=u*u*(3.-2.*u)
        aim=(-2.889,-7.549+.118*t,3.384-.133*drop+.047*t*t)
        angle=1.724-.172*t
        elev=.172+.197*t
        width=1.642-.138*t
        focus=-.036
    elif i<301:
        t=(i-257)/43.
        aim=(-2.86+.246*t,-7.611+.156*t,3.261+.133*t)
        angle=.806-.39*t
        elev=.403-.186*t
        width=2.647+1.627*t
        focus=.057
    else:
        t=(i-301)/82.
        aim=(-1.973+1.9*t,-6.817+4.43*t,2.378+.77*t)
        angle=.646-.719*t
        elev=.192+.105*t
        width=8.771+13.13*t
        focus=-.19
    dist=1.025 if 206<=i<257 else width*2.08
    land.pose(camera,aim,-pi/2+angle,elev,dist)
    camera.data.sensor_width=36.
    camera.data.lens=36.*dist/width
    camera.data.dof.use_dof=True
    camera.data.dof.focus_distance=dist+focus
    camera.data.dof.aperture_fstop=7.3


def render(frames):
    camera=stage()
    for i in frames:
        target=WORK/(('test' if 'draft' in args else 'lift')+'%03d.png'%i)
        if 'resume' in args and target.exists(): continue
        tick=time.perf_counter()
        with np.load(WORK/('pose%03d.npz'%i)) as data:
            obj=model(data,'Crew')
        lens(camera,i)
        scene.render.filepath=str(target)
        bpy.ops.render.render(write_still=True)
        mesh=obj.data
        bpy.data.objects.remove(obj,do_unlink=True)
        bpy.data.meshes.remove(mesh)
        print('Frame',i,'elapsed',round(time.perf_counter()-tick,3),flush=True)


def pack():
    assert all((WORK/('lift%03d.png'%i)).exists() for i in range(384))
    exe=next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    temp=WORK/'pending.mp4'
    dest=WORK.parent/'Lift-study.mp4'
    subprocess.run([str(exe),'-v','error','-y','-framerate','24','-i',str(WORK/'lift%03d.png'),
                    '-frames:v','384','-vf','format=yuv420p','-c:v','libx264','-crf','15',
                    '-preset','slow','-threads','8','-movflags','faststart',str(temp)],check=True,cwd=ROOT,
                    creationflags=subprocess.CREATE_NO_WINDOW)
    temp.replace(dest)
    print('Completed',dest)


if __name__=='__main__':
    if 'pack' in args: pack()
    elif 'film' in args:
        if 'first' in args: render(range(128))
        elif 'second' in args: render(range(128,256))
        elif 'third' in args: render(range(256,384))
        else: render(range(384))
    else: render(int(x) for x in args if x.isdigit())
