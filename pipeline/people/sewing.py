# [FICTIONAL] The shape, folds and appearance of clothing are authored for the game rig.
"""Lay out garment seams in bind space, then transfer them to the cut pieces."""
import cv2
import numpy as np
from panels import hand_panels, head_panel
from rig import smooth


def tailor(piece):
    v,t,f=piece
    v=v+[0.,1.874,0.]; t=t.copy()
    head=head_panel(v,f); gloves=hand_panels(v,t)
    # Raster the actual indexed UV triangles. A hull interpolator crosses the
    # gaps between pieces and gives the same scar to both sides of a seam.
    uv=t*1024.-.5
    xyz=np.zeros((1024,1024,4),dtype='f')
    attr=np.column_stack((v*1000.,gloves))
    for tri in f[~head[f[:,0]]]:
        a,b,c=uv[tri]; d=b-a; e=c-a
        det=d[0]*e[1]-d[1]*e[0]
        if abs(det)<.001: continue
        x0,y0=np.ceil(np.minimum(np.minimum(a,b),c)).astype(int).clip(0,1023)
        x1,y1=np.floor(np.maximum(np.maximum(a,b),c)).astype(int).clip(0,1023)+1
        py,px=np.ogrid[y0:y1,x0:x1]; px=px-a[0]; py=py-a[1]
        l=(px*e[1]-py*e[0])/det; m=(py*d[0]-px*d[1])/det
        mask=(l>=0)&(m>=0)&(l+m<=1)
        p,q,r=attr[tri]
        xyz[y0:y1,x0:x1][mask]=p+l[mask,None]*(q-p)+m[mask,None]*(r-p)
    # Pad to the nearest occupied pixel, including the boot toes and wrist.
    empty=(xyz[:,:,1]==0).astype('uint8')
    _,ids=cv2.distanceTransformWithLabels(empty,cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL)
    return xyz[empty==0][ids-1].transpose(2,0,1).copy()


def relief(normal,height):
    normal[:,:,0]-=cv2.Sobel(height,cv2.CV_32F,1,0,scale=13.)
    normal[:,:,1]+=cv2.Sobel(height,cv2.CV_32F,0,1,scale=13.)


