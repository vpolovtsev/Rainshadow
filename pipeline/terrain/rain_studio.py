"""[FICTIONAL] Offline light study of the F4 pool and its walker.

Use hike.gd -- pool and soles.py --poses --pool / --sheets --pool first.
The waterline comes from the same local survey. Use the shader's ripple
function on a dense normal grid, then light it with our overcast panorama.
Glass, sediment, grass, sky, camera and exposure are studio approximations.
"""
from pathlib import Path
import json,sys,subprocess,time
import bpy
import numpy as np

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import foot_studio as walk
from foot_studio import land,scene,ARGS

WORK=land.ROOT/'.work/cards/water'
walk.WORK=WORK
LANDING=180
END=384
RES=832
SPAN=5.18


def smooth(a,b,v):
    t=np.clip((v-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)


def humid_light():
    scene.cycles.samples=18
    scene.cycles.adaptive_threshold=.059
    scene.cycles.max_bounces=4
    scene.cycles.transmission_bounces=3
    scene.cycles.glossy_bounces=2
    scene.view_settings.exposure=.55
    world=scene.world.node_tree
    incoming=world.nodes.new('ShaderNodeTexEnvironment')
    incoming.image=bpy.data.images.load(str(land.ROOT/'assets/sky/clouds.hdr'),check_existing=True)
    sky=world.nodes['Background']
    world.links.new(incoming.outputs['Color'],sky.inputs['Color'])
    sky.inputs['Strength'].default_value=.78
    sun=land.link('Overcast',bpy.data.lights.new('Sun','SUN'))
    sun.data.energy=1.08
    sun.data.angle=.33
    sun.data.color=(.924,.93,1.)
    land.pose(sun,(0,0,0),2.963,.593,10.)
    camera=land.link('Foot and reflection',bpy.data.cameras.new('Lens'))
    scene.camera=camera
    return camera


def shower(x,y):
    # Spatially fixed phases and positions as in rainwater.gdshader.
    a=np.mod(np.floor(x)*.1071,1.)
    b=np.mod(np.floor(y)*.1193,1.)
    c=np.mod(np.floor(x)*.13391,1.)
    d=a*(b+31.73)+b*(c+31.73)+c*(a+31.73)
    a,b,c=a+d,b+d,c+d
    k=np.mod((a+b)*c,1.)
    j=np.mod((a+a)*b,1.)
    phase=np.mod((b+a)*a,1.)
    u=x%1.-.5+.35*(k-.5)
    v=y%1.-.5+.35*(j-.5)
    r=np.sqrt(u*u+v*v)
    rate=.91+.46*j
    scale=.095/np.maximum(r,.035)
    def sample(t):
        age=(phase+t*rate)%1.
        z=r-.49*age
        fall=(1.-smooth(.014,.142,abs(z)))*(1.-smooth(.095,.79,age))
        w=scale*np.sin(83.*z)*fall
        return u*w,v*w
    return sample


def ripples(origin):
    g=(np.arange(RES,dtype='f')+.5-RES*.5)*(SPAN/RES)
    x,z=np.meshgrid(g,-g)
    a,b=x+np.float32(origin[0]),z+np.float32(origin[1])
    nearby=shower(a*2.36,b*2.36)
    far=shower((a*.8+b*.6)*3.67+28.13,(-a*.6+b*.8)*3.67+28.13)
    pixels=np.ones((RES,RES,4),'f')
    def pattern(t,waves):
        dx,dz=nearby(t)
        u,v=far(t*1.22)
        dx+=u*.85+.012*np.sin(7.38*a+3.4*b+2.15*t)+.008*np.sin(31.8*a-17.64*b+4.27*t)
        dz+=v*.85+.012*np.cos(3.1*a-13.8*b+1.3*t)+.008*np.sin(19.8*a+34.42*b+5.11*t)
        for i,j,born,weight in waves:
            age=t-born
            if age<0 or age>=1.6: continue
            u=x-i
            v=z-j
            r=np.sqrt(u*u+v*v)
            chop=np.sin(45.*u-17.*v+age*6.5)*np.sin(27.*u+51.*v-4.9*age)
            front=r-.074-age*(.76+weight*.41)+.013*chop
            power=weight*(1.-smooth(.06,1.6,age))*(1.-smooth(.045,.235+age*.081,abs(front)))
            wave=np.sin(49.*front)+.38*np.sin(91.*front+1.72*chop)
            w=.412*wave*power*(1.+.28*chop)/np.maximum(.043,r)
            dx+=u*w
            dz+=v*w
        dx,dz=np.clip(dx,-.42,.42),np.clip(dz,-.42,.42)
        scale=.5/np.sqrt(1.+dx*dx+dz*dz)
        pixels[:,:,0]=.5+scale*dx
        pixels[:,:,1]=.5-scale*dz
        pixels[:,:,2]=.5+scale
        return pixels
    return pattern


def sheet(d):
    probe=d['water']
    # The repeated studio tile extends from -8 to +8 in both directions.
    # Each dry edge vertex goes just past the contact with the bank.
    table=np.float32(probe['vertices'])
    tri=np.int32(probe['faces']).reshape(-1,3)[:,::-1]
    top=table[:,:3]*np.float32([1.,-1.,1.])
    obj=land.geometry('Sheet over silt',top,tri)
    mesh=obj.data
    tex=mesh.uv_layers.new(name='Impact field')
    uv=top[tri.ravel(),:2]/SPAN+.5
    tex.data.foreach_set('uv',np.ascontiguousarray(uv,'f').ravel())
    mat=bpy.data.materials.new('Water')
    mat.use_nodes=True
    mesh.materials.append(mat)
    tree=mat.node_tree
    edge=tree.links.new
    shader=tree.nodes['Principled BSDF']
    shader.inputs['Base Color'].default_value=(.244,.212,.158,1.)
    shader.inputs['Transmission Weight'].default_value=.824
    shader.inputs['Roughness'].default_value=.088
    shader.inputs['IOR'].default_value=1.337
    normals=tree.nodes.new('ShaderNodeNormalMap')
    normals.inputs['Strength'].default_value=1.03
    source=tree.nodes.new('ShaderNodeTexImage')
    edge(source.outputs['Color'],normals.inputs['Color'])
    edge(normals.outputs['Normal'],shader.inputs['Normal'])
    mix=tree.nodes.new('ShaderNodeMixShader')
    mix.inputs[0].default_value=.122
    edge(shader.outputs[0],mix.inputs[1])
    edge(tree.nodes.new('ShaderNodeBsdfTransparent').outputs[0],mix.inputs[2])
    edge(mix.outputs[0],tree.nodes['Material Output'].inputs['Surface'])
    waves=ripples(d['origin'])
    def frame(i):
        index=i-LANDING
        t=index/24.
        if index<0:
            t+=probe['soak']
            fill=smooth(probe['wait'],probe['soak'],t)
            current=[]
        else:
            fill=1.
            current=probe['rings'][index]
        pos=top.copy()
        pos[:,2]-=table[:,4]*(1.-fill)
        obj.data.vertices.foreach_set('co',pos.ravel())
        obj.data.update()
        # Cycles retains the previous pixel buffer with persistent data.
        # Give this sample a fresh image, then retire its predecessor.
        old=source.image
        img=bpy.data.images.new('Water relief %03d'%i,width=RES,height=RES,float_buffer=True)
        img.colorspace_settings.name='Non-Color'
        img.pixels.foreach_set(waves(t,current).ravel())
        img.update()
        source.image=img
        if old is not None: bpy.data.images.remove(old)
    return frame


def droplets(d):
    """[FICTIONAL] One 15-drop burst per wet heel at its recorded height."""
    rng=np.random.default_rng(7718)
    n=15
    bursts=[]
    seeds=np.float32([[0,0,1],[1,0,0],[0,1,0],[-1,0,0],[0,-1,0],[0,0,-1]])
    tri=np.int32([[0,1,2],[0,2,3],[0,3,4],[0,4,1],[5,2,1],[5,3,2],[5,4,3],[5,1,4]])
    mat=bpy.data.materials.new('Rain splash')
    mat.use_nodes=True
    sh=mat.node_tree.nodes['Principled BSDF']
    sh.inputs['Base Color'].default_value=(.468,.46,.414,1.)
    sh.inputs['Transmission Weight'].default_value=.58
    sh.inputs['Roughness'].default_value=.063
    sh.inputs['IOR'].default_value=1.337
    faces=(np.arange(n)[:,None,None]*6+tri).reshape(-1,3)
    for born,x,z,h,side,ax,az,power in d['water']['throws']:
        point=np.float32([x,-z,h])
        basis=np.float32([[side*ax,-side*az,0.],[0.,0.,1.],[-az,-ax,0.]])
        size,angle,loft,travel,du,dv=rng.random((6,n))
        v=np.stack([.17+angle*1.22,.43+loft*1.43,-.46+travel*1.67],1)@basis*(.61+power*.43)
        origin=point+(np.stack([du-.5,0*du,dv-.5],1)@basis)*.061
        span=(.0035+.024*size*size)*.59*(.38+.73*power)
        obj=land.geometry('Drops',np.tile(seeds,(n,1)),faces)
        obj.data.materials.append(mat)
        obj.hide_render=True
        bursts.append((obj,born,v,origin,span,(1.-size)*1.6+.25))

    def at(t):
        for obj,born,v,start,span,stretch in bursts:
            age=t-born
            obj.hide_render=age<0. or age>.51
            if obj.hide_render: continue
            offset=v*age
            offset[:,:2]/=1.+.66*age
            offset[:,2]-=4.9*age*age
            flow=v.copy()
            flow[:,2]-=9.8*age
            flow/=np.linalg.norm(flow,axis=1)[:,None]
            shape=seeds+flow[:,None,:]*(flow@seeds.T*stretch[:,None])[:,:,None]
            scale=span*smooth(-.055,.03,offset[:,2])
            positions=(start+offset)[:,None,:]+scale[:,None,None]*shape
            obj.data.vertices.foreach_set('co',np.ascontiguousarray(positions,'f').ravel())
            obj.data.update()
    return at


def lens(camera,d,i):
    if i<91:
        u=i/90.
        aim=(.14,-.065,-.863+.12*u)
        yaw=-.422+.437*u*u
        elev=.653-.168*u-.084*np.sin(np.pi*u)
        width=6.86-2.31*u
    elif i<LANDING:
        u=(i-91)/88.
        aim=(.71-.83*u,.32+.24*u,-.71+.141*u)
        yaw=-.035-.364*u
        elev=.515-.009*u
        width=3.12-.931*u
    else:
        k=i-LANDING
        x,z,h=d['motion'][k][:3]
        if k<55:
            u=k/54.
            aim=(x-.4,-z+1.35,.39+h)
            yaw=.066+.383*u
            elev=.62-.13*u
            width=7.97-1.44*u
        elif k<133:
            u=(k-55)/77.
            aim=(x-.05,-z-.01,h+.347)
            yaw=-.118+.51*u
            elev=.312+.31*u
            width=2.09-.492*u
        else:
            u=(k-133)/70.
            aim=(x+.425,-z-.946,h+.321)
            yaw=-.376-.334*u
            elev=.571+.31*u
            width=5.61+2.72*u
    dist=width*2.67
    land.pose(camera,aim,yaw,elev,dist)
    camera.data.sensor_width=36.
    camera.data.lens=36.*dist/width
    camera.data.dof.use_dof=True
    camera.data.dof.focus_distance=dist
    camera.data.dof.aperture_fstop=7.15 if width>3.3 else 11.8


def batch(frames):
    data=json.loads((WORK/'step0.json').read_text())
    camera=humid_light()
    stamp,move=walk.prepare(data,0)
    level=sheet(data)
    spray=droplets(data)
    actor=None
    count=-1
    for frame in frames:
        target=WORK/('pool%03d.png'%frame)
        if 'resume' in ARGS and target.exists(): continue
        tick=time.monotonic()
        index=frame-LANDING
        if index>=0:
            with np.load(WORK/('step0-%03d.npz'%index)) as model:
                if actor is None: actor=walk.subject(model)
                actor.vertices.foreach_set('co',np.ascontiguousarray(model['pos']*walk.SIGN,'f').ravel())
                actor.color_attributes['Tint'].data.foreach_set('color',model['color'].astype('f').ravel())
                actor.update()
                actor.normals_split_custom_set_from_vertices((model['normal']*walk.SIGN).tolist())
        contacts=data['motion'][index][4] if index>=0 else 0
        if count!=contacts:
            count=contacts
            stamp(count)
        move(max(index,0)/24.)
        level(frame)
        spray(index/24.)
        lens(camera,data,frame)
        scene.render.filepath=str(target)
        bpy.ops.render.render(write_still=True)
        print('Frame',frame,'elapsed',round(time.monotonic()-tick,2),flush=True)


def pack():
    assert all((WORK/('pool%03d.png'%i)).exists() for i in range(END))
    ffmpeg=next((land.ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    dest=WORK.parent/'Rain-study.mp4'
    tmp=WORK.parent/'pending-Rain.mp4'
    subprocess.run([str(ffmpeg),'-v','error','-y','-framerate','24','-i',str(WORK/'pool%03d.png'),
                    '-frames:v',str(END),'-vf','format=yuv420p','-c:v','libx264','-crf','16',
                    '-preset','slow','-threads','8','-movflags','faststart',str(tmp)],check=True,cwd=land.ROOT,
                    creationflags=subprocess.CREATE_NO_WINDOW)
    tmp.replace(dest)
    print('Completed',dest)


if __name__=='__main__':
    if 'film' in ARGS: batch(range(END))
    elif 'fill' in ARGS: batch(range(LANDING))
    elif 'walk' in ARGS: batch(range(LANDING,END))
    elif 'pack' not in ARGS: batch(sorted(int(k) for k in ARGS if k.isdigit()))
    if 'film' in ARGS or 'pack' in ARGS: pack()
