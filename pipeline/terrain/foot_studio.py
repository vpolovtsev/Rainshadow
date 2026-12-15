"""[FICTIONAL] Close terrain study using game poses, contacts and relief.

CPU only. Run after hike.gd and soles.py --poses / --sheets. Grass, lighting
and lens are staged. The two gait clips use the actual motion, time samples,
footprint textures and terrain pressure from the independent F4 walking test.
"""
from pathlib import Path
import json,time,sys,subprocess
import numpy as np
import bpy

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent/'cards')]
import studio as land
import tufts
from finish import surface

WORK=land.ROOT/'.work/cards/soles'
ARGS=land.ARGS
scene=land.scene
scene.cycles.samples=14
scene.cycles.max_bounces=2
scene.cycles.adaptive_threshold=.045
scene.view_settings.exposure=.25
ENDS=[0,204,348]
SIGN=np.float32([-1.,-1.,1.])


def pressure(key,origin):
    source=np.fromfile(WORK/(key+'.bin'),'u1').reshape(384,384,4)/np.float32(255.)
    def axis(f):
        pos=np.clip(np.arange(513)*.75-.5+f*24.-round(f*24.),0.,382.9999)
        coord=pos.astype('i')
        return coord,np.float32(pos-coord)[:,None]
    ix,u=axis(origin[0])
    iz,v=axis(origin[1])
    cols=(1.-u)*source[:,ix]+u*source[:,ix+1]
    field=(1.-v[:,None])*cols[iz]+v[:,None]*cols[iz+1]
    field[0]=field[-1]=0.
    field[:,0]=field[:,-1]=0.
    return field


def coating(shape,pace,trail,inner):
    mat=shape.data.materials[0]
    create=mat.node_tree.nodes.new
    link=mat.node_tree.links.new
    body=mat.node_tree.nodes['Principled BSDF']
    def feed(v,pin):
        if isinstance(v,(tuple,int,float)): pin.default_value=v
        else: link(v,pin)
    def op(kind,*values):
        node=create('ShaderNodeMath')
        node.operation=kind
        for i,v in enumerate(values): feed(v,node.inputs[i])
        return node.outputs[0]
    def mix(amount,base,other,kind='MIX'):
        node=create('ShaderNodeMixRGB')
        node.blend_type=kind
        for i,v in enumerate((amount,base,other)): feed(v,node.inputs[i])
        return node.outputs[0]
    def current(pin): return body.inputs[pin].links[0].from_socket
    coord=create('ShaderNodeTexCoord').outputs['Object']
    def noise(scale,depth):
        node=create('ShaderNodeTexNoise')
        node.inputs['Scale'].default_value=scale
        node.inputs['Detail'].default_value=depth
        link(coord,node.inputs[0])
        return node.outputs[0]
    fleck=noise(331. if pace else 189.,3.)
    coarse=noise(3.57,5.7)
    base=current('Base Color')
    rough=current('Roughness')
    normal=current('Normal')
    if pace:
        white=mix(coarse,(.48,.531,.58,1.),(.91,.939,.96,1.))
        base=mix(.93,base,white)
        rough=op('MULTIPLY_ADD',fleck,.24,.58)
        normal.node.inputs['Strength'].default_value=.27
    else:
        base=mix(1.,base,(.517,.453,.396,1.),'MULTIPLY')
        base=mix(.4,base,coarse,'MULTIPLY')
        rough=op('MULTIPLY_ADD',rough,.44,.183)
        normal.node.inputs['Strength'].default_value=.8
    def emboss(norm,height,relief):
        node=create('ShaderNodeBump')
        node.inputs['Distance'].default_value=relief
        link(height,node.inputs['Height'])
        link(norm,node.inputs['Normal'])
        return node.outputs['Normal']
    normal=emboss(normal,fleck,.00195 if pace else .0026)
    arrival=None
    if inner:
        a,b,offset=trail
        uv=create('ShaderNodeCombineXYZ')
        for index,vec,span,bias in ((0,(a,-b,0.),14.,.5),(1,(b,a,0.),2.,(.625-offset)*.5)):
            dot=create('ShaderNodeVectorMath')
            dot.operation='DOT_PRODUCT'
            link(coord,dot.inputs[0])
            dot.inputs[1].default_value=vec
            link(op('MULTIPLY_ADD',dot.outputs['Value'],1./span,bias),uv.inputs[index])
        stamp=create('ShaderNodeTexImage')
        stamp.image=bpy.data.images.load(str(WORK/('relief%d.png'%pace)),check_existing=True)
        stamp.image.colorspace_settings.name='Non-Color'
        stamp.extension='CLIP'
        link(uv.outputs[0],stamp.inputs['Vector'])
        mask=create('ShaderNodeSeparateColor')
        link(stamp.outputs[0],mask.inputs[0])
        arrival=create('ShaderNodeValue').outputs[0]
        show=op('GREATER_THAN',mask.outputs[2],arrival)
        bed=op('MULTIPLY',mask.outputs[0],show)
        edge=op('MULTIPLY',mask.outputs[1],show)
        tint=(.286,.375,.528,1.) if pace else (.041,.022,.009,1.)
        bank=(.90,.95,1.,1.) if pace else (.175,.103,.046,1.)
        base=mix(op('MULTIPLY',bed,.9 if pace else .81),base,tint)
        base=mix(op('MULTIPLY',edge,.76),base,bank)
        rough=op('MULTIPLY_ADD',bed,-.18,rough)
        normal=emboss(normal,op('MULTIPLY_ADD',bed,-1.,op('MULTIPLY',edge,.49)),.0124)
    link(base,body.inputs['Base Color'])
    link(rough,body.inputs['Roughness'])
    link(normal,body.inputs['Normal'])
    return arrival


