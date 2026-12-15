"""[FICTIONAL] Offline inspection of the exact sampled terrain tile.
Blender background CPU rendering. One continuous grid, the game debris and
dry studio lighting. This clip is independent of the Vulkan replay.
"""
from pathlib import Path
from math import cos,sin
import sys,time,subprocess
import numpy as np
import bpy
from mathutils import Vector

ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'.work/soil31'
ARGS=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.device='CPU'
scene.cycles.samples=14
scene.cycles.max_bounces=3
scene.cycles.use_denoising=True
scene.cycles.use_adaptive_sampling=True
scene.cycles.adaptive_threshold=.07
scene.render.resolution_x=1024
scene.render.resolution_y=640
scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.render.image_settings.color_mode='RGB'
scene.render.film_transparent=False
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
scene.view_settings.exposure=.43
scene.world.node_tree.nodes['Background'].inputs['Color'].default_value=(.53,.663,.97,1.)
scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value=.93
scene.render.use_persistent_data=True
for ob in list(bpy.data.objects): bpy.data.objects.remove(ob,do_unlink=True)


def link(name,data):
    obj=bpy.data.objects.new(name,data)
    scene.collection.objects.link(obj)
    return obj


def geometry(name,points,triangles,smooth=True):
    data=bpy.data.meshes.new(name)
    faces=np.ascontiguousarray(triangles,dtype='i').reshape(-1,3)
    xyz=np.ascontiguousarray(points,dtype='f').reshape(-1,3)
    data.vertices.add(len(xyz))
    data.vertices.foreach_set('co',xyz.ravel())
    data.loops.add(faces.size)
    data.loops.foreach_set('vertex_index',faces.ravel())
    data.polygons.add(len(faces))
    data.polygons.foreach_set('loop_start',np.arange(len(faces),dtype='i')*3)
    data.polygons.foreach_set('use_smooth',np.full(len(faces),smooth,dtype=bool))
    data.update(calc_edges=True)
    return link(name,data)


