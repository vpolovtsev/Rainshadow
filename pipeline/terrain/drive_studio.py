"""[FICTIONAL] Offline replay of two game vehicles, local terrain pressure and
steering. Run after passage.gd, terrain/paint.py and the vehicle coating bake.
"""
from pathlib import Path
import sys,time,subprocess,importlib.util,json
import numpy as np
import bpy
from mathutils import Matrix

HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('coating',HERE.parent/'column/studio.py')
coat=importlib.util.module_from_spec(spec)
spec.loader.exec_module(coat)
botany=importlib.util.spec_from_file_location('tufts',HERE/'tufts.py')
grass=importlib.util.module_from_spec(botany)
botany.loader.exec_module(grass)
land=coat.land
scene=land.scene
WORK=land.ROOT/'.work/cards/prints'
ARGS=land.ARGS
scene.cycles.samples=14
scene.cycles.max_bounces=2
scene.cycles.adaptive_threshold=.046
scene.view_settings.exposure=.32
SHOTS=180
XFORM=np.float32([[1,0,0],[0,0,1],[0,-1,0]])
UV=np.arange(513,dtype='f')*24./32.-.5
PX=np.floor(UV).astype('i')%384
FX=np.float32(UV-np.floor(UV))[:,None]
IX=(PX+1)%384


def plane_contact(key):
    # A texel is a sample at its center. Match the terrain's linear sampler
    # across page boundaries. Outside the clip, stop at the perimeter.
    source=np.fromfile(WORK/(key+'.bin'),'u1').reshape(384,384,4)/np.float32(255.)
    cols=(1.-FX)*source[:,PX]+FX*source[:,IX]
    result=(1.-FX[:,None])*cols[PX]+FX[:,None]*cols[IX]
    result[0]=result[-1]=0.
    result[:,0]=result[:,-1]=0.
    return result


def damp(shape):
    mat=shape.data.materials[0]
    nodes=mat.node_tree.nodes
    link=mat.node_tree.links.new
    bsdf=nodes['Principled BSDF']
    adjust=nodes.new('ShaderNodeMixRGB')
    adjust.blend_type='MULTIPLY'
    adjust.inputs[0].default_value=1.
    link(bsdf.inputs['Base Color'].links[0].from_socket,adjust.inputs[1])
    adjust.inputs[2].default_value=(.66,.68,.72,1.)
    link(adjust.outputs[0],bsdf.inputs['Base Color'])
    dull=nodes.new('ShaderNodeMath')
    dull.operation='MULTIPLY_ADD'
    link(bsdf.inputs['Roughness'].links[0].from_socket,dull.inputs[0])
    dull.inputs[1].default_value=.41
    dull.inputs[2].default_value=.32
    link(dull.outputs[0],bsdf.inputs['Roughness'])
    return adjust,dull