def prepare(d,pace):
    trail=(*d['axis'],d['offset'])
    coating(land.ground(land.WORK/'wide',32.,True),pace,trail,False)
    shape=land.ground()
    frame=coating(shape,pace,trail,True)
    start=np.empty((513*513,3),'f')
    shape.data.vertices.foreach_get('co',start.ravel())
    grid=start.reshape(513,513,3)
    for side in (grid[0],grid[-1],grid[:,0],grid[:,-1]):
        side[1::2,2]=.5*(side[:-1:2,2]+side[2::2,2])
    roots=tufts.verge(land,WORK.parent/'prints',wide=True,trail=trail,winter=bool(pace))
    jostle=land.debris(d['moved'],bool(pace))
    def stamp(count):
        plane=pressure('step%d_%02d'%(pace,count),d['origin'])
        roots(plane)
        bed,rim=plane.reshape(-1,4).T[:2]
        vertices=start.copy()
        vertices[:,2]+=.024*rim-.062*bed
        shape.data.vertices.foreach_set('co',vertices.ravel())
        shape.data.update()
        frame.default_value=(20.5-count)/20.
    return stamp,jostle


def subject(model):
    tri=model['tri']
    obj=land.geometry('Walker',model['pos']*SIGN,tri)
    mesh=obj.data
    col=mesh.color_attributes.new(name='Tint',type='FLOAT_COLOR',domain='POINT')
    col.data.foreach_set('color',model['color'].astype('f').ravel())
    uv=mesh.uv_layers.new()
    uv.data.foreach_set('uv',model['uv'][tri].astype('f').ravel())
    for texture,roughness in json.loads(str(model['materials'])):
        mesh.materials.append(surface(texture,roughness,textile=True))
    mesh.polygons.foreach_set('material_index',model['mat'])
    return mesh


