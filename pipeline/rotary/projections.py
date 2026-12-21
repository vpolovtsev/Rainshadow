"""[FICTIONAL] Reconstruct the outer paint surface for each orthographic chart.

Cast using the actual high-poly skin, keeping the nearest depth across a UV
boundary. Build the camouflage in body space so the fields fold across the
chine, around the cowl and under the nose before any lettering is applied.
"""
import numpy as np
import cv2
from embreex import rtcore_scene
from embreex.mesh_construction import TriangleMesh
from rake import LONG, INSET
from airframes import merged


def space(name,index,u,v):
    fore,aft=LONG[name]
    x,y,z=([None,v,1.-u],[None,v,u],[1.-v,None,u],[v,None,u],[u,v,None],
           [1.-u,v,None])[index]
    k=index//2
    values=[x,y,z]
    values[k]=float(index%2==0) if index<2 else float(index%2==1)
    x,y,z=values
    return np.stack(np.broadcast_arrays((x-.5)*7.86,3.35-5.85*y,
                  fore+z*(aft-fore)),axis=-1).astype('f')


class Guide:
    def __init__(self,name,panels,unproject=space):
        self.unproject=unproject
        self.name=name
        self.surface=merged(panels)
        self.scene=rtcore_scene.EmbreeScene()
        self.obj=TriangleMesh(self.scene,self.surface.position,self.surface.faces)

    def grid(self,index,w,h):
        # Half-rate geometry is sufficient for the base coat. Fine marks
        # and the physical response are subsequently painted at full size.
        k=index//2
        v,u=np.mgrid[:h//2,:w//2].astype('f')*2.+1.
        p=self.unproject(self.name,index,(u-INSET)/(w-INSET*2),(v-INSET)/(h-INSET*2))
        origin=p.reshape(-1,3)
        ray=np.zeros_like(origin)
        ray[:,k]=(-1.,1.,-1.,1.,1.,-1.)[index]
        hit=self.scene.run(origin,ray,output=1)
        ok=hit['primID']>=0
        depth=origin[:,k]+ray[:,k]*np.where(ok,hit['tfar'],0.)
        # Extend the closest valid colour into chart padding. Avoid a halo
        # when mips blend boundary texels with the empty part of a chart.
        mask=(~ok).astype('uint8').reshape(v.shape)
        dist,labels=cv2.distanceTransformWithLabels(mask,cv2.DIST_L2,5,
                 labelType=cv2.DIST_LABEL_PIXEL)
        ext=np.zeros(labels.max()+1,'f')
        ext[labels.ravel()[ok]]=depth[ok]
        p[:,:,k]=ext[labels]
        return (*np.moveaxis(cv2.resize(p,(w,h)),2,0),cv2.resize(dist,(w,h)))