def ground(folder=WORK,span=16.,outside=False):
    data=np.fromfile(folder/'ground.bin','<f4').reshape(513,513,6)
    y,x=np.mgrid[:513,:513]
    xyz=np.stack(((x/512.-.5)*span,(.5-y/512.)*span,data[:,:,0]),-1)
    ids=np.arange(513*513,dtype='i').reshape(513,513)[:-1,:-1].ravel()
    if outside:
        ids=ids[~((ids%513>=128)&(ids%513<384)&(ids//513>=128)&(ids//513<384))]
    tri=(ids[:,None]+np.array([0,513,514,0,514,1])).reshape(-1,3)
    shape=geometry('Deformed terrain',xyz,tri)
    uv=shape.data.uv_layers.new(name="Surface")
    a=xyz.reshape(-1,3)[tri.ravel(),:2]/span+.5
    uv.data.foreach_set('uv',np.ascontiguousarray(a,dtype='f').ravel())
    mat=bpy.data.materials.new('Soil')
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    edge=mat.node_tree.links.new
    output=nodes.get('Principled BSDF')
    for file,pin in [('albedo','Base Color'),('normal','Normal'),('rough','Roughness')]:
        tex=nodes.new('ShaderNodeTexImage')
        tex.image=bpy.data.images.load(str(folder/(file+'.png')))
        if file!='albedo': tex.image.colorspace_settings.name='Non-Color'
        if file=='normal':
            nm=nodes.new('ShaderNodeNormalMap')
            nm.inputs['Strength'].default_value=.97
            edge(tex.outputs['Color'],nm.inputs['Color'])
            edge(nm.outputs['Normal'],output.inputs[pin])
        else: edge(tex.outputs['Color'],output.inputs[pin])
    shape.data.materials.append(mat)
    return shape


def debris(motion=None,winter=False):
    poses=np.fromfile(WORK/'chips.bin','<f4').reshape(-1,5,3)
    base=np.fromfile(WORK/'stone.bin','<f4').reshape(-1,3)
    faces=np.fromfile(WORK/'faces.bin','<i4').reshape(-1,3)[:,::-1]
    points=[];triangles=[];colors=[]
    moved={} if not motion else {k[0]:k for k in motion}
    hops=[]
    for i,t in enumerate(poses):
        seed=(i*.618034)%1
        v=base.copy()
        jag=np.sin(np.round(v*90)*.011@np.array([11.17,6.51,13.38])+seed*15)
        v*=1.+.135*jag[:,None]
        v[:,1]+=.071*np.sin(v[:,0]*8.8+seed*19.)+.067*v[:,2]
        if i in moved:
            cue=moved[i]
            finish=np.float32(cue[5:]).reshape(4,3)
            delta=np.float32(cue[2:5])
            assert np.max(abs(finish[0]+delta-t[0]))<.0002
            hops.append((i,v@finish[1:],finish[0],delta,-1.-cue[1]))
        v=v@t[1:4]+t[0]
        points.append(v[:,[0,2,1]]*[1.,-1.,1.])
        triangles.append(faces+len(base)*i)
        tint=t[4]*.22+np.array([.65,.72,.82])*1.33 if winter else t[4]
        colors.extend([[*tint,1.]]*len(v))
    shape=geometry('Loose clods',np.vstack(points),np.vstack(triangles),winter)
    ca=shape.data.color_attributes.new(name='Pigment',type='FLOAT_COLOR',domain='POINT')
    ca.data.foreach_set('color',np.asarray(colors,dtype='f').ravel())
    mat=bpy.data.materials.new('Clod finish')
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    edge=mat.node_tree.links.new
    output=nodes.get('Principled BSDF')
    output.inputs['Roughness'].default_value=.91
    ink=nodes.new('ShaderNodeVertexColor')
    ink.layer_name='Pigment'
    mult=nodes.new('ShaderNodeMixRGB')
    mult.blend_type='MULTIPLY'
    mult.inputs[0].default_value=.82
    edge(ink.outputs['Color'],mult.inputs[1])
    noise=nodes.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value=73
    noise.inputs['Detail'].default_value=5
    coord=nodes.new('ShaderNodeTexCoord')
    edge(coord.outputs['Object'],noise.inputs['Vector'])
    edge(noise.outputs[0],mult.inputs[2])
    edge(mult.outputs[0],output.inputs['Base Color'])
    bump=nodes.new('ShaderNodeBump')
    bump.inputs['Distance'].default_value=.004 if winter else .015
    bump.inputs['Strength'].default_value=.73
    edge(noise.outputs[0],bump.inputs['Height'])
    edge(bump.outputs['Normal'],output.inputs['Normal'])
    shape.data.materials.append(mat)
    if motion is None: return
    stack=np.array(points,dtype='f')
    def jostle(clock):
        for i,offset,center,delta,born in hops:
            if clock<born: continue
            life=min(.33,max(.11,.107+.47*float(np.linalg.norm(delta))))
            t=min(1.,(clock-born)/life)
            left=1.-t
            v=center+delta*left*left+offset*(1.+.388889*left*left)
            v[:,1]+=(.14+life*.31)*t*left
            stack[i]=v[:,[0,2,1]]*[1.,-1.,1.]
        shape.data.vertices.foreach_set('co',stack.ravel())
        shape.data.update()
    return jostle


def pose(obj,aim,yaw,elev,dist):
    target=Vector(aim)
    off=Vector((cos(yaw)*cos(elev),sin(yaw)*cos(elev),sin(elev)))
    obj.location=target+dist*off
    obj.rotation_euler=(-off).to_track_quat('-Z','Y').to_euler()


def lens(i):
    camera.data.type='PERSP'
    camera.data.sensor_width=36.
    if i<48:
        u=i/47
        r=24.
        pose(camera,(0.,0.,-.2),-1.57+.12*u,1.52-.41*u,r)
        wide=15.4-3.2*u
    elif i<112:
        u=(i-48)/63
        r=22.
        pose(camera,(.47,-.64,-.18),-.94+.62*u,.61-.147*u,r)
        wide=9.18-1.58*u
    else:
        u=(i-112)/55
        r=8.4
        pose(camera,(3.25-u*.98,-1.15-u*1.85,.02),-.32-.52*u,.354+.11*u,r)
        wide=3.26+.71*u
    camera.data.lens=r*camera.data.sensor_width/wide


if __name__=='__main__':
    ground()
    debris()
    sun=link('Warm sun',bpy.data.lights.new('Sun','SUN'))
    sun.data.energy=4.26
    sun.data.angle=.061
    sun.data.color=(1.,.82,.62)
    pose(sun,(0,0,0),-2.74,.51,10.)
    camera=link('Inspection',bpy.data.cameras.new('Glass'))
    scene.camera=camera
    frames=list(range(168)) if 'film' in ARGS else [int(a) for a in ARGS] or [0,47,78,111,118,160]
    for i in frames:
        out=WORK/('soil%03d.png'%i)
        if 'resume' in ARGS and out.exists(): continue
        started=time.perf_counter()
        lens(i)
        scene.render.filepath=str(out)
        bpy.ops.render.render(write_still=True)
        print('Saved frame',i,round(time.perf_counter()-started,2),flush=True)

    if 'film' in ARGS:
        dest=ROOT/'.work/cards'
        dest.mkdir(parents=True,exist_ok=True)
        ffmpeg=next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
        result=dest/'Crater-study.mp4'
        tmp=dest/'pending-Crater.mp4'
        subprocess.run([str(ffmpeg),'-v','error','-y','-framerate','24','-i',str(WORK/'soil%03d.png'),
                        '-frames:v',str(len(frames)),'-vf','format=yuv420p','-c:v','libx264','-crf','16',
                        '-preset','slow','-threads','8','-movflags','faststart',str(tmp)],
                       check=True,cwd=ROOT,creationflags=subprocess.CREATE_NO_WINDOW)
        tmp.replace(result)
        print('Completed',result)

