"""[FICTIONAL] Room study using the assembled F4 frames and moved sash.

Blender in CPU background mode after indoors.gd, sightline.py and sweep.py.
The street panorama, lens, sky, lamp power and camera motion are staged.
"""
import bpy
import json,sys,subprocess,time
from pathlib import Path
from math import pi
import numpy as np
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
sys.path.insert(0,str(HERE))
import shopfront as shop
from shopfront import porch,land,scene,args
from sightline import LENGTHS

WORK=ROOT/'.work/cards/rooms'
scene.cycles.samples=32
scene.cycles.max_bounces=5
scene.cycles.transparent_max_bounces=7
scene.cycles.adaptive_threshold=.038
if 'draft' in args:
    scene.cycles.samples=8
    scene.render.resolution_percentage=78


def window(info):
    # Direct map of the four lights in a divided home or loft opening.
    uid,bar,a,tail=map(int,info['tag'])
    b=tail%16
    assert bar and a==b==2
    split=bar/255.
    w,h=info['width'],info['height']
    rows=[]
    for row in [0,1]:
        y=split if row else 0.
        span=(1.-split if row else split)
        for col in [0,1]:
            n=(info['id']+uid*43+row*71+col*103)&255
            tile=(n+(n>>4)*11)&15
            rows.append(dict(at=[w*(.5-col*.5),info['center'][2]+(.5-y)*h,0.],
                u=[-.5*w,0.,0.],v=[.0,-span*h,.0],seed=n,sheet=tile))
    wear=shop.panes(rows,.153 if info['time']<.5 else .223)
    wear.default_value=info['damage']


def mesh(model,name,light_color):
    result=porch.object_mesh(name,model['pos'],model['tri'],model['uv'],model['color'])
    for path,rough in json.loads(str(model['materials'])):
        material=porch.material(path,rough)
        if path=='!light':
            bsdf=material.node_tree.nodes['Principled BSDF']
            bsdf.inputs['Emission Color'].default_value=(*light_color,1.)
            bsdf.inputs['Emission Strength'].default_value=3.73
        result.materials.append(material)
    result.polygons.foreach_set('material_index',model['mat'])
    result.normals_split_custom_set_from_vertices(model['normal'].tolist())
    return result


def illuminate(k,info):
    tint=[(1.,.613,.317),(.745,.871,1.),(1.,.67,.37)][k]
    world=scene.world.node_tree
    world.nodes['Background'].inputs['Strength'].default_value=[1.44,.116,.91][k]
    scene.view_settings.exposure=[.32,.63,.48][k]
    sky=world.nodes.new('ShaderNodeTexEnvironment')
    sky.image=shop.image('sky.jpg')
    # Turn the street toward the glass. The view still changes with the
    # lens and is partially masked by the actual frame and nearby canopy.
    axis=world.nodes.new('ShaderNodeVectorRotate')
    axis.rotation_type='Z_AXIS'
    axis.inputs['Angle'].default_value=1.715
    world.links.new(world.nodes.new('ShaderNodeTexCoord').outputs['Generated'],axis.inputs['Vector'])
    world.links.new(axis.outputs[0],sky.inputs[0])
    world.links.new(sky.outputs[0],world.nodes['Background'].inputs[0])
    lamp=land.link('Practical',bpy.data.lights.new('Practical','POINT'))
    lamp.data.energy=[9.4,10.8,9.7][k]
    lamp.data.shadow_soft_size=.089 if k!=1 else .183
    lamp.data.color=tint
    lamp.visible_glossy=False
    lamp.location=info['light']
    if k==1:
        lamp.location.z-=.08
        lamp.location.y-=.152
    # Soft exterior fill from the opposite pavement keeps the face legible.
    skyfill=land.link('Window bounce',bpy.data.lights.new('Street','AREA'))
    skyfill.visible_glossy=False
    skyfill.data.specular_factor=0.
    skyfill.data.size=1.59
    skyfill.data.energy=[54.,38.,34.][k]
    skyfill.data.color=(.766,.832,1.)
    land.pose(skyfill,(0.,.823,1.38),-1.86,.019 if k==1 else .127,2.16)
    sun=land.link('Sunlight',bpy.data.lights.new('Sun','SUN'))
    sun.data.energy=[3.79,.024,1.54][k]
    sun.data.angle=[.076,.151,.162][k]
    sun.data.color=(1.,.855,.736)
    land.pose(sun,(0,0,0),[-1.11,-.66,-2.51][k],.529,10.)
    return tint


