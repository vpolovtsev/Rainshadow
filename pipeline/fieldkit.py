"""[FICTIONAL] Shared field prop construction, surface tags and binary writer."""
from pathlib import Path
import sys
import struct
import numpy as np
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT / 'pipeline' / 'column'))
from detail import Detail,rgb
from export import visibility
from drape import SHALE
OUT = ROOT / 'assets' / 'fieldwork'
OUT.mkdir(parents=True,exist_ok=True)

STEEL, ZINC, BLACK, GOLD, WOOD, ROPE, RED, CREAM, ORANGE, CLOTH = map(
    rgb,['615f59','a3a097','252424','d9a62b','aa8254','8b775b','ad402b','d5d2bc','e96422','686350'])
METAL, CANVAS, OAK, PAINT, MESH = range(5)
TAPE, SHELL, BIB, GRIP = range(7,11)
PIN = 11
FORGED, SEAM = 15, 16


class Batch(Detail):
    def __init__(self):
        super().__init__()
        self.last = 0
        self.tags = []

    def mark(self, surface=METAL, start=0., end=2.):
        for p in self.parts[self.last:]:
            self.tags.append(np.tile([surface,start,end],(len(p.position),1)))
        self.last=len(self.parts)

    def beam(self,a,b,w,d,color):
        # Extruded tie with rolled top corners. Long axis along local X.
        axis=np.subtract(b,a)
        length=np.linalg.norm(axis)
        x=axis/length
        z=np.cross(x,[0,1,0] if abs(x[1])<.96 else [0,0,1])
        z/=np.linalg.norm(z)
        self.case(np.add(a,b)*.5,(length,w,d),color,min(w,d)*.126,np.stack([x,np.cross(z,x),z]).T)

    def save(self,name,scale=1.):
        self.mark()
        xyz=np.vstack([p.position for p in self.parts]).astype('f')
        normal=np.vstack([p.normal for p in self.parts]).astype('f')
        offset=np.cumsum([0]+[len(p.position) for p in self.parts[:-1]])
        tri=np.vstack([p.faces+n for p,n in zip(self.parts,offset)]).astype('i')
        shade=visibility(xyz*scale,normal,tri)[:,None]
        pigment=np.vstack(self.colours)*(.24+.76*shade)
        tags=np.vstack(self.tags)
        colors=np.c_[np.sqrt(np.clip(pigment,0,1)),np.ones(len(xyz))]
        uv=np.c_[tags[:,0],shade]
        with (OUT/(name+'.bin')).open('wb') as file:
            file.write(struct.pack('<II',len(xyz),tri.size))
            for arr in (xyz,normal,uv,tags[:,1:],colors):
                assert len(arr)==len(xyz) and np.isfinite(arr).all()
                file.write(arr.astype('<f4').tobytes())
            file.write(tri[:,::-1].astype('<u4').tobytes())
        print(name,len(tri),flush=True)
