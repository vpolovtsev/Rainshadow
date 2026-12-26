"""[FICTIONAL] Render distance proxies off screen from the close geometry."""
from math import pi, cos, sin
import sys
import numpy as np
import cv2 as cv
from mesh import ROOT, WORK, MATERIALS, size, batch, tag, join
sys.path.insert(0, str(ROOT / '.work/tools/field98'))
import moderngl as gl

S = 192
PITCH = 204
EDGE = S*4
ATLAS = 2048

VERT = """#version 330
in vec3 point;
in vec3 norm;
in vec2 tex;
in vec2 layer;
in vec4 dye;
out vec3 uv;
out float ao;
out float mask;
uniform mat4 view;
void main() {
    uv = vec3(tex, layer.x - 6.);
    gl_Position = view * vec4(point,1.);
    ao = dye.g * 1.35 * (.656 + .344*clamp(norm.y*.6+.54,0.,1.));
    mask = layer.y;
}
"""
FRAG = """#version 330
in vec3 uv;
in float ao;
in float mask;
uniform sampler2DArray field;
out vec4 out_color;
void main() {
    vec4 s=texture(field,uv);
    if (s.a < .395 && mask>.5) discard;
    out_color=vec4(s.rgb*sqrt(ao),1.);
}
"""


class Photographer:
    def __init__(self):
        self.sheet = np.zeros((ATLAS, ATLAS, 4), 'u1')
        self.ctx = gl.create_standalone_context()
        self.shader = self.ctx.program(vertex_shader=VERT,fragment_shader=FRAG)
        self.frame = self.ctx.simple_framebuffer((EDGE, EDGE), components=4)
        self.frame.use()
        self.ctx.enable(gl.DEPTH_TEST)
        images = []
        for i in range(6,11):
            p = WORK / 'plates' / ('paint%d.rgba' % i)
            with p.open('rb') as f:
                images.append(f.read(2048*2048*4))
        self.plate = self.ctx.texture_array((2048,2048,5),4,b''.join(images))
        self.plate.build_mipmaps()
        self.plate.filter = (gl.LINEAR_MIPMAP_LINEAR, gl.LINEAR)
        self.plate.use(0)
        self.shader['field'].value=0

    def render(self,zone,variant,pair):
        v,idx = pair
        vbo = self.ctx.buffer(v.astype('f').tobytes())
        ibo = self.ctx.buffer(idx.astype('i').tobytes())
        vao = self.ctx.vertex_array(self.shader,[(vbo,'3f 3f 2f 2f 4f','point','norm','tex','layer','dye')],ibo)
        slices = []
        for i in range(4):
            # Three vertical and one overhead slice preserve the volume
            # at both the standard RTS pitch and a low observer's view.
            angle = pi*i/3
            across = np.array([cos(angle),0.,sin(angle)]) if i < 3 else np.array([1.,0.,0.])
            up = np.array([0.,1.,0.]) if i<3 else np.array([0.,0.,-1.])
            out = np.cross(across,up)
            space = np.stack([across,up,-out])
            p = v[:,:3] @ space.T
            origin = (p.max(0)+p.min(0))*.5
            radius = np.ptp(p,0)*.513
            matrix = np.eye(4)
            matrix[:3,:3] = space / radius[:,None]
            matrix[:3,3] = -origin/radius
            self.shader['view'].write(matrix.T.astype('f').tobytes())
            self.frame.clear()
            vao.render()
            shot = self.frame.read(components=4,alignment=1)
            raw = np.frombuffer(shot,'u1').reshape(EDGE,EDGE,4)
            image = cv.resize(raw.astype('f'),(S,S),interpolation=cv.INTER_AREA)
            image[:,:,:3] *= 255./np.maximum(image[:,:,3:],1.)
            # Pull colour into transparent borders before mip generation.
            alpha = image[:,:,3]
            assert np.count_nonzero(alpha>125)>S*S*.046
            for _ in range(4):
                image[:,:,:3] = np.where((alpha>0)[:,:,None],image[:,:,:3],
                                           cv.dilate(image[:,:,:3],np.ones((3,3),'u1')))
            x = (2*variant+i%2)*PITCH+6
            y = (2*zone+i//2)*PITCH+6
            self.sheet[y:y+S,x:x+S] = np.rint(image).clip(0,255).astype('u1')
            # The first raster line is the lower edge in GL and v=0 in
            # Godot. Map v=0 to the corresponding lower vertex here.
            quad = np.array([[-1,-1,0],[1,-1,0],[1,1,0],[-1,1,0]],'f')
            uv = ((quad[:,:2]+1)*(S*.5)+[x,y])/ATLAS
            corners = (quad*radius + origin) @ space
            normals = np.tile(out,(4,1))
            verts = batch(corners,normals,uv,0,3)
            slices.append(tag((verts,np.array([[0,1,2],[0,2,3]])),1))
        vao.release()
        vbo.release()
        ibo.release()
        return join(*slices)

    def save(self):
        p = WORK / 'plates/crowns.png'
        assert cv.imwrite(str(p),cv.cvtColor(self.sheet,cv.COLOR_RGBA2BGRA))
        self.plate.release()
        self.frame.release()
        self.ctx.release()