def humid():
    damp(land.ground(land.WORK/'wide',32.,True))
    shape=land.ground()
    adjust,dull=damp(shape)
    start=np.empty((513*513,3),'f')
    shape.data.vertices.foreach_get('co',start.ravel())
    grid=start.reshape(513,513,3)
    for side in (grid[0],grid[-1],grid[:,0],grid[:,-1]):
        side[1::2,2]=.5*(side[:-1:2,2]+side[2::2,2])
    attr=shape.data.color_attributes.new(name='Soft',type='FLOAT_COLOR',domain='POINT')
    mat=shape.data.materials[0]
    nodes=mat.node_tree.nodes
    link=mat.node_tree.links.new
    bsdf=nodes['Principled BSDF']
    wet=nodes.new('ShaderNodeVertexColor')
    wet.layer_name='Soft'
    speck=nodes.new('ShaderNodeTexImage')
    tile=bpy.data.images.new('Clay',1024,1024,alpha=True,float_buffer=False)
    tile.colorspace_settings.name='Non-Color'
    tile.alpha_mode='CHANNEL_PACKED'
    raw=np.fromfile(land.ROOT/'assets/terrain/rut_grain.bin','u1').reshape(1024,1024,4)
    tile.pixels.foreach_set(np.ascontiguousarray(raw[::-1]/255.,'f').ravel())
    tile.update()
    speck.image=tile
    coord=nodes.new('ShaderNodeTexCoord')
    scale=nodes.new('ShaderNodeVectorMath')
    scale.operation='SCALE'
    scale.inputs['Scale'].default_value=16./1.74
    link(coord.outputs['UV'],scale.inputs[0])
    link(scale.outputs[0],speck.inputs[0])
    stain=nodes.new('ShaderNodeMixRGB')
    link(wet.outputs['Alpha'],stain.inputs[0])
    link(adjust.outputs[0],stain.inputs[1])
    link(wet.outputs['Color'],stain.inputs[2])
    link(stain.outputs[0],bsdf.inputs['Base Color'])
    contact=nodes.new('ShaderNodeMath')
    contact.operation='MULTIPLY_ADD'
    contact.inputs[1].default_value=-.21
    link(dull.outputs[0],contact.inputs[2])
    link(wet.outputs['Alpha'],contact.inputs[0])
    link(contact.outputs[0],bsdf.inputs['Roughness'])
    chip=nodes.new('ShaderNodeBump')
    chip.inputs['Distance'].default_value=.0037
    link(chip.inputs['Normal'],bsdf.inputs['Normal'].links[0].from_socket)
    link(wet.outputs['Alpha'],chip.inputs['Strength'])
    grey=nodes.new('ShaderNodeSeparateColor')
    link(speck.outputs[0],grey.inputs[0])
    link(grey.outputs[2],chip.inputs['Height'])
    link(chip.outputs[0],bsdf.inputs['Normal'])
    roots=grass.verge(land,WORK)
    def stamp(key):
        grid=plane_contact(key)
        roots(grid)
        bed,rim,tread,scuff=grid.reshape(-1,4).T
        vertices=start.copy()
        vertices[:,2]+=.024*rim-.062*bed
        color=np.column_stack((.074+.052*rim,.037+.041*rim,.021+.034*rim))
        color*=1.-.77*tread[:,None]
        soft=np.column_stack((color,np.clip(1.23*scuff+1.07*rim,0.,1.)))
        attr.data.foreach_set('color',np.ascontiguousarray(soft,'f').ravel())
        shape.data.vertices.foreach_set('co',vertices.ravel())
        shape.data.update()
    return stamp


def smooth(a,b,p):
    q=np.clip((p-a)/(b-a),0.,1.)
    return q*q*(3.-2.*q)


def pose(values,base):
    m=np.asarray(values,'f').reshape(4,3).copy()
    m[3]-=base
    xyz=m@XFORM
    return Matrix(np.vstack((xyz.T,[0.,0.,0.,1.])).tolist())


def rolling(original,world,up):
    axis=(np.array(world).reshape(4,3)[:3]@up)[1:]
    axis/=np.linalg.norm(axis)
    p=original.copy()
    x=-p[:,1:]@axis
    p[:,1:]+=np.maximum(x-.953,0.)[:,None]*axis
    p[:,0]*=1.+.067*smooth(.66,.953,x)
    return p


def tread(cfg,frame,original,normals,contour):
    # Sample the two closed loops at the independent wheel travel clocks.
    # A single batch puts the running height on each individual pad vertex.
    count=cfg['count']//2
    length=len(contour)
    phases=np.arange(count,dtype='f')/count
    scales=np.float32([cfg['pad'][0],1.,cfg['pad'][1]])
    points=original*scales
    residue=normals/scales
    s=np.empty(7,'f')
    s[::2]=cfg['primary']
    s[1::2]=cfg['middle']
    geometry=[]
    directions=[]
    for side in range(2):
        address=(phases+frame['scroll'][side])*length-.5
        index=np.floor(address).astype('i')
        w=(address-index)[:,None]
        v=(1.-w)*contour[index%length]+w*contour[(index+1)%length]
        tangents=v[:,2:4]/np.linalg.norm(v[:,2:4],axis=1,keepdims=True)
        dy=tangents[:,1,None]
        dz=tangents[:,0,None]
        y=v[:,1,None]+points[None,:,2]*dy+points[None,:,1]*dz
        z=v[:,0,None]+points[None,:,2]*dz-points[None,:,1]*dy
        h=np.empty(7,'f')
        h[::2]=frame['lift'][side]
        h[1::2]=frame['inset'][side]
        y+=np.interp(z,s,h)*(1.-smooth(.42,1.05,y))
        x=np.broadcast_to(points[None,:,0]+(1 if side else -1)*cfg['span'],y.shape)
        ny=residue[None,:,2]*dy+residue[None,:,1]*dz
        nz=residue[None,:,2]*dz-residue[None,:,1]*dy
        geometry.append(np.stack((x,y,z),axis=2).reshape(-1,3))
        directions.append(np.stack((np.broadcast_to(residue[None,:,0],ny.shape),ny,nz),axis=2).reshape(-1,3))
    norm=np.vstack(directions)
    norm/=np.maximum(1.e-6,np.linalg.norm(norm,axis=1,keepdims=True))
    return np.vstack(geometry),norm