def assemble(pos,dyes,printcloth,rough,normal,faded,grey,n):
    x,y,z,glove=pos
    a=np.abs(x); side=np.sign(x)
    arm=(a>210.)&(y>1070.)
    leg=y<1060.
    knee=smooth((y-394.)/90.)*smooth((724.-y)/137.)*smooth((z+50.)/100.)
    fold=np.clip((grey.astype('f')+5.)/72.,.38,1.04)
    fold[grey>100.]=.99
    # Cotton shirt, looser patterned trousers and separate undersleeves. Rather
    # than dark holes in the cloth, let the sculpt and the folded hem do the work.
    printed=np.where(arm,smooth((495.-a)/98.),np.where(leg,1.,.16))
    printed*=[.74,.59,.75,.51][n]
    printed*=1.-knee*.41
    color=dyes[0]+(printcloth-dyes[0])*printed[...,None]
    color*=(.86+.14*leg+.07*arm+.025*side)[...,None]
    color*=np.where(arm,fold,.74+fold*.26)[...,None]
    rough[:]=216.+faded*.68
    height=np.zeros_like(y)
    light=np.zeros_like(y)

    def welt(distance,along,mask,width=1.):
        d=np.abs(distance)/width
        trough=np.exp(-(d/2.2)**2)
        rolled=np.exp(-((d-4.)/2.3)**2)
        tack=smooth((np.cos(along*.89)+.48)*3.)*rolled
        height[:]+=(.5*rolled+.45*tack-.72*trough)*mask
        light[:]+=(13.*rolled+24.*tack-32.*trough)*mask

    # Bias-cut reinforcement above the knee, side seam and double turned cuff.
    axis=164.-(y-552.)*.095
    welt(z+24.+.069*(y-580.)+6.*np.sin(y*.017+side),y,leg&(a>axis),1.22)
    welt(y-677.+.32*(a-172.)+side*8.,x,(z>5)&leg)
    welt(y-438.-.11*(a-175.),x,(z>-42)&leg)
    welt(y-249.+.22*z+4.*np.sin(.05*x),x+z,leg)
    # Tension radiates out of the knee, with a quieter panel directly across
    # the patella. Work in mm so the folds meet across neighbouring UV islands.
    angle=np.arctan2(z+53.,a-axis)
    bend=smooth((y-192.)/92.)*smooth((1030.-y)/85.)*(1.-.66*knee)
    wave=y+23.*np.cos(angle)+9.*np.sin(2.*angle+.019*y)+side*6.
    crease=np.zeros_like(y)
    for h,tilt,width in [(254.,.19,9.),(315.,-.32,11.),(404.,.47,12.),
                         (505.,-.42,10.),(599.,.32,11.),(709.,.54,13.),(869.,-.46,16.)]:
        d=(wave-h+(a-axis)*tilt+5.*np.cos(angle+side+h*.1))/width
        ridge=np.exp(-((d-1.18)/1.27)**2)
        valley=np.exp(-(d/.72)**2)
        crease+=(ridge-.98*valley)*(.7+.29*np.sin(angle+h*.026))
    crease*=bend
    height+=crease*1.18
    light+=crease*22.
    rough[:]-=7.+np.maximum(crease,0.)*21.
    # Sleeve seams follow the outside of the arm as it turns into the wrist.
    sy=np.interp(a,[210,340,430,540,620],[1549,1450,1353,1294,1239]).astype('f')
    sz=np.interp(a,[210,340,430,540,620],[-50,-78,-95,-55,-9]).astype('f')
    welt(a-305.-(y-1500.)*.7+side*4.,z,arm)
    welt(a-454.-(y-1350.)*.57,z,arm)
    welt(y-sy-23.+.2*(z-sz),a,arm&(z>sz))
    elbow=np.exp(-((a-448.)/64.)**2)*arm
    angle=np.arctan2(z-sz,y-sy)
    twist=np.sin(.138*a+.64*angle+1.6*side)+.41*np.sin(.24*a-1.7*angle)
    height+=twist*elbow*.47
    light+=twist*elbow*9.
    # Dried road dust settles into the raised twill, mostly at the cuffs and knee.
    dust=(.52*smooth((424.-y)/237.)+.28*knee+.16*elbow)*np.clip(.83+faded*.044,.25,1.4)
    color+=(np.array([166.,144.,112.])-color)*dust[...,None]
    color+=light[...,None]
    # Suede boot uppers, darker sole and rolled tongue. Preserve the original
    # stitched boot normal, not the blue-black colour of the source texture.
    boot=(y<242.)&(grey<51.)
    sole=smooth((34.-y)/14.)
    leather=np.array([117.,94.,70.]) if n in (0,3) else np.array([87.,78.,64.])
    tone=.64+.009*grey+.071*np.sin(.11*y)+.15*smooth((z-10.)/70.)-.38*sole
    color[boot]=leather*tone[boot,None]
    rough[boot]=185.+faded[boot]
    # Every finger now carries the print rather than borrowing a black speck
    # from the palm. Nubuck tips, patched knuckles and a contrasting thumb.
    hand=glove>.5
    px=a-616.; py=y-1239.; pz=z+12.
    length=.8033*px-.4642*py+.3731*pz; width=-.4213*px+.9069*pz
    suede=dyes[1]*.61+np.array([106.,85.,65.])*.39
    tip=smooth((length-141.)/23.)
    palm=smooth((width-35.)/18.)
    # Supple palms with narrower, darker sides between finger stalls.
    stall=1.-np.cos(.174*(width+7.)-.015*length)
    ribs=smooth((length-85.)/37.)*stall
    knuckle=np.exp(-((length-102.+.19*width)/17.)**2)
    welt(length-93.+.19*width,width,hand,.79)
    welt(width-40.-.13*(length-90.),length,hand,.75)
    welt(length-38.+.19*width,width,hand)
    tone=1.-tip*.18-palm*.19-.18*ribs-.17*knuckle-.15*smooth((61.-length)/32.)
    height[hand]-=ribs[hand]*.82
    color[hand]=suede*tone[hand,None]+light[hand,None]*.6
    rough[hand]=203.+faded[hand]
    normal[hand]=[128.,128.,255.]
    relief(normal,height)
    return color
