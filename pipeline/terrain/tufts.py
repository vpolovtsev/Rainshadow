"""[FICTIONAL] Plant game grass and small stones in the offline wheel study.
Placement is local to the shot. The kinds, geometry, color maps, road margin,
heights, cut mask and wheel compression come from the field exported by Godot.
"""
import bpy
import numpy as np


def read(file):
    with file.open('rb') as data:
        def array(n,kind='<f4'):
            size=int.from_bytes(data.read(4),'little')
            return np.frombuffer(data.read(size),kind).reshape(-1,n)
        return array(3),array(3,'<i4'),array(2),array(2),array(4)


def surface(folder,tile):
    mat=bpy.data.materials.new('Verge')
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    link=mat.node_tree.links.new
    output=nodes['Principled BSDF']
    if tile==-2:
        color=nodes.new('ShaderNodeVertexColor')
        color.layer_name='Age'
        link(color.outputs[0],output.inputs['Base Color'])
        link(color.outputs[0],output.inputs['Emission Color'])
        output.inputs['Emission Strength'].default_value=.22
        output.inputs['Roughness'].default_value=.74
        output.inputs['Specular IOR Level'].default_value=.2
        return mat
    tex=nodes.new('ShaderNodeTexImage')
    image='leaf%d.png'%tile
    tex.image=bpy.data.images.load(str(folder/image),check_existing=True)
    tex.interpolation='Linear'
    color=nodes.new('ShaderNodeVertexColor')
    color.layer_name='Age'
    mix=nodes.new('ShaderNodeMixRGB')
    mix.blend_type='MULTIPLY'
    mix.inputs[0].default_value=1.
    link(tex.outputs['Color'],mix.inputs[1])
    link(color.outputs['Color'],mix.inputs[2])
    link(mix.outputs['Color'],output.inputs['Base Color'])
    output.inputs['Roughness'].default_value=.59
    if tile!=19:
        alpha=nodes.new('ShaderNodeMath')
        alpha.operation='GREATER_THAN'
        alpha.inputs[1].default_value=.424
        link(tex.outputs['Alpha'],alpha.inputs[0])
        link(alpha.outputs[0],output.inputs['Alpha'])
        output.inputs['Specular IOR Level'].default_value=.21
        link(mix.outputs[0],output.inputs['Emission Color'])
        output.inputs['Emission Strength'].default_value=.19
    return mat


def sample(data,x,y,step):
    i=np.clip(256.+step*x,0.,511.999)
    j=np.clip(256.-step*y,0.,511.999)
    u=i.astype('i')
    v=j.astype('i')
    a=(i-u).astype('f')[:,None]
    b=(j-v).astype('f')[:,None]
    return (1.-b)*((1.-a)*data[v,u]+a*data[v,u+1])+b*((1.-a)*data[v+1,u]+a*data[v+1,u+1])


