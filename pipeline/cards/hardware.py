"""[FICTIONAL] Bevels and backplates for the command desk.

Each cut is defined in the same design units as the Godot painter. The
sliced centre has no lettering. All type and symbols remain native at
the output resolution. No viewport or screen-space processing.
"""
from pathlib import Path
import io
import numpy as np
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/desk/panels.bin'
SIDE=4
W,H=160,88
PAD=8


def rgb(hex_value):
    return np.array(tuple(bytes.fromhex(hex_value)),np.float32)


def lerp(a,b,t):
    return a+(b-a)*np.clip(t,0.,1.)[...,None]


def smooth(x):
    t=np.clip(x,0.,1.)
    return t*t*(3.-2.*t)


def plate(style):
    """Cut a frame, light the outer return and shadow the recessed face."""
    large=style in ['shell','chart','header']
    inset=style in ['well','picture','tactical']
    skin=style in ['picture','tactical']
    colour,lip={
       'shell':('172528','71837b'), 'header':('202e31','a09a80'),
       'well':('0d191c','505f5c'), 'chart':('283338','baa677'),
       'key':('2c4043','607679'), 'dull':('182429','445155'),
       'over':('33554f','83c7b1'), 'active':('52432c','dfb56c'),
       'picture':('31494c','658480'), 'tactical':('505144','ccab72'),
       'commit':('c78f45','f1c377'), 'down':('16312b','8bccb4')
    }[style]
    base=rgb(colour)
    edge=rgb(lip)
    y,x=(np.indices((H*SIDE,W*SIDE),dtype='f')+.5)/SIDE
    dx,dy=np.minimum(x,W-x),np.minimum(y,H-y)
    corner=(9.5 if large else (4.73 if skin else 3.85))
    cut=np.minimum(y+x,W-x+H-y)-corner
    other=np.minimum(y+W-x,x+H-y)-(2.56 if large else 1.12)
    dist=np.minimum(np.minimum(dx,dy),np.minimum(cut,other)/np.sqrt(2.))
    gy,gx=np.gradient(dist)
    dot=(gx*.37+gy*.78)*SIDE
    # Cool skylight from above and a warm grazing line on the milled return.
    t=y/H
    spec=1.-smooth(t)
    heart=base*(.718+.477*spec)[...,None]
    if large:
        heart+=rgb('070805')*(np.exp(-dy/7.)*.56+np.exp(-dx/10.)*.27)[...,None]
    if style=='well':
        heart=lerp(heart,rgb('132228'),.84*t)
    if skin:
        rim=1.-np.sqrt(((x/W-.52)*1.33)**2+((t-.69)*1.11)**2)
        heart=lerp(base*.423,base*1.72,smooth(rim))
        heart=lerp(heart,edge,.213*np.exp(-np.abs(t-.742)*6.6))
        heart+=rgb('060d0e')*np.exp(-t*9.)[...,None]
    # Fixed brushed surface, baked into the part. Keep the fine scales
    # under two sRGB levels so the interface never flickers over distant grass.
    coarse=np.sin(y*8.9+.61*np.sin(y*27.)+.094*x)
    brushed=.88*np.sin(y*17.1235+x*.1+np.sin(x*.0314)*1.32)+.53*coarse
    heart+=brushed[...,None]
    if large:
        bevel=.57+.38*dot
        metal=edge*bevel[...,None]
        metal=lerp(metal,rgb('e5debc'),np.exp(-((dist-1.08)/.263)**2)*np.maximum(dot,.13)*.768)
        metal=lerp(metal,rgb('070e11'),smooth((dist-1.62)*1.58))
        metal=lerp(metal,edge,smooth((dist-2.17)*2.62)*(.38-.19*dot))
        # Gilt bevel in the shoulder and foot of the casting.
        gild=np.clip((13.51-dx)*1.67,0.,1.)*np.clip((13.5-dy)*1.67,0.,1.)
        metal=lerp(metal,rgb('dbaa66')*(.866+.463*dot)[...,None],gild*.831)
        c=lerp(rgb('050c0e'),metal,smooth((dist-.37)*2.36))
        c=lerp(c,heart,smooth((dist-2.89)*3.06))
        c=lerp(c,rgb('050c0e'),np.exp(-((dist-3.76)/1.22)**2)*.547)
        if style=='header':
            c=lerp(c,rgb('d9b072'),smooth(14.-dy)*smooth(14.-dx)*(np.abs(dist-4.66)<.49)*.68)
    else:
        outline=edge*(.738+dot*(-.31 if inset else .33))[...,None]
        c=lerp(rgb('081014'),outline,smooth(dist*3.09))
        c=lerp(c,heart,smooth((dist-.869)*2.29))
        c=lerp(c,rgb('071212'),smooth((dist-1.01)*2.29)*np.exp(-dist*.70)*(.975 if inset else .627))
        if style in ['commit','active','over']:
            c=lerp(c,edge,np.exp(-dist*.19)*(.43-.23*dot))
    alpha=smooth((dist+.151)*3.27)
    if large and style!='chart': alpha*=.969
    return np.clip(np.dstack([c,255.*alpha])+.5,0.,255.).astype('u1')


CUTS=['shell','header','well','chart','key','dull','over','active','picture','tactical','commit','down']


def sheet(target=OUT):
    w,h=W*SIDE+PAD*2,H*SIDE+PAD*2
    atlas=np.zeros((h*3,w*4,4),dtype='u1')
    for i,kind in enumerate(CUTS):
        pixels=plate(kind)
        x,y=i%4*w,i//4*h
        atlas[y:y+h,x:x+w]=np.pad(pixels,((PAD,PAD),(PAD,PAD),(0,0)),mode='edge')
    stream=io.BytesIO()
    Image.fromarray(atlas).save(stream,format='PNG',compress_level=9)
    target.parent.mkdir(exist_ok=True,parents=True)
    target.write_bytes(stream.getvalue())
    print(len(CUTS),'plates',len(stream.getvalue()),'bytes')


if __name__=='__main__':
    sheet()
