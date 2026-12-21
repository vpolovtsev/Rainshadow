"""[FICTIONAL] Independent projection of the rotary-wing paint charts.

Two elevation strips, a plan, underside and separate end caps. Assign
tangents on geometric normals so panel seams follow the sheet edges.
"""
import numpy as np
from airframes import Panel

WIDTH=4096
HEIGHT=4096
# atlas address, inset, horizontal and vertical limits
CHARTS=[
    (0,0,4096,896),(0,896,4096,1792),
    (0,1792,4096,2624),(0,2624,4096,3456),
    (0,3456,2048,4096),(2048,3456,4096,4096)]
INSET=12
# Camera looks down negative Z. Mirror the strip on the far side.
LONG={'apache':(-6.60,8.95),'storm':(-6.93,8.703),
      'hind':(-8.27,10.78),'cobra':(-6.79,8.22)}


def coords(name,vertices):
    x,y,z=vertices.T
    fore,aft=LONG[name]
    return np.stack([.5+x/7.86,(3.35-y)/5.85,(z-fore)/(aft-fore)],axis=1)


def chart(name,p,rectangles=CHARTS,project=coords):
    face=p.faces
    points=p.position[face]
    a,b,c=points.transpose(1,0,2)
    n=np.cross(b-a,c-a)
    front=np.abs(n[:,2])>np.linalg.norm(n[:,:2],axis=1)*1.21
    top=np.abs(n[:,1])>np.abs(n[:,0])
    ids=np.where(front,4+(n[:,2]>0),np.where(top,2+(n[:,1]<0),(n[:,0]<0).astype(int)))
    # Split only the points at face boundaries. Extra UV vertices
    # preserve normals and coincident endpoints where a strip ends.
    corners=np.stack((np.broadcast_to(ids[:,None],face.shape),face),axis=2)
    split,mapping=np.unique(corners.reshape(-1,2),axis=0,return_inverse=True)
    index,point=split.T
    uv=np.zeros((len(index),2),'f')
    x,y,z=project(name,p.position[point]).T
    for i,(left,top,right,bottom) in enumerate(rectangles):
        u,v=[(1-z,y),(z,y),(z,1-x),(z,x),(x,y),(1-x,y)][i]
        pos=index==i
        uv[pos,0]=(left+INSET+(right-left-2*INSET)*u[pos])/WIDTH
        uv[pos,1]=(top+INSET+(bottom-top-2*INSET)*v[pos])/HEIGHT
    assert uv.min()>0. and uv.max()<1.
    return Panel(p.position[point],p.normal[point],uv,mapping.reshape(-1,3),0),point