def verge(land,folder,wide=False,*,trail=None,winter=False):
    inner=np.fromfile(land.WORK/'ground.bin','<f4').reshape(513,513,6)
    outer=np.fromfile(land.WORK/'wide/ground.bin','<f4').reshape(513,513,6)
    rng=np.random.default_rng(17091)
    groups=[]
    for name,density,radius,height in [
        ('blades',15.6,1.01,1.06),('stubble',8.78,1.32,1.35),
        ('sward',.56,1.3,1.17),('oat',.235,1.12,.86),('bent',.31,1.11,1.12),('flint',.61,1.14,.91)]:
        vertices,indices,tex,slots,colors=read(folder/(name+'.mesh'))
        tile=round(slots[0,0])
        # The camera looks along the rim. Retain the joint between the two
        # grids, using smaller specimens in the parts far from the lens.
        w,h=(27.,16.) if tile<0 else (18.,10.)
        if wide:
            w,h=(28.,27.) if tile<0 else (22.,20.)
        count=int(w*h*density)
        coords=rng.random((2,count),'f')
        if tile==-2:
            # The game uses a jittered low-discrepancy sequence so each
            # bare patch is a feature of the ground, not sampling noise.
            shift=np.array([[.754877666],[.569840291]])*np.arange(count)
            coords=np.float32((shift+.015*coords)%1.)
        x,y=(coords-.5)*np.float32([[w],[h]])
        y+=1.61 if wide else (5.85 if tile<0 else 4.08)
        assert max(np.max(np.abs(x)),np.max(np.abs(y)))<15.35, "Grass roots beyond field"
        q=sample(outer,x,y,16.)
        inset=(abs(x)<8.)&(abs(y)<8.)
        q[inset]=sample(inner,x[inset],y[inset],32.)
        lush=.5+.19*np.sin(.87*x-.66*y)+.11*np.sin(1.98*y+.7*x)+.15*np.cos(4.3*x+3.7*y)
        road=np.clip(.66*q[:,5],0.,1.)
        survive=(.42+.92*lush)*road*(1.-np.clip(q[:,2]*1.44,0.,1.))
        if trail:
            # Keep the path open enough to see where the sole touches.
            a,b,offset=trail
            d=x*a-y*b
            across=x*b+y*a-offset-.024*d*d
            fade=np.clip((np.abs(across)-.19)/.33,.0,1.)
            survive*=.045+.955*fade
        keep=rng.random(count)<survive
        q=q[keep]
        x,y,lush=x[keep],y[keep],lush[keep]
        roots=np.stack((x,y,q[:,0]-(.016 if tile==19 else .009)),axis=1)
        count=len(roots)
        alpha=rng.random(count,'f')*np.pi*2
        size=.58+.64*rng.random(count,'f')
        cs=(np.cos(alpha)*size*radius)[:,None]
        sn=(np.sin(alpha)*size*radius)[:,None]
        base=np.empty((count,len(vertices),3),'f')
        base[:,:,0]=cs*vertices[:,0]+sn*vertices[:,2]
        base[:,:,1]=sn*vertices[:,0]-cs*vertices[:,2]
        base[:,:,2]=(height*size*(.64+.53*lush))[:,None]*vertices[:,1]
        if winter:
            base[:,:,2]*=.52
            roots[:,2]-=.028
        shift=np.clip(slots[None,:,1],0.,1.)**2
        faces=(indices[:,::-1]+np.arange(count)[:,None,None]*len(vertices)).reshape(-1,3)
        shape=land.geometry('Verge '+name,base+roots[:,None,:],faces)
        uv=shape.data.uv_layers.new(name='Leaf')
        coords=tex[faces.ravel()%len(vertices)]
        coords[:,1]=1.-coords[:,1]
        uv.data.foreach_set('uv',np.ascontiguousarray(coords,'f').ravel())
        age=rng.random(count,'f')*.61+.38*(1.-lush)
        pigment=np.stack((.74+.51*age,1.16-.28*age,.83-.31*age),axis=1)
        exposure=.38+.72*np.sqrt(np.clip(slots[:,1],0.,1.))
        tint=np.ones((count,len(vertices),4),'f')
        tint[:,:,:3]=pigment[:,None,:]*exposure[None,:,None]
        if tile==-2: tint[:,:,:3]*=colors[None,:,:3]
        if winter:
            frost=np.clip(slots[None,:,1:2],0.,1.)*.42+.14
            tint[:,:,:3]=tint[:,:,:3]*(1.-frost)+frost*np.float32([.57,.63,.73])
        ca=shape.data.color_attributes.new(name='Age',type='FLOAT_COLOR',domain='POINT')
        ca.data.foreach_set('color',tint.ravel())
        shape.data.materials.append(surface(folder,tile))
        if tile==-2:
            # Root UV is shared across the whole strip, in local metres.
            dx=cs*tex[::7,0]+sn*tex[::7,1]
            dy=sn*tex[::7,0]-cs*tex[::7,1]
            px=(x[:,None]+dx).ravel()
            py=(y[:,None]+dy).ravel()
            q=sample(outer,px,py,16.)
            inset=(abs(px)<8.)&(abs(py)<8.)
            q[inset]=sample(inner,px[inset],py[inset],32.)
            roots=np.stack((px,py,q[:,0]-.009),axis=1)
            if winter: roots[:,2]-=.021
            base=base.reshape(-1,7,3)
            base[:,:,0]-=dx.reshape(-1,1)
            base[:,:,1]-=dy.reshape(-1,1)
            base[:,:,2]*=(.82+.4*rng.random((len(base),1),'f'))*np.clip(1.-q[:,2:3]*1.67,0.,1.)
            shift=shift[:,:7]
        groups.append((shape,roots,base,shift,tile))
    def press(grid):
        for shape,roots,base,shift,tile in groups:
            q=sample(grid,roots[:,0],roots[:,1],32.)
            bend=np.clip((q[:,3]-.075)/.38,0.,1.)[:,None]
            bend=bend*bend*(3.-2.*bend)
            xyz=base.copy()
            if tile!=19:
                xyz[:,:,2]*=1.-.81*bend
                xyz[:,:,0]+=.112*bend*shift
                xyz[:,:,1]-=.077*bend*shift
            xyz+=roots[:,None,:]
            xyz[:,:,2]+=(.024*q[:,1]-.062*q[:,0])[:,None]
            shape.data.vertices.foreach_set('co',xyz.ravel())
            shape.data.update()
    return press
