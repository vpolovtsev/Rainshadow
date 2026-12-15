"""[FICTIONAL] Window breakup study. Requires shards.gd and panes.py.
The glass sheet, joinery, loose vertices, clocks and arc coefficients are
shared with the game. Studio lights, pane reflections and lenses are staged.
"""
import bpy
import sys,time,json,subprocess
import numpy as np
from pathlib import Path
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
sys.path.insert(0,str(HERE))
import porch
from porch import scene,land
args=land.ARGS
WORK=ROOT/'.work/cards/glass'
site=2 if 'hall' in args else 0
scene.cycles.samples=24
scene.cycles.max_bounces=3
scene.cycles.transparent_max_bounces=7
scene.cycles.adaptive_threshold=.054
scene.view_settings.exposure=.212
scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value=1.36
TURNS=2*np.pi


def image(name,data=False):
    im=bpy.data.images.load(str(WORK/name),check_existing=True)
    if data:
        im.alpha_mode='CHANNEL_PACKED'
        im.colorspace_settings.name='Non-Color'
    return im


def shader(name):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    tree=m.node_tree
    tree.nodes.clear()
    return m,tree.nodes.new,tree.links.new


def pin(link,dest,src):
    if isinstance(src,(tuple,int,float)): dest.default_value=src
    else: link(src,dest)


def glass(chip=False,reflection=.368):
    m,new,link=shader('Falling glass' if chip else 'Shopfront')
    out=new('ShaderNodeOutputMaterial')
    def math(kind,a,b):
        node=new('ShaderNodeMath')
        node.operation=kind
        pin(link,node.inputs[0],a)
        pin(link,node.inputs[1],b)
        return node.outputs[0]
    # Variable silvering at grazing angles, a clear view in a hole.
    fresnel=new('ShaderNodeFresnel')
    fresnel.inputs[0].default_value=1.49
    mirror=math('ADD',reflection if not chip else .447,math('MULTIPLY',fresnel.outputs[0],.79))
    reflect=new('ShaderNodeBsdfPrincipled')
    reflect.inputs['Metallic'].default_value=.978
    reflect.inputs['Base Color'].default_value=(.78,.875,.946,1.)
    reflect.inputs['Roughness'].default_value=.079 if not chip else .083
    veil=new('ShaderNodeBsdfTransparent')
    veil.inputs[0].default_value=(1.,1.,1.,1.)
    mix=new('ShaderNodeMixShader')
    link(veil.outputs[0],mix.inputs[1])
    link(reflect.outputs[0],mix.inputs[2])
    link(mix.outputs[0],out.inputs[0])
    if chip:
        link(mirror,mix.inputs[0])
        return m
    tag=new('ShaderNodeVertexColor')
    tag.layer_name='Tint'
    params=new('ShaderNodeSeparateColor')
    link(tag.outputs[0],params.inputs[0])
    tex=new('ShaderNodeTexImage')
    tex.image=image('panes.png',True)
    data=new('ShaderNodeSeparateColor')
    link(tex.outputs[0],data.inputs[0])
    threshold,dark,bright=data.outputs[:3]
    damage=new('ShaderNodeValue')
    damage.name='Wear'
    t=math('DIVIDE',math('SUBTRACT',damage.outputs[0],params.outputs[0]),params.outputs[1])
    u=math('MINIMUM',1.,math('MAXIMUM',.0,t))
    severity=math('MULTIPLY',math('MULTIPLY',u,u),math('SUBTRACT',3.,math('MULTIPLY',2.,u)))
    lost=math('MULTIPLY',math('GREATER_THAN',severity,threshold),math('LESS_THAN',threshold,.963))
    crack=math('MINIMUM',1.,math('MULTIPLY',5.3,severity))
    facets=math('MULTIPLY',crack,math('SUBTRACT',tex.outputs[1],.5))
    edge=math('MULTIPLY',bright,crack)
    weight=math('ADD',mirror,math('MULTIPLY',.84,math('MULTIPLY',dark,crack)))
    opacity=math('MULTIPLY',math('MINIMUM',weight,1.),math('SUBTRACT',1.,lost))
    link(opacity,mix.inputs[0])
    reflect.inputs['Emission Color'].default_value=(.77,.932,.991,1.)
    link(math('MULTIPLY',.61,edge),reflect.inputs['Emission Strength'])
    tone=math('SUBTRACT',1.,math('MULTIPLY',.84,math('MULTIPLY',crack,dark)))
    tint=new('ShaderNodeMixRGB')
    tint.blend_type='MULTIPLY'
    tint.inputs[0].default_value=1.
    tint.inputs[1].default_value=(.67,.754,.819,1.)
    link(tone,tint.inputs[2])
    link(tint.outputs[0],reflect.inputs['Base Color'])
    perturb=new('ShaderNodeCombineXYZ')
    link(math('MULTIPLY',.17,facets),perturb.inputs[0 if not site else 1])
    link(math('MULTIPLY',-.114,facets),perturb.inputs[2])
    normal=new('ShaderNodeVectorMath')
    normal.operation='ADD'
    link(new('ShaderNodeNewGeometry').outputs['Normal'],normal.inputs[0])
    link(perturb.outputs[0],normal.inputs[1])
    link(normal.outputs[0],reflect.inputs['Normal'])
    link(normal.outputs[0],fresnel.inputs['Normal'])
    return m,damage.outputs[0]


