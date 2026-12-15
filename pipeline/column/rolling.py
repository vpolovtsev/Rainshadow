"""[FICTIONAL] Moving sheet-metal study using recorded in-engine wheel and
body transforms, a CPU camera and offline lighting. Use Blender background
mode with -- panels plus frame numbers, film [resume], or pack.
"""
from pathlib import Path
import json,sys,importlib.util,time,subprocess
import bpy,numpy as np
from mathutils import Matrix
sys.path.insert(0,str(Path(__file__).resolve().parent))
import studio as stage

root=stage.ROOT
work=stage.FOLDER
assert work.name=='panels'
land=stage.land
scene=stage.scene
args=stage.args
poses=json.loads((work/'poses.json').read_text())
models=[json.loads((work/f'pose{k}.json').read_text())['parts'] for k in range(5)]
M=np.array([[1.,0.,0.],[0.,0.,-1.],[0.,1.,0.]])
base=np.array(stage.DATA[0]['base'])
path=work/'Damaged.oso'
if path.exists() and path.stat().st_mtime<(work/'Damaged.osl').stat().st_mtime:
    path.unlink()

def matrix(frame):
    m=np.asarray(frame).reshape(4,3)
    result=np.eye(4)
    result[:3,:3]=M@m[:3].T@M.T
    result[:3,3]=M@(m[3]-base)
    return result

def ease(lo,hi,values):
    u=np.clip((values-lo)/(hi-lo),0.,1.)
    return u*u*(3.-2.*u)

def contact(obj,pose,raw):
    # [FICTIONAL] The road-up axis is constant in the carriage and rotates
    # in wheel space. Refit to the actual transform on every exported frame.
    rest=np.empty(3*len(obj.data.vertices),dtype='f')
    obj.data.attributes['Local'].data.foreach_get('vector',rest)
    p=rest.reshape(-1,3)
    basis=np.asarray(raw).reshape(4,3)[:3]
    normal=(basis@pose['up'])[1:]
    normal/=np.linalg.norm(normal)
    lateral=np.array([-normal[1],normal[0]])
    burnt=ease(.47,1.,stage.DATA[pose['k']]['loss'])
    flat=ease(.79,.995,burnt)
    limit=.953-.131*flat
    distance=-(p[:,1:]@normal)
    load=ease(.66,limit,distance)
    rubber=ease(.62,.88,np.linalg.norm(p[:,1:],axis=1))
    correction=(p[:,1:]@lateral)*.24*load*flat*rubber
    p[:,1:]+=normal*np.maximum(0.,distance-limit)[:,None]+lateral*correction[:,None]
    p[:,0]*=1.+(.067+.31*flat*rubber)*load
    assert np.max(-p[:,1:]@normal)<=limit+.00005
    obj.data.vertices.foreach_set('co',np.ascontiguousarray(p@M.T,dtype='f').ravel())
    obj.data.update()

def apply(pose,items):
    k=pose['k']
    body=matrix(pose['body'])
    wheels=iter(pose['wheels'])
    for ob,part in zip(items,models[k]):
        if part['type']=='tyre':
            raw=next(wheels)
            xform=matrix(raw)
            contact(ob,pose,raw)
        elif 'loose' in part: xform=matrix(pose['loose'][part['loose']])
        else: xform=body
        ob.matrix_world=Matrix(xform.tolist())
    assert next(wheels,None) is None
    return body

def view(camera,i,body):
    if i<96:
        u=i/95.
        panel=np.array(stage.DATA[1]['marks'][0][:3])
        origin=panel.copy()
        origin[0]-=.71*(1.-u)
        origin[1]-=.18*(1.-u)
        origin[2]+=.56*(1.-u)
        angle=-.686+.98*u
        elevation=.258-.149*u
        width=5.68-3.67*u
        radius=7.73-2.6*u
    elif i<144:
        u=(i-96)/47.
        origin=np.array(stage.DATA[2]['marks'][0][:3])
        origin[0]-=.092
        origin[2]+=.179*(u-.5)
        angle=-.75+u*.722
        elevation=.157-.23*u
        width=1.236-.271*u
        radius=3.17
    elif i<228:
        u=(i-144)/83.
        origin=np.array(stage.DATA[3]['marks'][0][:3])
        origin[0]-=.151
        origin[1]-=.11*(1.-u)
        origin[2]+=.71*u-.63
        angle=-.91+.79*u
        elevation=.213-.127*u
        width=4.35-2.84*u
        radius=7.36-3.14*u
    else:
        u=(i-228)/59.
        origin=np.array(stage.DATA[4]['marks'][0][:3])
        origin[0]-=.188
        origin[1]-=.13
        origin[2]-=.45*u
        angle=-.13-.57*u
        elevation=.071+.241*u
        width=1.63+3.02*u
        radius=5.23+3.53*u
    aim=body[:3,:3]@(M@origin)+body[:3,3]
    yaw=np.arctan2(body[1,0],body[0,0])+angle
    land.pose(camera,aim,yaw,elevation,radius)
    camera.data.sensor_width=36.
    camera.data.lens=36.*radius/width
    camera.data.dof.use_dof=True
    camera.data.dof.focus_distance=radius
    camera.data.dof.aperture_fstop=9.1 if i>=96 else 6.3