def lens(camera,d,i,pace):
    a,b=d['axis']
    x,z,h=d['motion'][i][:3]
    if i<(34 if pace else 56):
        u=i/(33. if pace else 55.)
        aim=(x+.2*a,-z-.2*b,.87+h)
        yaw=.17-.82*u
        elev=.34+.24*u
        width=4.15-.79*u
    elif i<(90 if pace else 136):
        lo,hi=(34,89) if pace else (56,135)
        u=(i-lo)/(hi-lo)
        aim=(x-.29*a,-z+.29*b,h+.217)
        yaw=-.64-.38*u
        elev=.42+.42*u
        width=1.83-.31*u
    else:
        lo,hi=(90,143) if pace else (136,203)
        u=(i-lo)/(hi-lo)
        v=d['steps'][-5 if pace else -6]
        end=d['steps'][-4]
        t=u*u*(3.-2.*u)
        ax=v[1]-.08+t*(end[1]-v[1]+.08)
        az=v[2]+.12+t*(end[2]-v[2]-.12)
        aim=(ax,-az,.007)
        yaw=-.89-.61*u
        elev=1.26-.62*u
        width=1.91-1.183*u
    dist=width*3.1
    land.pose(camera,aim,yaw,elev,dist)
    camera.data.sensor_width=36.
    camera.data.lens=36.*dist/width
    camera.data.dof.use_dof=True
    camera.data.dof.focus_distance=dist
    camera.data.dof.aperture_fstop=6.7 if width>1.6 else 12.


def batch(frames,pace):
    for obj in list(bpy.data.objects): bpy.data.objects.remove(obj,do_unlink=True)
    d=json.loads((WORK/('step%d.json'%pace)).read_text())
    stamp,jostle=prepare(d,pace)
    scene.view_settings.exposure=-.43 if pace else .32
    camera=land.link('Close approach',bpy.data.cameras.new('Lens'))
    scene.camera=camera
    sun=land.link('Shadows',bpy.data.lights.new('Sun','SUN'))
    sun.data.energy=3.25 if pace else 3.87
    sun.data.angle=.068 if pace else .105
    sun.data.color=(1.,.932,.856) if pace else (1.,.829,.628)
    land.pose(sun,(0,0,0),2.73,.38 if pace else .48,10.)
    walker=None
    previous=-1
    for frame in frames:
        i=frame-ENDS[pace]
        target=WORK/('sole%03d.png'%frame)
        if 'resume' in ARGS and target.exists(): continue
        started=time.monotonic()
        with np.load(WORK/('step%d-%03d.npz'%(pace,i))) as model:
            if walker is None: walker=subject(model)
            walker.vertices.foreach_set('co',np.ascontiguousarray(model['pos']*SIGN,'f').ravel())
            walker.update()
            walker.normals_split_custom_set_from_vertices((model['normal']*SIGN).tolist())
        contacts=d['motion'][i][4]
        if contacts!=previous:
            stamp(contacts)
            previous=contacts
        jostle(i/24.)
        lens(camera,d,i,pace)
        scene.render.filepath=str(target)
        bpy.ops.render.render(write_still=True)
        print('Frame',frame,'steps',contacts,'elapsed',round(time.monotonic()-started,2),flush=True)


def pack():
    assert all((WORK/('sole%03d.png'%i)).exists() for i in range(ENDS[2]))
    ffmpeg=next((land.ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    dest=WORK.parent/'Boots-study.mp4'
    tmp=WORK.parent/'pending-Boots.mp4'
    subprocess.run([str(ffmpeg),'-v','error','-y','-framerate','24','-i',str(WORK/'sole%03d.png'),
                    '-frames:v',str(ENDS[2]),'-vf','format=yuv420p','-c:v','libx264','-crf','16',
                    '-preset','slow','-threads','8','-movflags','faststart',str(tmp)],check=True,cwd=land.ROOT,
                    creationflags=subprocess.CREATE_NO_WINDOW)
    tmp.replace(dest)
    print('Completed',dest)


if __name__=='__main__':
    checks=[int(x) for x in ARGS if x.isdigit()]
    for pace,name in enumerate(['walk','jog']):
        frames=range(ENDS[pace],ENDS[pace+1])
        if name not in ARGS and 'film' not in ARGS:
            frames=[k for k in checks if k in frames]
        if frames: batch(frames,pace)
    if 'film' in ARGS or 'pack' in ARGS: pack()