def stage(k):
    for obj in list(bpy.data.objects): bpy.data.objects.remove(obj,do_unlink=True)
    place='place%d'%k
    info=json.loads((WORK/(place+'-window.json')).read_text())
    tint=illuminate(k,info)
    for name in (place,place+'-room'):
        with np.load(WORK/(name+'.npz')) as model: mesh(model,name,tint)
    porch.walkway()
    bpy.data.objects['Apron'].location.z=-2.15 if k==1 else -.29
    window(info)
    camera=land.link('Street view',bpy.data.cameras.new('Interior'))
    scene.camera=camera
    return camera,info


def lens(camera,info,k,i):
    u=(i-sum(LENGTHS[:k]))/(LENGTHS[k]-1.)
    t=u*u*(3.-2.*u)
    # Travel laterally so the foreground rails move over a separate person
    # and the rear noticeboard stays still in the room behind the walker.
    if k==0:
        target=(.043-.25*t,.21+.147*t,1.594-.037*t)
        angle=.13-.286*t
        width=3.14-1.64*t
        height=.129-.084*t
        focus=.46+.15*t
    elif k==1:
        target=(.173-.365*t,.237,1.532+.04*t)
        angle=-.215+.306*t
        width=2.48-.714*t
        height=-.13+.182*t
        focus=.601
    else:
        target=(.073-.19*t,.291,1.53+.021*t)
        angle=.078-.213*t
        width=1.87+.858*t
        height=.038+.141*t
        focus=.483
    dist=width*2.17
    land.pose(camera,target,-pi/2+angle,height,dist)
    camera.data.sensor_width=36.
    camera.data.lens=36.*dist/width
    camera.data.dof.use_dof=True
    camera.data.dof.focus_distance=dist+focus
    camera.data.dof.aperture_fstop=6.5


def film(frames):
    prior=-1
    for i in frames:
        k=0 if i<LENGTHS[0] else (1 if i<sum(LENGTHS[:2]) else 2)
        target=WORK/(('test' if 'draft' in args else 'room')+('%03d.png'%i))
        if 'resume' in args and target.exists(): continue
        start=time.perf_counter()
        if prior!=k:
            camera,info=stage(k)
            person=None
            prior=k
        with np.load(WORK/('take%03d.npz'%i)) as model:
            if person is None: person=mesh(model,'Resident',None)
            else:
                person.vertices.foreach_set('co',np.ascontiguousarray(model['pos'],'f').ravel())
                person.update()
                person.normals_split_custom_set_from_vertices(model['normal'].tolist())
        lens(camera,info,k,i)
        scene.render.filepath=str(target)
        bpy.ops.render.render(write_still=True)
        print('Frame',i,'elapsed',round(time.perf_counter()-start,3),flush=True)


def pack():
    count=sum(LENGTHS)
    assert all((WORK/('room%03d.png'%i)).is_file() for i in range(count))
    exe=next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    temp=WORK/'pending.mp4'
    dest=WORK.parent/'Room-study.mp4'
    subprocess.run([str(exe),'-v','error','-y','-framerate','24','-i',str(WORK/'room%03d.png'),
                    '-frames:v',str(count),'-vf','format=yuv420p','-c:v','libx264','-crf','15',
                    '-preset','slow','-threads','8','-movflags','faststart',str(temp)],check=True,cwd=ROOT,
                    creationflags=subprocess.CREATE_NO_WINDOW)
    temp.replace(dest)
    print('Completed',dest)


if __name__=='__main__':
    if 'pack' in args: pack()
    elif 'film' in args:
        if 'first' in args: film(range(144))
        elif 'second' in args: film(range(144,264))
        elif 'third' in args: film(range(264,384))
        else: film(range(384))
    else: film(int(x) for x in args if x.isdigit())
