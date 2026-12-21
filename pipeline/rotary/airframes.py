"""[FICTIONAL] Art-space coordinates for the rotary-wing subjects.

Loft the Changhe shape independently. Fit the three downloaded exteriors in
the same local frame. The image source list and modifications are recorded
in reference/rotary/SOURCES.txt. Z decreases towards the nose. No geometry
or pivot from this file feeds unit ratings, flight rules or AI.
"""
from pathlib import Path
import os
import sys
import numpy as np
from scipy.spatial.transform import Rotation

ROOT=Path(__file__).resolve().parents[2]
sys.path.append(str(ROOT/'pipeline/column'))
from source import Original, Panel
from foundry import (unit, spin, axis, merged, daylight, Skin, rgb,
                     BOOT, CASTING, DARK, DULL, PIN, LENS, RUBBER, PRISM, FIXED)

LIBRARY=ROOT/'reference/rotary/original'
OUTPUT=ROOT/'assets/units/flight'
FLEET=('apache','storm','hind','cobra')
SOURCES={'apache':'3bc9b90cc','cobra':'a30fb981e','hind':'5d0b5d8dc'}
# Remove the fixed rotor blades, static crew and coplanar inner faces.
# On the Apache the inward glass is split between five primitives. On the
# Hind both sides of a window occupy the same plane with reversed winding.
OMIT={
    'apache': {5,6,7,8,77,78,92,93,94,95,96,97,98,99,100,101,102,103,132,134,135,137,138},
    'hind': {*range(5,50),59,62,65,71,75,81,87,93,231,239,240,241,242,243},
    # The SeaCobra study has the early nose, compact twin exhausts and
    # a single pair of pods. Replace the donor's forward sight, long
    # cowl and outer racks. Old model lamps are coplanar alpha cards.
    'cobra': {*range(10),17,23,74,75,77,78,79,80,81,82,83,96,107,108,
              109,110,111,113,118,182,183,184,185,186,351,13,14,15,16,19,20,22,24,25,26,27,28,39,40,42,49,50,51,
              52,53,54,99,102,242,266,299,420,*range(423,431),438,439,440,441},
}
PANES={
    'apache': {3},'hind': {181,314,317},'cobra': {30,33,35,47,246},
}
ROTATING={
    'apache': {128,129,130,131,139},
    'hind': {66,67,68,69,70,72,73,74,76,77,78,79,80,82,83,84,85,86,88,89,90,91,92,94,95,99,100,101},
    'cobra': {41,101},
}
TAIL={
    'apache': {73,76,150},'hind': {57,58,60,61,63,64,210},'cobra': {21,243},
}
PIVOT={
    'apache': ((0.,2.182,-1.388),(-1.028,1.91,7.466)),
    'storm':  ((0.,2.164,-.83),(.518,1.814,7.107)),
    'hind':   ((0.,2.027,-1.323),(-.619,2.19,9.287)),
    'cobra':  ((0.,1.913,-1.13),(.609,.94,7.75)),
}
# Hue anchors are linear colours for the new finish. Deep recesses,
# attachments and tinted windows have separate shading.
TINT={'apache':'595749','storm':'454744','hind':'8b8a61','cobra':'b79f79'}
BLUE=rgb('253a40')
FRAME=rgb('353633')
PIT=rgb('252727')
RIM=rgb('494842')
BRIGHT=rgb('a09882')


def imported(name,library=LIBRARY):
    src=Original(SOURCES[name],library)
    if name=='apache':
        origin=[-.016,4.44,-.01546]
        turn=-np.pi*.5
        shift=[0.,2.182,-1.388]
    elif name=='cobra':
        origin=[-1.0794,3.37,-2.6834]
        a,b=[src.panels[i].position.mean(0) for i in (33,35)]
        turn=np.arctan2((b-a)[2],(b-a)[0])
        shift=[-.006575,2.21,-1.13]
    elif name=='hind':
        origin=[-1.329,4.11,-.22]
        turn=np.arctan2(2.545,3.296)+np.pi
        shift=[0.,2.04,-1.652]
    matrix=spin('y',turn)
    src.transform(matrix,np.asarray(shift)-matrix@origin)
    if name=='hind':
        centre=spin('y',-np.arctan(.054306))
        src.transform(centre,[-.01362,0.,0.])
    return src


class Frame:
    def __init__(self,name):
        self.name=name
        self.base=rgb(TINT[name])
        self.skin=Skin()
        self.trim=Skin()
        self.glass=Skin()
        self.hub=Skin()
        self.tail=Skin()
        self.cabin=Skin()
        self.fore=Skin()
        self.spare={}
        self.crown,self.axis=map(np.asarray,PIVOT[name])

    def parts(self):
        return [self.skin,self.trim,self.glass,self.hub,self.tail,self.cabin,self.fore,*self.spare.values()]

    def geometry(self):
        return [p for s in self.parts() for p in s.parts]


def pieces(name,library=LIBRARY):
    src=imported(name,library)
    for i,p in enumerate(src.panels):
        if i in OMIT[name]:
            continue
        # Several donor meshes contain unreferenced or degenerate triangles.
        a,b,c=p.position[p.faces.T]
        area=np.linalg.norm(np.cross(b-a,c-a),axis=1)
        if area.max()<1e-9:
            continue
        p=p.crop(area>1e-9)
        p.position=p.position.astype('f')
        p.normal=p.normal.astype('f')
        p.uv=p.uv.astype('f')
        yield i,p,src
