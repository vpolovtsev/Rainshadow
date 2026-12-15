# [FICTIONAL] Rendered vehicle fittings, shape and finish are game art.
"""Small GLB writer. One mesh, common vertex colour convention, baked sky visibility."""
from io import BytesIO
import json
import struct
import numpy as np
from source import ART


def visibility(pos, normal, faces):
    # Fill the holes left by very long triangles when projecting the surface as surfels.
    cloud = [pos]
    tri = pos[faces]
    for pitch in (0.17, 0.49, 1.0):
        tri = tri[np.max(np.ptp(tri, axis=1), axis=1) > pitch]
        count = int(pitch * 13 + 1)
        u, v = np.triu_indices(count + 1)
        b = np.array([u, v-u, count-v], dtype='f') / count
        cloud.append((b.T @ tri).reshape(-1, 3))
    cloud = np.vstack(cloud).astype('f')
    total = np.zeros(len(pos), 'f')
    visible = np.zeros_like(total)
    for i in range(17):
        h = (i + 1) / 18
        d = np.sqrt(1-h*h)
        a = i*2.399963
        front = np.array([d*np.cos(a), h, d*np.sin(a)], 'f')
        horiz = np.array([-np.sin(a), 0, np.cos(a)], 'f')
        basis = np.stack([horiz, np.cross(front, horiz), front])
        x, y, z = (cloud @ basis.T).T
        x = ((x-x.min())*14).astype(int) + 1
        y = ((y-y.min())*14).astype(int) + 1
        image = np.full((y.max()+2, x.max()+2), -1e6, 'f')
        np.maximum.at(image, (y, x), z)
        n = len(pos)
        weight = np.maximum(normal @ front, 0) + .045
        total += weight
        visible += (z[:n] + .097 > image[y[:n], x[:n]]) * weight
    return np.clip(.35 + .65 * visible / total, .35, 1)


class Exhibit:
    def __init__(self, key):
        self.key = key
        self.data = dict(asset={'version':'2.0', 'generator':'Rainshadow • Column'},
                         scene=0, scenes=[{'nodes':[0]}], nodes=[dict(name='Body', mesh=0)],
                         meshes=[dict(name=key, primitives=[])], bufferViews=[], accessors=[], materials=[])
        self.blob = bytearray()
        self.surfaces = []

    def block(self, data):
        views = self.data['bufferViews']
        views.append(dict(buffer=0, byteOffset=len(self.blob), byteLength=len(data)))
        self.blob.extend(data)
        self.blob.extend(b'\0'*(-len(self.blob)%4))
        return len(views)-1

    def image(self, im, tag):
        stream = BytesIO()
        im.save(stream, format='PNG', compress_level=2)
        images, textures = self.data.setdefault('images', []), self.data.setdefault('textures', [])
        images.append(dict(name=self.key+'_'+tag, bufferView=self.block(stream.getvalue()), mimeType='image/png'))
        textures.append(dict(source=len(images)-1))
        return {'index':len(textures)-1}

    def accessor(self, arr, index=False):
        a = arr.astype('<u4' if index else '<f4', copy=False)
        spec = dict(bufferView=self.block(a.tobytes()), componentType=5125 if index else 5126,
                    count=len(a), type='SCALAR' if index else f'VEC{a.shape[1]}')
        if not index and a.shape[1] == 3:
            spec.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        self.data['accessors'].append(spec)
        return len(self.data['accessors'])-1

    def surface(self, panels, name, colours=None, base=None, normal=None, orm=None, ao=True):
        if not panels:
            return
        pos = np.concatenate([p.position for p in panels]).astype('f')
        norms = np.concatenate([p.normal for p in panels]).astype('f')
        uv = np.concatenate([p.uv for p in panels])
        starts = np.cumsum([0]+[len(p.position) for p in panels[:-1]])
        faces = np.concatenate([p.faces+start for p,start in zip(panels,starts)])
        if colours is None:
            colours = np.ones((len(pos),3), 'f')
        self.surfaces.append((pos,norms,uv,faces,colours,name,base,normal,orm,ao))

    def _shade(self):
        # A bag shades the door behind it, the roof shades the bags below. Bake one
        # visibility field across materials, then split at the original UV boundaries.
        parts = [s for s in self.surfaces if s[-1]]
        if not parts:
            return
        starts = np.cumsum([0]+[len(s[0]) for s in parts[:-1]])
        p = np.concatenate([s[0] for s in parts])
        n = np.concatenate([s[1] for s in parts])
        faces = np.concatenate([s[3]+start for s,start in zip(parts,starts)])
        shade = visibility(p,n,faces)
        for s,start in zip(parts,starts):
            s[4][:] *= shade[start:start+len(s[0]),None]

    def _emit(self,pos,norms,uv,faces,colours,name,base,normal,orm,ao):
        zero = np.linalg.norm(norms, axis=1) < .01
        norms[zero] = [0,1,0]
        attributes = dict(POSITION=self.accessor(pos), NORMAL=self.accessor(norms),
                          TEXCOORD_0=self.accessor(uv), COLOR_0=self.accessor(colours))
        mats = self.data['materials']
        pbr = dict(metallicFactor=0., roughnessFactor=.78)
        mat = dict(name=name, doubleSided=True, pbrMetallicRoughness=pbr)
        tag = str(len(mats))
        if base is not None:
            pbr['baseColorTexture'] = self.image(base.convert('RGB'), tag+'paint')
        if normal is not None:
            mat['normalTexture'] = self.image(normal.convert('RGB'), tag+'n')
        if orm is not None:
            pbr['metallicRoughnessTexture'] = self.image(orm.convert('RGB'), tag+'rough')
            pbr['metallicFactor'] = pbr['roughnessFactor'] = 1.
        mats.append(mat)
        self.data['meshes'][0]['primitives'].append(dict(attributes=attributes, material=len(mats)-1,
                                                         indices=self.accessor(faces.ravel(), True)))

    def write(self):
        self._shade()
        for surface in self.surfaces:
            self._emit(*surface)
        self.data['buffers'] = [{'byteLength':len(self.blob)}]
        info = json.dumps(self.data, separators=(',',':')).encode('utf8')
        info += b' '*(-len(info)%4)
        with (ART/(self.key+'.glb')).open('wb') as f:
            f.write(struct.pack('<4sIII4s', b'glTF', 2, 28+len(info)+len(self.blob), len(info), b'JSON'))
            f.write(info)
            f.write(struct.pack('<I4s', len(self.blob), b'BIN\0'))
            f.write(self.blob)
