"""[FICTIONAL] Orthorectify the open cliff scan for a closed outcrop.

The source is one side of a rock face. Recover its occlusion, relief and
stone bedding, then carry those features around a separate closed volume.
"""
import sys
import numpy as np
import cv2 as cv
from scipy.ndimage import distance_transform_edt
from scipy.spatial.transform import Rotation
from fetch import WORK, ROOT
sys.path.insert(0, str(ROOT / '.work/tools/field98'))
import moderngl as gl

VERT = """#version 330
in vec3 xyz;
in vec2 tex;
out vec2 uv;
out vec3 point;
void main() {
    uv=tex;
    point=xyz;
    gl_Position=vec4(xyz.x,xyz.y,-xyz.z,1.);
}
"""
FRAG = """#version 330
in vec2 uv;
in vec3 point;
uniform sampler2D rock;
uniform sampler2D norms;
uniform sampler2D arm;
layout(location=0) out vec4 surface;
layout(location=1) out vec4 grain;
layout(location=2) out float depth;
void main() {
    surface=vec4(texture(rock,uv).rgb,1.);
    grain=vec4(texture(norms,uv).xy,texture(arm,uv).gr);
    depth=point.z;
}
"""
OUT=WORK/'plates'


def project(color=None, normal=None, arm=None):
    from mesh import scan
    model, faces=scan('rock_face_02')
    xyz=model[:,:3].copy()
    # The scan normal faces both uphill and out from the wall.
    xyz=xyz @ Rotation.from_rotvec([.439,0.,0.]).as_matrix().T
    xyz-=.5*(xyz.max(0)+xyz.min(0))
    xyz*=1.989/np.ptp(xyz,0)
    ctx=gl.create_standalone_context()
    size=(2048,2048)
    frame=ctx.framebuffer((ctx.texture(size,4),ctx.texture(size,4),ctx.texture(size,1,dtype='f4')),
                          ctx.depth_renderbuffer(size))
    frame.use()
    frame.clear()
    ctx.enable(gl.DEPTH_TEST)
    shader=ctx.program(vertex_shader=VERT,fragment_shader=FRAG)
    binds=[]
    for i,(uniform,values) in enumerate(zip(['rock','norms','arm'],[color,normal,arm])):
        if values is None: values=np.ones((2,2,3),'f')
        tex=ctx.texture((values.shape[1],values.shape[0]),3,np.rint(255*values).astype('u1').tobytes())
        tex.build_mipmaps()
        tex.filter=(gl.LINEAR_MIPMAP_LINEAR,gl.LINEAR)
        tex.use(i)
        shader[uniform]=i
        binds.append(tex)
    data=ctx.buffer(np.hstack([xyz,model[:,6:8]]).astype('f').tobytes())
    tris=ctx.buffer(faces.astype('i').tobytes())
    vao=ctx.vertex_array(shader,[(data,'3f 2f','xyz','tex')],tris)
    vao.render()
    diffuse=np.frombuffer(frame.read(attachment=0,components=4),'u1').reshape(2048,2048,4)
    detail=np.frombuffer(frame.read(attachment=1,components=4),'u1').reshape(2048,2048,4)
    depth=np.frombuffer(frame.read(attachment=2,components=1,dtype='f4'),'f').reshape(2048,2048)
    ctx.release()
    return diffuse,detail,depth

def plates(color, normal, arm):
    diffuse,grain,depth=project(color,normal,arm)
    # The central rectangle contains measured stone on every row. Fade
    # opposite edges together over the first seam of a complete revolution.
    uv=np.linspace(0.,1.,2048,endpoint=False,dtype='f')
    x,y=np.meshgrid(.273+uv*.463, .063+uv*.845)
    x2=np.minimum(x+.463,.814)
    weight=1.-np.minimum(uv/.16,1.)
    weight=weight*weight*(3.-2.*weight)
    def tile(img):
        a=cv.remap(img,2048*x,2048*y,cv.INTER_CUBIC)
        b=cv.remap(img,2048*x2,2048*y,cv.INTER_CUBIC)
        return a+(b-a)*(weight[None,:,None] if img.ndim==3 else weight[None,:])
    # Fill any narrow gaps at scan boundaries with their closest return.
    iy,ix=distance_transform_edt(diffuse[...,3]==0,return_distances=False,return_indices=True)
    h=tile(depth[iy,ix])
    h=cv.resize(h,(512,512),interpolation=cv.INTER_AREA)
    plane=cv.GaussianBlur(np.tile(h,(1,3)),(0,0),sigmaX=43.,sigmaY=47.)[:,512:1024]
    residual=np.clip(h-plane,-.39,.39)
    np.save(OUT/'beds.npy',residual)
    shade=tile(diffuse[iy,ix,:3].astype('f')/255.)
    field=tile(grain[iy,ix].astype('f')/255.)
    # Preserve the photographed value and minerals under the warmer
    # sun. Moss on this scan is subdued on the exposed sandstone.
    lum=shade@np.array([.271,.638,.091],'f')
    tint=lum[...,None]*np.array([1.16,.982,.852],'f')
    shade=.21*shade+.79*tint
    detail=field[...,:2]*2.-1.
    n=np.dstack((detail,np.sqrt(np.maximum(0.,1.-np.sum(detail**2,axis=-1)))))
    return np.clip(shade,0.,1.),n,field[...,2],field[...,3]


