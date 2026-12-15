"""[FICTIONAL] Offline coating review on a game terrain patch.
Launch in CPU Blender background mode after column/stages.gd and damage.py.
"""
from pathlib import Path
import json, sys, time, importlib.util, subprocess
import bpy, numpy as np
from cycles import osl
from mathutils import Matrix

ROOT=Path(__file__).resolve().parents[2]
FOLDER=ROOT/'.work/cards'/('panels' if 'panels' in sys.argv else 'wear')
DATA=json.loads((FOLDER/'pose.json').read_text())
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
spec=importlib.util.spec_from_file_location('landform',ROOT/'pipeline/terrain/studio.py')
land=importlib.util.module_from_spec(spec)
spec.loader.exec_module(land)
scene=bpy.context.scene
scene.cycles.shading_system=True
scene.cycles.samples=14
scene.cycles.adaptive_threshold=.064
scene.render.use_persistent_data=True
def compiler(m,txt):
    print('Shader report',m,txt,flush=True)
    if 'ERROR' in m: raise ValueError(txt)


def assign(obj,name,values):
    attr=obj.data.attributes.new(name=name,type='FLOAT_VECTOR',domain='POINT')
    attr.data.foreach_set('vector',np.ascontiguousarray(values,dtype='f').ravel())


def surface(part,data):
    mode=part['type']
    mat=bpy.data.materials.new('Inspection '+mode)
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    join=mat.node_tree.links.new
    bsdf=nodes['Principled BSDF']
    color=nodes.new('ShaderNodeVertexColor')
    color.layer_name='Tint'
    pigment=color.outputs[0]
    if part['texture']:
        tex=nodes.new('ShaderNodeTexImage')
        tex.image=bpy.data.images.load(str(ROOT/part['texture']),check_existing=True)
        tex.image.alpha_mode='CHANNEL_PACKED'
        mul=nodes.new('ShaderNodeMixRGB')
        mul.blend_type='MULTIPLY'
        mul.inputs[0].default_value=1.
        join(mul.inputs[1],pigment)
        join(mul.inputs[2],tex.outputs[0])
        pigment=mul.outputs[0]
    if mode=='inside':
        bsdf.inputs['Roughness'].default_value=.61
        bsdf.inputs['Metallic'].default_value=.29
    elif mode!='tyre' or data.get('creased'):
        script=nodes.new('ShaderNodeScript')
        script.mode='EXTERNAL'
        source=FOLDER/('Damaged.oso' if (FOLDER/'Damaged.oso').exists() else 'Damaged.osl')
        script.filepath=str(source)
        osl.update_script_node(script,compiler)
        assert 'Local' in script.inputs, [k.name for k in script.inputs]
        join(script.inputs['Tint'],pigment)
        for key in ('Local','Facing','UV0'):
            read=nodes.new('ShaderNodeAttribute')
            read.attribute_name=key
            join(script.inputs[key],read.outputs['Vector'])
        for key,v in [('Masks',(FOLDER/'Wear.exr').as_posix()),('Detail',(FOLDER/'Detail.exr').as_posix()),
                      ('Pane',float(mode=='glazing')),('Seed',data['seed']),('Patina',data['patina']),('Loss',data['loss'])]:
            script.inputs[key].default_value=v
        for j,mark in enumerate(data['marks']):
            script.inputs['A'+str(j)].default_value=mark[:3]
            script.inputs['W'+str(j)].default_value=mark[3]
        if data.get('creased'):
            for j in range(4):
                tile=(int(data['seed']*17+.125)+5*j)&15
                script.inputs['Layer'+str(j)].default_value=(FOLDER/f'Fold{tile:02d}.exr').as_posix()
            script.inputs['Tyre'].default_value=float(mode=='tyre')
            script.inputs['WheelAge'].default_value=part.get('age',0.)
            script.inputs['Enamel'].default_value=(*data['tint'],1.)
            script.inputs['Trees'].default_value=(FOLDER/'Trees.exr').as_posix()
            script.inputs['Rigid'].default_value=float('loose' in part)
            script.inputs['Windows'].default_value=(FOLDER/'Pane').as_posix()
            join(script.inputs['WindowID'],color.outputs['Alpha'])
            geo=nodes.new('ShaderNodeNewGeometry')
            join(script.inputs['ToEye'],geo.outputs['Incoming'])
            join(script.inputs['Triangle'],geo.outputs['True Normal'])
        pigment=script.outputs['Pigment']
        join(bsdf.inputs['Roughness'],script.outputs['Roughness'])
        join(bsdf.inputs['Metallic'],script.outputs['Metal'])
        bump=nodes.new('ShaderNodeBump')
        bump.inputs['Distance'].default_value=.0045
        bump.inputs['Strength'].default_value=.53
        join(bump.inputs['Height'],script.outputs['Height'])
        if 'Folded' in script.outputs:
            join(bump.inputs['Normal'],script.outputs['Folded'])
        join(bsdf.inputs['Normal'],bump.outputs['Normal'])
    else:
        bsdf.inputs['Roughness'].default_value=.84
    join(bsdf.inputs['Base Color'],pigment)
    return mat