def horizon():
    # [FICTIONAL] Match the terrain beyond the two close meshes. Sample the
    # road mask with the same height grid, then soften detail toward the sky.
    grid=np.fromfile(work/'horizon.bin','<f4').reshape(321,321,2)
    y,x=np.mgrid[:321,:321]
    xyz=np.stack((x-160,160-y,grid[:,:,0]),-1)
    ids=np.arange(321*321,dtype='i').reshape(321,321)[:-1,:-1].ravel()
    ids=ids[~((ids%321>=144)&(ids%321<176)&(ids//321>=144)&(ids//321<176))]
    faces=(ids[:,None]+np.array([0,321,322,0,322,1])).reshape(-1,3)
    obj=land.geometry('Headlands',xyz,faces)
    road=grid[:,:,1:2]
    distance=np.hypot(x-160,y-160)
    patch=np.clip(.48+.24*np.cos(.56*x+.21*y)+.19*np.cos(.13*x-.16*y)+.13*np.sin(.9*x),0.,1.)[:,:,None]
    grain=np.array([.059,.063,.034])+np.array([.087,.085,.034])*patch
    rgb=grain*(1.-road)+np.array([.215,.162,.107])*road
    haze=np.minimum(.74,.0049*np.maximum(0.,distance-18.))[:,:,None]
    rgba=np.ones((321,321,4),'f')
    rgba[:,:,:3]=rgb*(1.-haze)+np.array([.43,.491,.517])*haze
    layer=obj.data.color_attributes.new(name='Distance',type='FLOAT_COLOR',domain='POINT')
    layer.data.foreach_set('color',rgba.ravel())
    mat=bpy.data.materials.new('Far grass')
    mat.use_nodes=True
    shader=mat.node_tree.nodes['Principled BSDF']
    color=mat.node_tree.nodes.new('ShaderNodeVertexColor')
    color.layer_name='Distance'
    noise=mat.node_tree.nodes.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value=318.
    noise.inputs['Detail'].default_value=4.
    noise.inputs['Roughness'].default_value=.629
    variation=mat.node_tree.nodes.new('ShaderNodeMixRGB')
    variation.blend_type='MULTIPLY'
    variation.inputs[0].default_value=.58
    mat.node_tree.links.new(color.outputs[0],variation.inputs[1])
    mat.node_tree.links.new(noise.outputs[0],variation.inputs[2])
    mat.node_tree.links.new(variation.outputs[0],shader.inputs['Base Color'])
    shader.inputs['Roughness'].default_value=.91
    obj.data.materials.append(mat)
    return grid

def tree_line(verge):
    # [FICTIONAL] Break the horizon with a few stands. Use game originals,
    # including their branch and canopy UVs. Instances share one mesh per
    # plant, and all roots start just below the sampled ground surface.
    grid=np.fromfile(land.WORK/'wide/ground.bin','<f4').reshape(513,513,6)
    rng=np.random.default_rng(917)
    textures={}
    meshes={}
    def tree(name):
        if name in meshes:
            return land.link(name,meshes[name])
        vertices,indices,tex,slots,colors=verge.read(work/(name+'.mesh'))
        faces=indices[:,::-1]
        ob=land.geometry(name,vertices@M.T,faces)
        uv=ob.data.uv_layers.new(name='Branches')
        coords=tex[faces.ravel()]
        coords[:,1]=1.-coords[:,1]
        uv.data.foreach_set('uv',np.ascontiguousarray(coords,dtype='f').ravel())
        light=colors.copy()
        light[:,:3]=np.clip(light[:,:3]*.542+.224,.15,.93)*[.94,.92,.73]
        light[:,3]=1.
        ca=ob.data.color_attributes.new(name='Age',type='FLOAT_COLOR',domain='POINT')
        ca.data.foreach_set('color',light.ravel())
        slots,index=np.unique(slots[faces[:,0],0].round().astype(int),return_inverse=True)
        for tile in slots:
            if tile not in textures: textures[tile]=verge.surface(work,int(tile))
            ob.data.materials.append(textures[tile])
        ob.data.polygons.foreach_set('material_index',np.ascontiguousarray(index,dtype='i'))
        meshes[name]=ob.data
        return ob
    far=horizon()
    for j in range(23):
        a=(j/22.)*2.38+1.097
        radial=rng.uniform(10.1,14.75)/max(abs(np.cos(a)),abs(np.sin(a)))
        x,y=radial*np.cos(a),radial*np.sin(a)
        z=verge.sample(grid,np.array([x]),np.array([y]),16.)[0,0]
        name=rng.choice(['alder','lime','hedge','oak','fir'],p=[.22,.12,.31,.26,.09])
        obj=tree(name)
        obj.location=(x,y,z-.22)
        obj.rotation_euler[2]=rng.uniform(0.,2.*np.pi)
        s=rng.uniform(.75,1.22)
        obj.scale=(s,s,s*rng.uniform(.82,1.1))
    for j in range(18):
        a=rng.uniform(1.22,3.32)
        radial=rng.uniform(14.25,15.76)/max(abs(np.cos(a)),abs(np.sin(a)))
        x,y=radial*np.cos(a),radial*np.sin(a)
        z=far[160-round(y),160+round(x),0]
        obj=tree('hedge' if j%3 else 'oak')
        obj.location=(x,y,z-.22)
        obj.rotation_euler[2]=rng.uniform(0.,2.*np.pi)
        s=rng.uniform(.62,1.05)
        obj.scale=(s,s,s*.8)
    for n in range(44):
        a=rng.uniform(1.,3.6)
        r=rng.uniform(27.,71.)
        x,y=r*np.cos(a),r*np.sin(a)
        z=far[160-round(y),160+round(x),0]
        obj=tree(rng.choice(['oak','fir','alder','lime']))
        obj.location=(x,y,z-.24)
        obj.rotation_euler[2]=rng.uniform(0.,2.*np.pi)
        s=rng.uniform(.76,1.38)
        obj.scale=(s,s,s)


def review(frames):
    scene.cycles.samples=8 if 'draft' in args else 22
    scene.cycles.adaptive_threshold=.089 if 'draft' in args else .052
    scene.render.resolution_percentage=75 if 'draft' in args else 100
    camera=land.link('Following lens',bpy.data.cameras.new('Tracking'))
    scene.camera=camera
    sun=land.link('Afternoon light',bpy.data.lights.new('Sun','SUN'))
    sun.data.energy=4.12
    sun.data.color=(1.,.845,.703)
    sun.data.angle=.061
    land.pose(sun,(0,0,0),.39,.651,10.)
    if (root/'assets/sky/clouds.hdr').exists():
        nodes=scene.world.node_tree
        sky=nodes.nodes.new('ShaderNodeTexEnvironment')
        sky.image=bpy.data.images.load(str(root/'assets/sky/clouds.hdr'))
        nodes.links.new(sky.outputs[0],nodes.nodes['Background'].inputs[0])
        nodes.nodes['Background'].inputs['Strength'].default_value=.837
    land.ground(land.WORK/'wide',32.,True)
    land.ground()
    land.debris()
    spec=importlib.util.spec_from_file_location('tufts',root/'pipeline/terrain/tufts.py')
    verge=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(verge)
    grasses=verge.verge(land,work.parent/'prints',wide=True)
    grasses(np.zeros((513,513,4),'f'))
    tree_line(verge)
    current=-1
    items=[]
    for i in frames:
        target=work/(('draft' if 'draft' in args else 'panel')+('%03d.png'%i))
        if 'resume' in args and target.exists(): continue
        tick=time.perf_counter()
        pose=poses[i]
        if pose['k']!=current:
            for ob in items: bpy.data.objects.remove(ob,do_unlink=True)
            current=pose['k']
            items=stage.pose_model(current)
        view(camera,i,apply(pose,items))
        scene.render.filepath=str(target)
        bpy.ops.render.render(write_still=True)
        print('Frame',i,'elapsed',round(time.perf_counter()-tick,3),flush=True)

def pack():
    assert len(poses)==288
    assert all((work/('panel%03d.png'%i)).exists() for i in range(288))
    ffmpeg=next((root/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    dest=work.parent/'Panel-study.mp4'
    tmp=work.parent/'pending-Panel.mp4'
    subprocess.run([str(ffmpeg),'-v','error','-y','-framerate','24','-i',str(work/'panel%03d.png'),
                    '-frames:v','288','-vf','format=yuv420p','-c:v','libx264','-crf','15',
                    '-preset','slow','-threads','8','-movflags','faststart',str(tmp)],check=True,cwd=root,
                    creationflags=subprocess.CREATE_NO_WINDOW)
    tmp.replace(dest)
    print('Completed',dest)

if __name__=='__main__':
    if 'pack' in args: pack()
    elif 'film' in args:
        if 'door' in args: review(range(144))
        elif 'truck' in args: review(range(144,288))
        else: review(range(288))
    else: review(int(a) for a in args if a.isdigit())