class Vehicle:
    def __init__(self,key):
        self.key=key
        self.info=cfg=json.loads((WORK/(key+'-motion.json')).read_text())
        self.base=np.asarray(cfg['base'],'f')
        self.mesh=[]
        meta=json.loads((WORK/(key+'.json')).read_text())
        blob=(WORK/(key+'.raw')).read_bytes()
        self.belt='pad' in cfg
        if self.belt:
            self.curve=np.fromfile(WORK/'curve.bin','<f4').reshape(-1,4)
        for i,part in enumerate(meta['parts'][:cfg['first']+cfg['hubs']+int(self.belt)]):
            def get(name,n,kind='<f4'):
                start,size=meta['arrays'][int(part[name])]
                return np.frombuffer(blob,dtype=kind,offset=start,count=size//4).reshape(-1,n)
            points=get('vertices',3)
            n=get('normal',3)
            faces=(get('i',3,'<i4') if 'i' in part else np.arange(len(n)).reshape(-1,3))[:,::-1]
            colors=get('c',4).copy() if 'c' in part else np.ones((len(points),4),'f')
            mode=part['type']
            uv=get('uv',2) if 'uv' in part else np.zeros((len(points),2),'f')
            if mode=='finish':
                colors[:,:3]*=np.clip(np.array(part['tint'])*2.6+.57,.4,1.56)
            label='body'
            if mode=='tyre':
                label='wheel'
                colors[:,:3]=colors[:,:3]*.59+np.float32([.018,.012,.007])
            if i==cfg['first']+cfg['hubs']:
                label='track'
                count=cfg['count']
                faces=(faces[None,:,:]+np.arange(count)[:,None,None]*len(points)).reshape(-1,3)
                colors=np.tile(colors,(count,1))
                xyz,nrm=tread(cfg,cfg['frames'][0],points,n,self.curve)
            else:
                xyz,nrm=points,n
            obj=land.geometry(label,xyz,faces)
            obj.data.normals_split_custom_set_from_vertices(nrm)
            tint=obj.data.color_attributes.new(name='Tint',type='FLOAT_COLOR',domain='POINT')
            tint.data.foreach_set('color',np.ascontiguousarray(colors,dtype='f').ravel())
            if label=='body':
                coat.assign(obj,'UV0',np.c_[uv,np.zeros(len(uv))])
                coat.assign(obj,'Facing',n)
                coat.assign(obj,'Local',points)
                coords=uv[faces.ravel()]
                coords[:,1]=1.-coords[:,1]
                layer=obj.data.uv_layers.new(name='Body')
                layer.data.foreach_set('uv',np.ascontiguousarray(coords,dtype='f').ravel())
            mat=coat.surface(part,coat.DATA[0])
            bsdf=mat.node_tree.nodes['Principled BSDF']
            if label!='body':
                bsdf.inputs['Roughness'].default_value=.47
                bsdf.inputs['Metallic'].default_value=.33 if label=='track' else .114
            bsdf.inputs['Coat Weight'].default_value=.19
            bsdf.inputs['Coat Roughness'].default_value=.24
            obj.data.materials.append(mat)
            self.mesh.append((obj,label,points,n))

    def position(self,k):
        cfg=self.info
        f=cfg['frames'][min(k,len(cfg['frames'])-1)]
        for j,(obj,name,points,normals) in enumerate(self.mesh):
            world=f['body']
            if name=='track':
                xyz,n=tread(cfg,f,points,normals,self.curve)
                world=f['belt']
                obj.data.vertices.foreach_set('co',np.ascontiguousarray(xyz,'f').ravel())
                obj.data.update()
                obj.data.normals_split_custom_set_from_vertices(n)
            elif name=='wheel':
                world=f['wheels'][j-cfg['first']]
                if not self.belt:
                    xyz=rolling(points,world,f['up'])
                    obj.data.vertices.foreach_set('co',np.ascontiguousarray(xyz,'f').ravel())
                    obj.data.update()
            obj.matrix_world=pose(world,self.base)
        return (np.float32(f['body'][-3:])-self.base)@XFORM,self.key+'_%02d'%f['print']

    def close(self):
        for obj,*_ in self.mesh:
            mesh=obj.data
            bpy.data.objects.remove(obj,do_unlink=True)
            bpy.data.meshes.remove(mesh)


def lens(cam,k,root,tracks):
    x,y,z=root
    if k<66:
        u=k/65.
        aim=(x+(.68 if tracks else .15),y-.22,1.16)
        yaw=-1.18-.83*u
        angle=.77-.077*u
        width=(12.7 if tracks else 8.8)-.64*u
    elif k<119:
        u=(k-66)/52.
        aim=(x-(2.05 if tracks else 1.85),y-(1.02 if tracks else .76),max(.32,z+.49))
        yaw=-2.02-.47*u
        angle=.49-.15*u
        width=(4.84 if tracks else 3.48)+.39*u
    else:
        u=(k-119)/60.
        px=-4.82+2.43*u
        aim=(px,3.412+.028*px*px+(1.43 if tracks else .92)*u,.055)
        yaw=-1.43-1.23*u
        angle=1.26-.77*u
        width=(5.47 if tracks else 4.05)-.71*u
    camera_distance=34. if k<66 else 16.
    land.pose(cam,aim,yaw,angle,camera_distance)
    cam.data.sensor_width=36.
    cam.data.lens=36.*camera_distance/width


if __name__=='__main__':
    stamp=humid()
    land.debris()
    camera=land.link('Study',bpy.data.cameras.new('Sunlit field'))
    scene.camera=camera
    sun=land.link('Rainbreak',bpy.data.lights.new('Sun','SUN'))
    sun.data.energy=3.95
    sun.data.color=(1.,.876,.711)
    sun.data.angle=.127
    land.pose(sun,(0,0,0),-2.41,.58,10.)
    frames=range(2*SHOTS) if 'film' in ARGS else [int(a) for a in ARGS] or [4,51,85,113,143,172,186,236,266,298,324,357]
    car=None
    current=None
    pat=None
    for i in frames:
        file=WORK/('tread%03d.png'%i)
        if 'resume' in ARGS and file.exists(): continue
        start=time.perf_counter()
        if current!=i//SHOTS:
            if car: car.close()
            current=i//SHOTS
            car=Vehicle('run%d'%current)
        k=i%SHOTS
        loc,new=car.position(k)
        if pat!=new:
            stamp(new)
            pat=new
        lens(camera,k,loc,current)
        scene.render.filepath=str(file)
        bpy.ops.render.render(write_still=True)
        print('Saved print',i,round(time.perf_counter()-start,3),flush=True)
    if 'film' in ARGS:
        ffmpeg=next((land.ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
        dest=WORK.parent/'Tracks-study.mp4'
        tmp=WORK.parent/'pending-Tracks.mp4'
        subprocess.run([str(ffmpeg),'-v','error','-y','-framerate','24','-i',str(WORK/'tread%03d.png'),
                        '-frames:v',str(2*SHOTS),'-vf','format=yuv420p','-c:v','libx264','-crf','16',
                        '-preset','slow','-threads','8','-movflags','faststart',str(tmp)],check=True,cwd=land.ROOT,
                        creationflags=subprocess.CREATE_NO_WINDOW)
        tmp.replace(dest)
        print('Completed',dest)

