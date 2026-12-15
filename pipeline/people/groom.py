"""[FICTIONAL] Fine skin relief and individual brow and beard strokes.

The main portraits carry colour and facial proportions. These two linear
fields supply smaller features at close range. No reference pixels are used.
"""
from pathlib import Path
import argparse

import cv2
import numpy as np
from scipy.ndimage import gaussian_filter
from portraits import CAST
from rig import OUT, smooth


def face(index, description):
    rng=np.random.default_rng(701903+index)
    skin,hair,beard,upper,age,smile,shape=description
    bands=np.zeros((768,896),np.uint8)

    def strokes(roots,ends,arc,tone):
        # Deposit on the chart with subpixel endpoints. Less pigment
        # at the tips leaves the lower layer visible between each fan.
        starts=np.rint(roots*16.).astype(np.int32)
        bends=np.rint((roots*.392+ends*.608+arc)*16.).astype(np.int32)
        tips=np.rint(ends*16.).astype(np.int32)
        for a,b,c,ink in zip(starts,bends,tips,tone):
            cv2.line(bands,tuple(a),tuple(b),int(ink),1,cv2.LINE_AA,4)
            cv2.line(bands,tuple(b),tuple(c),int(ink*.763),1,cv2.LINE_AA,4)

    # Top band covers 128 x 32 mm. Stay aligned with the warp and
    # expression of portraits.py. Fibres turn along each arch.
    for side in [-1.,1.]:
        qty=374+int(31*np.sin(index*1.73+side))
        cant=side*[.82,-.72,1.19,.67,-1.13][index%5]
        a=10.+rng.beta(1.976,2.11,qty)*48.
        w=(a-10.)/48.
        width=[3.6,4.6,5.7,3.5,4.9][index%5]
        arch=14.+cant*1.51-(a-38.)**2*.009+1.57*np.sin(index+a*.13)
        arch+=[0.,-1.2,-1.9,.67,-1.1][index%5]
        size=rng.uniform(.63,1.29,qty)
        fan=smooth((a-12.)/21.)
        hairline=rng.normal(0.,width*.394,qty)*(.66+.51*np.sin(np.pi*w))
        x=a*side
        y=32.-arch+hairline
        length=(2.1+3.21*fan+1.51*np.sin(np.pi*w))*size
        direction=np.arctan2(-3.7*(1.-fan)+.077*(a-32.),length)
        direction+=.11*np.sin(a*2.36+side)+rng.normal(0.,.146,qty)
        dx=side*length*np.cos(direction)
        dy=length*np.sin(direction)
        start=np.stack((x+64.,y),axis=1)*7.
        end=start+np.stack((dx,dy),axis=1)*7.
        arc=np.stack((rng.normal(.012,.097,qty),rng.normal(-.382,.185,qty)),axis=1)*7.
        col=rng.integers(129,255,qty)
        strokes(start,end,arc,col)
    bands[216:224]=0
    # Lower chart covers 140 x 85 mm. Set the follicles back from the
    # lip line. The stubble turns under the chin and around the mouth.
    count=27403
    x=rng.uniform(-68.,68.,count)
    y=rng.uniform(38.,121.,count)
    a=abs(x)
    s=np.tanh(x*.156)
    cant=s*[.82,-.72,1.19,.67,-1.13][index%5]
    jaw=smooth((y-75.+np.maximum(a-26.,0.)*.68+.003*(a-31.)**2+2.6*cant+rng.normal(0.,3.5,count))/24.)
    beardline=np.maximum(.86*jaw,.77*np.exp(-(x/31.)**2-((y-108.)/20.)**2)+.61*np.exp(-(x/11.)**2-((y-90.)/5.8)**2))
    lip=np.exp(-((a-12.)/16.9)**2-((y-64.4-.21*a-.36*cant)/6.2)**2)
    lip*=smooth((a+1.)/6.)*smooth((34.-a)/11.)
    growth=np.maximum(beardline*beard,lip*upper)
    growth*=smooth((np.hypot(x/26.,(y-75.+.051*x)/7.93)-.81)/.24)
    growth*=smooth((np.hypot(x/20.,(y-50.)/9.12)-.87)/.33)
    growth*=smooth((y-38.)/9.)*smooth((121.-y)/5.)
    growth*=smooth((69.-a)/6.)
    show=rng.uniform(.0,1.,count)<growth*.538
    x,a,y,s,lip,growth=(k[show] for k in (x,a,y,s,lip,growth))
    count=len(a)
    length=rng.uniform(.42,1.96,count)*(.38+growth*1.41)
    angle=rng.normal(.0,.338,count)+s*(.714*lip-.495*smooth((a-14.)/42.))+.21*np.sin(y*.19+x*.077+index)
    dx=np.sin(angle)*length
    dy=np.cos(angle)*length
    start=np.stack((x+70.,y-37.),axis=1)*6.4+[0.,224.]
    end=start+np.stack((dx,dy),axis=1)*6.4
    col=rng.integers(110,255,count)
    strokes(start,end,rng.normal(0.,.369,start.shape),col)
    return bands


def tissue():
    # A 62 x 62 mm periodic patch in the original portrait coordinates.
    # The first two channels contain slopes, followed by changes in tone
    # and surface roughness. Scattered recesses rise into broken rims.
    rng=np.random.default_rng(76210)
    shape=(1024,1024)
    def noise(width):
        field=gaussian_filter(rng.standard_normal(shape,dtype='f'),width,mode='wrap')
        return field/field.std()
    def flecks(total,width):
        row=rng.integers(0,1024,total)
        col=rng.integers(0,1024,total)
        bed=np.zeros(shape,dtype='f')
        bed[row,col]=rng.uniform(.135,1.,total)
        inner=gaussian_filter(bed,width,mode='wrap')
        rim=gaussian_filter(bed,width*1.95,mode='wrap')
        return inner*width*width*6.28,rim*width*width*21.
    fine,pad=flecks(16893,1.05)
    coarse,ring=flecks(3979,1.72)
    texture=noise(1.08)
    pore=coarse+.72*fine
    folds=noise((1.661,5.314))
    height=.016*texture+.013*folds+.036*pad+.058*ring-.109*coarse-.084*fine
    slopes=[(np.roll(height,1,axis=k)-np.roll(height,-1,axis=k))*2.67 for k in [1,0]]
    tone=.5+height*.91+texture*.016-.063*pore+.018*noise(4.91)
    wet=.5+.041*noise(.791)+.054*folds+.093*pore
    data=np.stack([.5+slopes[0],.5-slopes[1],tone,wet],axis=2)
    return np.uint8(np.clip(np.rint(data*255.),.0,255.))


def build(folder):
    folder.mkdir(parents=True,exist_ok=True)
    cv2.setNumThreads(1)
    tiles=np.stack([face(i,c) for i,c in enumerate(CAST)])
    canvas=tiles.reshape(4,5,768,896).transpose(0,2,1,3).reshape(3072,4480)
    for name,image in [('follicles',canvas),('tissue',tissue())]:
        assert image.dtype==np.uint8
        (folder/(name+'.bin')).write_bytes(image.tobytes())
        print(name,image.shape,image.mean(),image.std())


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out',type=Path,default=OUT)
    build(parser.parse_args().out)
