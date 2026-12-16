"""[FICTIONAL] Read two CC0 art archives with Blender in background mode.
Keep a single static costume silhouette per performer. No animation tracks
or Blender logic are exported. See design/COSTUME.md for the source keys.
"""
from pathlib import Path
import hashlib
import zipfile
import bpy
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/'.work'/'wardrobe'
ART = ROOT/'reference'/'costume'
TABASCO = 'fac981bb2df3dac9574e3567ef40df0fa5b77f0d6be0a36b83bdd95fcc86a492'
LOAF = '993aba55c8575e2cb9c17495f1f68373c9633ebc2d44b61ccecc8107e98df534'


def source(archive, checksum, index, suffix):
    path = ART/archive
    if hashlib.sha256(path.read_bytes()).hexdigest() != checksum:
        raise ValueError(f'Unexpected source revision for {archive}')
    dst = OUT/('costume'+suffix)
    with zipfile.ZipFile(path) as zipped:
        name = zipped.namelist()[index]
        assert name.lower().endswith(suffix)
        dst.write_bytes(zipped.read(name))
    return dst


def load(card):
    if card==2:
        path = source('paint.zip', LOAF, 7, '.gltf')
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(path))
        # The source also contains four disconnected display samples.
        meshes = [o for o in bpy.context.scene.objects if o.type=='MESH' and o.parent]
        assert len(meshes)==4
        return meshes+[meshes[0].parent]
    path = source('forms.zip', TABASCO, (5,4,1,3)[card], '.blend')
    bpy.ops.wm.open_mainfile(filepath=str(path), load_ui=False, use_scripts=False)
    bodies=[o for o in bpy.context.scene.objects if o.type=='MESH' and not o.hide_render]
    assert len(bodies)==1
    # Several disconnected islands in the legacy library face inward.
    # Repair the orientation before baking occlusion and rolling the edges.
    for body in bodies:
        mesh=body.data
        bm=bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.normal_update()
        for face in bm.faces:
            face.smooth=True
        for edge in bm.edges:
            edge.smooth=edge.is_manifold and edge.calc_face_angle(3.15)<.82
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
    return bodies


def read(objs, detail=False):
    raw=[]
    for o in objs:
        if detail:
            # Highlights along formerly square edges. Use a second mesh so
            # the inexpensive silhouette remains available at a distance.
            bevel=o.modifiers.new('Soft light','BEVEL')
            bevel.width=max(o.dimensions)*.00185/max(abs(x) for x in o.scale)
            bevel.limit_method='ANGLE'
            bevel.angle_limit=.435
            bevel.segments=2
            bevel.harden_normals=True
            bevel.use_clamp_overlap=True
        deps=bpy.context.evaluated_depsgraph_get()
        e=o.evaluated_get(deps)
        m=e.to_mesh()
        m.transform(e.matrix_world)
        m.update()
        m.calc_loop_triangles()
        f=np.array([t.loops[:] for t in m.loop_triangles],np.int32)
        if not len(f):
            e.to_mesh_clear()
            continue
        uv=m.uv_layers.active
        uv=np.array([u.uv[:] for u in uv.data]) if uv else np.zeros((len(m.loops),2))
        points=np.array([v.co[:] for v in m.vertices])[np.array([l.vertex_index for l in m.loops])]
        normal=np.array([v.vector[:] for v in m.corner_normals])
        material=np.array([int(p.material_index) for p in m.polygons])
        tags=np.repeat(material,np.array([p.loop_total for p in m.polygons]))
        raw.append([points,normal,uv,tags,f])
        e.to_mesh_clear()
    xyz,axis,tex,group,faces=zip(*raw)
    base=np.cumsum([0]+list(map(len,xyz[:-1])))
    tri=np.vstack([t+n for n,t in zip(base,faces)])
    xyz,axis,tex,group=map(np.concatenate,(xyz,axis,tex,group))
    long=np.argmax(np.ptp(xyz,axis=0))
    assert long!=2
    for x in (axis,xyz):
        x[:]=x[:,[long,2,1-long]]
        if long==0: x[:,2]*=-1.
    n=np.linalg.norm(axis,axis=1)
    good=np.all(n[tri]>.1,axis=1)
    axis/=np.maximum(n[:,None],.01)
    return dict(points=xyz,normal=axis,uv=tex,layer=group,faces=tri[good])


def relief(data):
    """[FICTIONAL] Occlusion and convex curvature in mesh space.
    The sampling radius is a fraction of the artwork's bounding volume.
    """
    p=data['points']
    f=data['faces']
    normals=data['normal']
    tree=BVHTree.FromPolygons(p,f,all_triangles=True)
    unit=np.ptp(p,axis=0).max()
    unique,remap=np.unique(np.round(np.c_[p/unit,normals],5),axis=0,return_inverse=True)
    remap=remap.ravel()
    cavity=np.ones(len(unique))
    size=32
    sample=np.arange(size)
    ray=np.column_stack((np.sqrt((sample+.5)/size)*np.cos(2.399963*sample),
                         np.sqrt((sample+.5)/size)*np.sin(2.399963*sample),
                         np.sqrt(1.-(sample+.5)/size)))
    rays=[Vector(row) for row in ray]
    for key,source in enumerate(unique):
        at=Vector(source[:3])*unit
        norm=Vector(source[3:])
        if norm.length<.1:
            continue
        norm.normalize()
        start=at+norm*unit*.00058
        frame=norm.to_track_quat('Z','Y')
        loss=0.
        for direction in rays:
            dist=tree.ray_cast(start,frame@direction,.093*unit)[3]
            if dist is not None:
                loss+=max(.0,1.-dist/(unit*.093))**1.36
        cavity[key]=1.-loss/size
    # Shared positions, even at a UV seam, get one signed curvature.
    unique,index=np.unique(np.round(p/unit,5),axis=0,return_inverse=True)
    index=index.ravel()
    n=np.zeros_like(unique)
    np.add.at(n,index,normals)
    n/=np.maximum(.001,np.linalg.norm(n,axis=1))[:,None]
    links=index[f]
    pairs=np.unique(np.sort(np.c_[links.ravel(),np.roll(links,1,axis=1).ravel()],axis=1),axis=0)
    a,b=pairs.T
    delta=unique[a]-unique[b]
    dot=np.sum(delta*(n[a]-n[b]),axis=1)/np.maximum(.0003,np.linalg.norm(delta,axis=1))
    power=np.clip(dot,.0,1.)
    rim=np.zeros(len(unique))
    np.maximum.at(rim,a,power)
    np.maximum.at(rim,b,power)
    data['ambient']=cavity[remap]
    data['rim']=rim[index]


def main():
    OUT.mkdir(parents=True,exist_ok=True)
    for i in (0,1,3,2):
        objs=load(i)
        print(i,len(objs),[len(o.material_slots) for o in objs],flush=True)
        for j in range(2):
            data=read(objs, j>0)
            relief(data)
            np.savez_compressed(OUT/('form%d-%d.npz'%(i,j)),**data)
            print(i,j,len(data['faces']),np.ptp(data['points'],axis=0),np.unique(data['layer'],return_counts=True),flush=True)


if __name__=='__main__':
    main()