def pose_model(k):
    result=[]
    with np.load(FOLDER/f'body{k}.npz') as pieces:
        meta=json.loads((FOLDER/f'pose{k}.json').read_text())
        for i,part in enumerate(meta['parts']):
            key=str(i)+'_'
            tri=pieces[key+'tri']
            xyz=pieces[key+'xyz']
            obj=land.geometry(part['type'],xyz,tri)
            obj.data.normals_split_custom_set_from_vertices(pieces[key+'n'])
            col=obj.data.color_attributes.new(name='Tint',type='FLOAT_COLOR',domain='POINT')
            col.data.foreach_set('color',np.ascontiguousarray(pieces[key+'colors'],dtype='f').ravel())
            orig=pieces[key+'uv']
            assign(obj,'UV0',np.c_[orig,np.zeros(len(xyz))])
            assign(obj,'Local',pieces[key+'orig'])
            assign(obj,'Facing',pieces[key+'axis'])
            uv=obj.data.uv_layers.new(name='Surface')
            coords=orig[tri.ravel()]
            coords[:,1]=1.-coords[:,1]
            uv.data.foreach_set('uv',np.ascontiguousarray(coords,dtype='f').ravel())
            obj.data.materials.append(surface(part,DATA[k]))
            if 'loose' in part: obj['loose']=part['loose']
            result.append(obj)
    return result


def show_parts(bodies,frame):
    # [FICTIONAL] Row-vector Godot transform to Blender camera space.
    M=np.array([[1.,0.,0.],[0.,0.,-1.],[0.,1.,0.]])
    for obj in bodies:
        if 'loose' not in obj: continue
        world=np.array(frame[obj['loose']]).reshape(4,3)
        pose=np.eye(4)
        pose[:3,:3]=M@world[:3].T@M.T
        pose[:3,3]=M@(world[3]-DATA[4]['base'])
        obj.matrix_world=Matrix(pose.tolist())
        assert np.allclose(obj.location[:],pose[:3,3],atol=1.e-4)


def lens(camera,i):
    u=i/199.
    rx=DATA[0]['location']
    aim=(rx[0],-rx[1],.9)
    yaw=-.096-.69*u
    pitch=.46-.057*u
    width=7.03-.74*u
    radius=22.
    if 160<=i<200:
        # Open out to show the loose trim falling past the far edge of the roof.
        v=(i-160)/39.
        aim=(rx[0]+.71,-rx[1]-.89,.62)
        width=11.51+1.38*v
        yaw=-.788-.203*v
        pitch=.656+.077*v
        radius=24.
    elif i>=200:
        v=(i-200)/63.
        # Low pass across the open cab. Check the rim, seat frames and
        # opposite window as the viewpoint crosses the door post.
        aim=(rx[0]-.05,-rx[1]-.09,1.041)
        yaw=-1.13+.701*v
        pitch=.303-.104*v
        width=4.72-.684*v
        radius=9.72
    land.pose(camera,aim,yaw,pitch,radius)
    camera.data.sensor_width=36.
    camera.data.lens=radius*36./width
    camera.data.dof.use_dof=i>=200
    camera.data.dof.focus_distance=radius-.58
    camera.data.dof.aperture_fstop=3.6


if __name__=='__main__':
    compiled=FOLDER/'Damaged.oso'
    if compiled.exists() and compiled.stat().st_mtime<(FOLDER/'Damaged.osl').stat().st_mtime:
        compiled.unlink()
    camera=land.link('Study',bpy.data.cameras.new('Glass'))
    scene.camera=camera
    sun=land.link('Light',bpy.data.lights.new('Sun','SUN'))
    sun.data.energy=4.5
    sun.data.color=(1.,.865,.7)
    sun.data.angle=.052
    land.pose(sun,(0,0,0),.59,.79,10.)
    motion=json.loads((FOLDER/'flight.json').read_text())
    assert len(motion)==40
    frames=list(range(264)) if 'film' in args else [int(a) for a in args] or [0,48,96,131,168,174,199,213,263]
    current=-1
    bodies=[]
    land.ground(land.WORK/'wide',32.,True)
    land.ground()
    land.debris()
    spec=importlib.util.spec_from_file_location('tufts',ROOT/'pipeline/terrain/tufts.py')
    verge=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(verge)
    grasses=verge.verge(land,FOLDER.parent/'prints',wide=True)
    grasses(np.zeros((513,513,4),'f'))
    for i in frames:
        path=FOLDER/('wear%03d.png'%i)
        if 'resume' in args and path.exists(): continue
        start=time.perf_counter()
        if current!=min(4,i//40):
            for ob in bodies: bpy.data.objects.remove(ob,do_unlink=True)
            current=min(4,i//40)
            bodies=pose_model(current)
        if current==4: show_parts(bodies,motion[min(len(motion)-1,i-160)])
        lens(camera,i)
        scene.render.filepath=str(path)
        bpy.ops.render.render(write_still=True)
        print('Saved stage',i,time.perf_counter()-start,flush=True)
    if 'film' in args:
        ffmpeg=next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
        dest=FOLDER.parent/'Wear-study.mp4'
        tmp=FOLDER.parent/'pending-Wear.mp4'
        subprocess.run([str(ffmpeg),'-v','error','-y','-framerate','24','-i',str(FOLDER/'wear%03d.png'),
                        '-frames:v',str(len(frames)),'-vf','format=yuv420p','-c:v','libx264','-crf','16',
                        '-preset','slow','-threads','8','-movflags','faststart',str(tmp)],check=True,cwd=ROOT,
                        creationflags=subprocess.CREATE_NO_WINDOW)
        tmp.replace(dest)
        print('Completed',dest)
