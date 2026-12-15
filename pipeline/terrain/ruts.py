"""[FICTIONAL] Build a non-directional detail texture for fresh wheel ruts.

Use the CC0 Muddy Tracks maps by Amal Kumar. Remove the broad track from
the scan so the game's moving contact supplies the orientation and width.
"""
from pathlib import Path
import numpy as np
import cv2

ROOT=Path(__file__).resolve().parents[2]
RAW=ROOT/'reference/terrain'
DEST=ROOT/'assets/terrain'
cv2.setNumThreads(1)

def pack():
    def read(channel):
        path=RAW/('muddy_tracks_'+channel+'_2k.'+('png' if channel=='disp' else 'jpg'))
        source=cv2.imread(str(path),cv2.IMREAD_UNCHANGED)
        assert source.shape[:2]==(2048,2048)
        if source.ndim==3: source=source[...,::-1]
        return source.astype(np.float32)/np.iinfo(source.dtype).max
    def small(a):
        return cv2.resize(a,(1024,1024),interpolation=cv2.INTER_AREA)
    def grain(a):
        # Wrap across the source seams before removing broad illumination.
        pad=cv2.copyMakeBorder(a,39,39,39,39,cv2.BORDER_WRAP)
        return a-cv2.GaussianBlur(pad,(73,73),10.)[39:-39,39:-39]
    normal=small(read('nor_gl')[...,:2])
    light=small(read('diff')@np.float32([.265,.61,.125]))
    arm=small(read('arm'))
    clay=grain(small(read('disp')))
    # X and Z slopes. B is relief and cavity brightness and A is roughness.
    detail=.5+grain(normal)*np.float32([1.,-1.])
    radiance=.5+grain(light)*2.66+.54*grain(arm[...,0])+clay*1.66
    rough=.66+.79*grain(arm[...,1])+.78*clay
    tile=np.dstack([detail,radiance,rough])
    field=np.rint(np.clip(tile,0.,1.)*255).astype('uint8')
    assert field.shape==(1024,1024,4) and np.all(field.std(axis=(0,1))>7)
    target=DEST/'rut_grain.bin'
    target.write_bytes(field.tobytes())
    print(target.name,field.mean(axis=(0,1)).round(2),field.std(axis=(0,1)).round(2))

if __name__=='__main__': pack()