def convert(x):
    return np.asarray(x)[...,[0,2,1]]*[-1.,1.,1.]


def panes(rows,reflection=.368):
    pts=[]
    coords=[]
    param=[]
    ids=[]
    corners=np.array([[0,0],[1,0],[1,1],[0,1]])
    for f in rows:
        n=f['seed']
        tile=f['sheet']
        xyz=f['at']+corners@np.array([f['u'],f['v']])
        ids.extend((len(pts)+np.array([[0,2,1],[0,3,2]])).tolist())
        pts.extend(convert(xyz))
        tex=(corners*.997+.0015+np.array([tile%4,tile//4]))/4.
        tex[:,1]=1.-tex[:,1]
        coords.extend(tex)
        param.extend([[.044+.41*((n*73+13)&255)/255.,.45+.25*((n*139+3)&255)/255.,.0,1.]]*4)
    mesh=porch.object_mesh('Window lights',np.array(pts),np.array(ids),np.array(coords),np.array(param))
    mat,wear=glass(reflection=reflection)
    mesh.materials.append(mat)
    return wear


def interior(name,strength,cutout):
    m,new,link=shader('Room')
    out=new('ShaderNodeOutputMaterial')
    photo=new('ShaderNodeTexImage')
    photo.image=image(name)
    art=new('ShaderNodeEmission')
    link(photo.outputs[0],art.inputs[0])
    art.inputs[1].default_value=strength
    if cutout:
        mix=new('ShaderNodeMixShader')
        link(photo.outputs[1],mix.inputs[0])
        link(new('ShaderNodeBsdfTransparent').outputs[0],mix.inputs[1])
        link(art.outputs[0],mix.inputs[2])
        link(mix.outputs[0],out.inputs[0])
    else: link(art.outputs[0],out.inputs[0])
    return m


class Rooms:
    def __init__(self,rows):
        cuts=[]
        for row in rows:
            if row['rect'][0]!=0 or row['rect'][1]!=0: continue
            u=convert(row['u'])/row['rect'][2]
            v=convert(row['v'])/row['rect'][3]
            p=convert(row['at'])
            n=convert(row['normal'])
            cuts.append((p,u,v,n,row['id']))
        v,u=np.mgrid[0:1:13j,0:1:15j]
        self.tex=np.stack([u.ravel(),v.ravel()],axis=1)
        begin=np.arange(u.size).reshape(u.shape)[:-1,:-1].ravel()
        self.ids=(begin[:,None]+[0,16,1,0,15,16]).reshape(-1,3)
        xyz=[]
        tris=[]
        self.blocks=cuts
        for p,du,dv,n,i in cuts:
            tris.append(self.ids+len(xyz))
            xyz.extend(p+self.tex@np.stack([du,dv])-n*.058)
        self.tri=np.concatenate(tris)
        self.room=land.geometry('Parallax rooms',xyz,self.tri,False).data
        self.room.materials.append(interior('room%d.png'%(1 if site else 0),.086 if site else .056,False))
        self.uv=self.room.uv_layers.new()
        if site: return
        for j in [4,5]:
            xyz=[]
            coords=[]
            indices=[]
            corners=np.array([[0,0],[1,0],[1,1],[0,1]])
            for p,du,dv,n,i in cuts:
                if (j==4 and i%3==0) or (j==5 and i%4==0): continue
                style=(i*5+2*j)%4
                if j==4 and i in (3,7): style=0
                indices.extend((len(xyz)+np.array([[0,2,1],[0,3,2]])).tolist())
                xyz.extend(p+corners@np.stack([du,dv])-n*(.011 if j==4 else .034))
                at=(np.array([style%2,style//2])+.004+.992*corners)*.5
                at[:,1]=1.-at[:,1]
                coords.extend(at)
            mesh=porch.object_mesh('Curtains' if j==4 else 'Sill',np.array(xyz),np.array(indices),np.array(coords),np.ones((len(xyz),4)))
            mesh.materials.append(interior('dress%d.png'%j,.103 if j==4 else .13,True))

    def pose(self,eye):
        extent=np.array([3.36,2.49,4.07] if site else [1.73,1.42,2.08])
        uv=[]
        for p,du,dv,n,i in self.blocks:
            base=p+self.tex@np.stack([du,dv])
            ray=(base-eye)@np.stack([du/np.linalg.norm(du),dv/np.linalg.norm(dv),-n]).T
            loc=np.c_[(self.tex-.5)*[1.17,1.43],np.full(len(base),-extent[2])]
            path=(extent-np.sign(ray)*loc)/np.maximum(abs(ray),.0001)
            hit=loc+ray*path.min(axis=1)[:,None]
            lon=np.arctan2(hit[:,0],hit[:,2])/TURNS+(i*.2982)%1.
            elev=.5-np.arctan2(hit[:,1],np.linalg.norm(hit[:,[0,2]],axis=1))/np.pi
            uv.extend(np.stack([lon,elev],axis=1))
        self.uv.data.foreach_set('uv',np.ascontiguousarray(np.array(uv)[self.tri],'f').ravel())
        self.room.update()


def fixture(index):
    with np.load(WORK.parent/('site-%d.npz'%index)) as arr:
        a=dict(arr)
    centers=a['pos'][a['tri']].mean(axis=1)
    face=0 if index==2 else 1
    axis=5.775 if index==2 else -4.365
    keep=(a['mat']!=17)|(np.abs(centers[:,face]-axis)>.007)
    assert not keep.all()
    a['mat']=a['mat'][keep]
    a['tri']=a['tri'][keep]
    body=porch.assembly(a)
    body.normals_split_custom_set_from_vertices(a['normal'].tolist())
    data=json.loads((WORK/('station%d.json'%index)).read_text())
    records=[v for v in data if abs(convert(v['at'])[face]-axis)<.007]
    return panes(records),Rooms(records)


def ease(x):
    x=np.clip(x,.0,1.)
    return x*x*(3.-2.*x)


def state(frame):
    if frame<96: t=frame/24.
    elif frame<168: t=1.423+(frame-96)/24.*.96
    else: t=(frame-168)/24.
    scale=.412
    begin,end=(.42,3.48) if site else (.64,3.491)
    amount=.64*ease((t-begin)/(end-begin))
    return amount,scale*t,scale*begin,scale*(end-begin)


class Chips:
    def __init__(self,station):
        vertices=np.fromfile(WORK/('station%d.bin'%station),'<f4').reshape((-1,19))
        self.data=vertices
        faces=np.arange(len(vertices),dtype='i').reshape((-1,3))
        self.obj=land.geometry('Tumbling chips',convert(vertices[:,1:4]),faces,False)
        self.obj.data.materials.append(glass(True))
        self.mat=self.obj.modifiers.new(name='Rim',type='SOLIDIFY')
        self.mat.thickness=.0029
        self.mat.offset=.0
        bevel=self.obj.modifiers.new(name='Polished',type='BEVEL')
        bevel.width=.00072
        bevel.segments=2

    def pose(self,frame):
        wear,clock,begin,ramp=state(frame)
        d=self.data
        damage=d[:,0]
        when=.5-np.sin(np.arcsin(np.clip(1.-2.*damage/.64,-1.,1.))/3.)
        dt=clock-(begin+ramp*when)-d[:,9]
        pivot=d[:,11:14]
        twist=d[:,18]
        flight=d[:,14]
        t=np.clip(dt,.0,flight)
        rest=np.maximum(.0,dt-flight)
        hop=np.minimum(rest,.142)
        at=pivot+d[:,15:18]*t[:,None]
        at[:,1]+=7.3*hop*(.142-hop)-5.3*t*t
        axis=np.column_stack([np.cos(twist),.14+.32*np.sin(twist*4.27),np.sin(twist)])
        axis/=np.linalg.norm(axis,axis=1)[:,None]
        angle=twist*(t+hop*.56)
        p=d[:,1:4]-pivot
        c=np.cos(angle)[:,None]
        s=np.sin(angle)[:,None]
        spin=p*c+np.cross(axis,p)*s+axis*(axis*p).sum(axis=1)[:,None]*(1.-c)
        flat=np.column_stack([np.cos(twist)*d[:,7]-np.sin(twist)*d[:,8],np.zeros_like(twist),
                              np.sin(twist)*d[:,7]+np.cos(twist)*d[:,8]])
        blend=ease(rest/.142)[:,None]
        pos=convert(at+spin*(1.-blend)+flat*blend)
        pos[(damage>wear)|(dt<0.)|(rest>1.15+d[:,10])]=[0.,0.,-17.]
        self.obj.data.vertices.foreach_set('co',np.ascontiguousarray(pos,'f').ravel())
        self.obj.data.update()


def camera_pose(camera,i):
    if i<96:
        k=i/95.
        aim=(-3.711-.174*k,-4.36,2.318-.422*k)
        yaw=-1.204-.317*k
        elev=.093-.067*k
        width=5.54-1.36*k
    elif i<168:
        k=(i-96)/71.
        down=ease((k-.37)/.66)
        aim=(-5.577+.103*k+.134*down,-4.36-.797*down,1.96-.073*k-.526*down)
        yaw=-1.398+.09*k
        elev=.034+.455*down
        width=1.779-.273*k-.24*down
    else:
        k=(i-168)/119.
        aim=(5.774,-.416+1.667*k,3.67-.103*k)
        yaw=-.529+.377*k
        elev=-.12+.187*k
        width=3.25+.33*k+2.27*ease((k-.556)/.444)
    dist=float(width*2.19)
    land.pose(camera,aim,yaw,elev,dist)
    camera.data.sensor_width=36.
    camera.data.lens=36.*dist/width
    camera.data.dof.use_dof=True
    camera.data.dof.focus_distance=dist
    camera.data.dof.aperture_fstop=7.1


def render(frames):
    if (WORK/'sky.jpg').exists():
        world=scene.world.node_tree
        sky=world.nodes.new('ShaderNodeTexEnvironment')
        sky.image=image('sky.jpg')
        world.links.new(sky.outputs[0],world.nodes['Background'].inputs[0])
        world.nodes['Background'].inputs['Strength'].default_value=2.18
    porch.walkway()
    camera=land.link('Street view',bpy.data.cameras.new('Shopkeeper'))
    scene.camera=camera
    sun=land.link('Sunlight',bpy.data.lights.new('Sun','SUN'))
    sun.data.energy=4.13
    sun.data.angle=.037
    sun.data.color=(1.,.879,.719)
    land.pose(sun,(0,0,0),-.653,.494,10.)
    wear,rooms=fixture(site)
    bits=Chips(site)
    for i in frames:
        assert (i>=168)==bool(site)
        target=WORK/('light%03d.png'%i)
        if 'resume' in args and target.exists(): continue
        tick=time.perf_counter()
        wear.default_value=state(i)[0]
        bits.pose(i)
        camera_pose(camera,i)
        rooms.pose(np.array(camera.location))
        scene.render.filepath=str(target)
        bpy.ops.render.render(write_still=True)
        print('Frame',i,'elapsed',round(time.perf_counter()-tick,3),flush=True)


def pack():
    assert all((WORK/('light%03d.png'%i)).exists() for i in range(288))
    ffmpeg=next((ROOT/'.work/video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
    dest=WORK.parent/'Glass-study.mp4'
    tmp=WORK.parent/'pending-Glass.mp4'
    subprocess.run([str(ffmpeg),'-v','error','-y','-framerate','24','-i',str(WORK/'light%03d.png'),
                    '-frames:v','288','-vf','format=yuv420p','-c:v','libx264','-crf','15',
                    '-preset','slow','-threads','8','-movflags','faststart',str(tmp)],check=True,cwd=ROOT,
                    creationflags=subprocess.CREATE_NO_WINDOW)
    tmp.replace(dest)
    print('Completed',dest)


if __name__=='__main__':
    if 'pack' in args: pack()
    elif 'film' in args: render(range(168,288) if site else range(168))
    else: render([int(a) for a in args if a.isdigit()])