def volume(span, variant):
    from mesh import batch
    # Erode a superelliptic profile with several repetitions of the
    # recovered relief. The bedding lines run through the vertical faces.
    # A rounded cap and an embedded foot close the volume all the way round.
    steps, height=239,118
    v,u=np.meshgrid(np.linspace(0.,1.,height),np.linspace(0.,1.,steps+1),indexing='ij')
    a=u*2*np.pi
    phase=variant*1.37+.09
    c,s=np.cos(a),np.sin(a)
    mode=[4.6,2.39,3.64,2.81,5.073][variant]
    width=(abs(c)**mode+abs(s)**mode)**(-1./mode)
    width*=1.+.097*np.sin(3.*a+phase)+.056*np.cos(7.*a-phase*.63)+.038*np.sin(12.*a+phase)
    x=u*(4+variant%2)+.12*v+.063*np.sin(3.*a+phase)+.12*variant
    y=.104+v*.755+.056*np.cos(a+phase)+.032*np.cos(3.*a-phase+v)
    y+=.011*np.sin(7.*a+phase+3.76*v)+.013*np.sin(5.*a-1.66*v+phase)
    scan=np.load(OUT/'beds.npy')
    layer=cv.remap(scan,(512*(x%1.)).astype('f'),(511*y).astype('f'),cv.INTER_LINEAR,borderMode=cv.BORDER_WRAP)
    shoulder=[.794,.621,.735,.583,.829][variant]
    cap=np.clip((v-shoulder)/(1.-shoulder),0.,1.)
    width+=.336*layer+.014*np.sin(28.*y+.72*phase)+.009*np.sin(y*69.+.87*np.cos(a+phase))
    width+=.092*np.cos(5.*a+2.533*v+phase)
    width*=1.-(.116+.034*variant)*np.maximum(.0,np.cos(2.*a+phase))*v
    width*=np.maximum(.0001,1.-cap**1.328)**.724*(1.-[.118,.342,.189,.247,.131][variant]*v)
    wx=c*width
    wz=s*width
    # Weather the cap into ledges. Different dips and cut shoulders give
    # the skyline a low slab, a blunt spur or two exposed beds.
    slope=([-.217,.187,.113,-.153,.193][variant]*wx+.106*np.cos(phase)*wz)
    divide=wx*np.cos(phase)+wz*np.sin(phase)
    step=.062*np.tanh(17.*(divide+.153))+.031*np.tanh(22.*(wz-.447))
    broken=.039*np.sin(6.*wx+phase)*np.sin(4.*wz+phase)+.017*np.cos(19.*wx-7.*wz)
    rise=v-.149*cap**1.293+.016*layer
    rise+=(slope*.69+step*.843+broken*.51)*(.36*v+.64*np.clip((v-.639)/.268,0.,1.))
    p=np.stack([wx+.213*v*np.cos(phase),rise,wz-.191*v*np.sin(phase)],axis=2)
    p-=(p.max((0,1))+p.min((0,1)))*.5
    p*=span*np.array([1.,1.237,1.])/np.ptp(p,axis=(0,1))
    p[:,:,1]+=span[1]-p[:,:,1].max()
    q=np.arange((height-1)*(steps+1)).reshape(height-1,steps+1)[:,:-1].reshape(-1,1)
    t=(q+[0,steps+1,1,1,steps+1,steps+2]).reshape(-1,3)
    # Close both end rings. Their centres sit under the cap and foundation.
    p=p.reshape(-1,3)
    top,bottom=len(p),len(p)+1
    p=np.vstack((p,p[-steps:].mean(0),p[:steps].mean(0)))
    i=np.arange(steps)
    t=np.vstack((t,np.column_stack((i*0+top,top-steps+i,top-steps+i-1)),
                 np.column_stack((i*0+bottom,i,i+1))))
    uv=np.vstack((np.stack([x,y],axis=2).reshape(-1,2),[.5,.97],[.5,.04]))
    norm=np.zeros_like(p)
    normals=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]])
    for idx in t.T:
        np.add.at(norm,idx,normals)
    seam=np.arange(height)*(steps+1)
    norm[seam]+=norm[seam+steps]
    norm[seam+steps]=norm[seam]
    from mesh import units
    return batch(p,units(norm),uv,3),t
