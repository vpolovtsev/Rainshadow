"""[FICTIONAL] CPU inspection of the working entrance and the Section rig.

Uses visit.gd, then visit.py. Pose, aperture and time come from F4. The local
stone yard, window finish, sun and camera are staged for the offline review.
"""
import bpy
from pathlib import Path
import sys,time,json,subprocess
import numpy as np
from mathutils import Vector
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
sys.path[:0]=[str(HERE.parent/'terrain'),str(HERE.parent/'cards')]
import studio as land
from finish import surface
scene=land.scene
WORK=ROOT/'.work/cards/visits'
args=land.ARGS
scene.cycles.samples=18
scene.cycles.max_bounces=3
scene.cycles.adaptive_threshold=.053
scene.view_settings.exposure=.39
scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value=.75

def material(path,rough):
    result=surface(path,rough,textile=True)
    if not path.startswith('.work/cards/layer'): return result
    kind=int(Path(path).stem[5:])
    nt=result.node_tree
    bsdf=nt.nodes['Principled BSDF']
    tex=nt.nodes.new('ShaderNodeTexImage')
    tex.image=bpy.data.images.load(str(WORK/('surface%d.png'%kind)),check_existing=True)
    tex.image.colorspace_settings.name='Non-Color'
    split=nt.nodes.new('ShaderNodeSeparateColor')
    nt.links.new(tex.outputs[0],split.inputs[0])
    nt.links.new(split.outputs[2],bsdf.inputs['Roughness'])
    channels=nt.nodes.new('ShaderNodeCombineColor')
    for i in (0,1): nt.links.new(split.outputs[i],channels.inputs[i])
    channels.inputs[2].default_value=1.
    nm=nt.nodes.new('ShaderNodeNormalMap')
    nm.inputs['Strength'].default_value=.73
    nt.links.new(channels.outputs[0],nm.inputs[0])
    nt.links.new(nm.outputs['Normal'],bsdf.inputs['Normal'])
    if kind==13:
        # Dark recess behind the door.
        bsdf.inputs['Specular IOR Level'].default_value=.094
        nt.links.remove(bsdf.inputs['Base Color'].links[0])
        bsdf.inputs['Base Color'].default_value=(.015,.011,.008,1.)
    return result


def object_mesh(name,pos,tri,uv,color):
    obj=land.geometry(name,pos,tri)
    mesh=obj.data
    col=mesh.color_attributes.new(name='Tint',type='FLOAT_COLOR',domain='POINT')
    col.data.foreach_set('color',np.ascontiguousarray(color,'f').ravel())
    tex=mesh.uv_layers.new()
    tex.data.foreach_set('uv',np.ascontiguousarray(uv[tri],'f').ravel())
    return mesh


def walkway():
    y,x=np.mgrid[-42:57:187j,-50:50:189j]
    x=x.ravel()
    y=y.ravel()
    edges=np.maximum(abs(x)-5.21,abs(y)-2.735)
    stain=.47+.38*np.clip(edges*.87,.0,1.)+.044*np.sin(y*.85+1.95*x)+.06*np.sin(x*.87-1.09*y)
    z=np.minimum(edges*.0025,0.)-.005
    pos=np.stack([x,y,z],axis=1)
    uv=np.stack([x/2.4,y/2.4],axis=1)
    tint=np.stack([stain,.942*stain,.849*stain,np.ones_like(x)],axis=1)
    ids=np.arange(len(x),dtype='i').reshape(187,189)[:-1,:-1].ravel()
    tri=(ids[:,None]+np.array([0,1,190,0,190,189],dtype='i')).reshape(-1,3)
    mesh=object_mesh('Apron',pos,tri,uv,tint)
    mesh.materials.append(material('.work/cards/layer11.png',.82))


def assembly(model):
    mesh=object_mesh('Barracks and visitors',model['pos'],model['tri'],model['uv'],model['color'])
    for texture,rough in json.loads(str(model['materials'])):
        mesh.materials.append(material(texture,rough))
    mesh.polygons.foreach_set('material_index',model['mat'])
    return mesh


def lens(camera,k):
    if k<61:
        t=k/60.
        aim=(.11,-6.53+2.7*t,1.174-.016*t)
        yaw=-.46-.44*t
        elev=.41-.117*t
        width=7.09-.88*t
    elif k<144:
        t=(k-61)/82.
        aim=(-.041,-3.44+.86*t,1.293+.193*t)
        yaw=-1.85-.23*t
        elev=.145-.059*t
        width=5.41-.94*t
    elif k<213:
        t=(k-144)/68.
        aim=(.031,-2.797-2.12*t,1.432-.38*t)
        yaw=-1.105+.319*t
        elev=.132+.053*t
        width=4.46+2.15*t
    else:
        t=(k-213)/74.
        aim=(-.111,-5.377-1.048*t,1.12+.51*t)
        yaw=-1.973-.296*t
        elev=.27+.23*t
        width=9.39+2.56*t
    dist=width*2.53
    land.pose(camera,aim,yaw,elev,dist)
    camera.data.sensor_width=36.
    camera.data.lens=36.*dist/width
    camera.data.dof.use_dof=True
    camera.data.dof.focus_distance=dist
    camera.data.dof.aperture_fstop=6.8


def render(frames):
    walkway()
    with np.load(WORK/'street.npz') as town:
        backdrop=assembly(town)
        backdrop.normals_split_custom_set_from_vertices(town['normal'].tolist())
    camera=land.link('Arrival',bpy.data.cameras.new('Glass'))
    scene.camera=camera
    sun=land.link('Sunlight',bpy.data.lights.new('Sun','SUN'))
    sun.data.energy=4.91
    sun.data.angle=.072
    sun.data.color=(1.,.851,.712)
    land.pose(sun,(0,0,0),-.918,.556,10.)
    site=None
    for i in frames:
        target=WORK/('porch%03d.png'%i)
        if 'resume' in args and target.exists(): continue
        tick=time.perf_counter()
        with np.load(WORK/('front%03d.npz'%i)) as a:
            if site is None: site=assembly(a)
            site.vertices.foreach_set('co',np.ascontiguousarray(a['pos'],'f').ravel())
            site.update()
            site.normals_split_custom_set_from_vertices(a['normal'].tolist())
        lens(camera,i)
        scene.render.filepath=str(target)
        bpy.ops.render.render(write_still=True)
        print('Frame',i,'elapsed',round(time.perf_counter()-tick,3),flush=True)


def pack():
    assert all((WORK/('porch%03d.png'%i)).exists() for i in range(288))
    ffmpeg=next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    dest=WORK.parent/'Entry-study.mp4'
    tmp=WORK.parent/'pending-Entry.mp4'
    subprocess.run([str(ffmpeg),'-v','error','-y','-framerate','24','-i',str(WORK/'porch%03d.png'),
                    '-frames:v','288','-vf','format=yuv420p','-c:v','libx264','-crf','16',
                    '-preset','slow','-threads','8','-movflags','faststart',str(tmp)],check=True,cwd=ROOT,
                    creationflags=subprocess.CREATE_NO_WINDOW)
    tmp.replace(dest)
    print('Completed',dest)


if __name__=='__main__':
    if 'film' in args: render(range(288))
    elif 'in' in args: render(range(144))
    elif 'out' in args: render(range(144,288))
    elif 'pack' not in args: render([int(a) for a in args if a.isdigit()])
    if 'pack' in args or 'film' in args: pack()
