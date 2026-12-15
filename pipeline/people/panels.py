# [FICTIONAL] The shape, folds and appearance of clothing are authored for the game rig.
"""Cut marks shared by the UV painter and Blender. Units: Y-up metres."""
import numpy as np
from rig import BIND


def head_panel(v, faces):
    # Flood the separate cranial and ocular shells, stopping at the neck seam.
    head=v[:,1]>1.74
    while True:
        joint=head[faces]
        boundary=joint.any(1)&~joint.all(1)
        if not boundary.any(): return head
        head[faces[boundary]]=True


def hand_panels(v, t):
    # The artist's gloves collapse the fingers to almost a single texel. Recut
    # inside the same two isolated islands *before* curling the fingers.
    u,w=t.T*1024.
    left=(u>390)&(u<530)&(w>870)
    right=(u>605)&(u<749)&(w>683)&(w<830)
    for hand,cx,cy in [(left,458,944),(right,677,756)]:
        p=v[hand].copy()
        p[:,0]=np.abs(p[:,0]); p-=BIND['LHand']
        length=p@np.array([.8033,-.4642,.3731])
        width=p@np.array([-.4213,0.,.9069])
        t[hand,0]=(cx+(width-.014)*568.)/1024.
        t[hand,1]=(cy+(length-.090)*476.)/1024.
    return left|right
