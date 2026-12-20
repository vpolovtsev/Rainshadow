"""[FICTIONAL] Unit stencils and stamped rubber lettering for the art pass.
Letters use Rainshadow's UI font. Pattern erosion follows the two CC0 metals
also sampled by coats.py. R is warm white, G charcoal and B warning yellow.
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from source import ART
from coats import photo

WHITE, BLACK, AMBER = (255,0,0), (0,255,0), (0,0,255)


def caption(draw, rect, s, size, ink, stroke=0, bars=False):
    font=ImageFont.truetype(str(ART.parents[2]/'ui/mono.ttf'),size)
    draw.text(rect,s,font=font,anchor='mm',fill=ink,stroke_width=stroke)
    if bars:
        x,y=rect
        draw.line((x-size*1.3,y+size*.026,x+size*1.3,y+size*.026),fill=0,width=4)


def marks():
    bank = Image.new('RGB',(2048,1024))
    for k,code in enumerate(['214','131','302','426']):
        # Four variants. The upper band is reversible light lettering.
        for j in range(4):
            stamp=Image.new('RGB',(512,256))
            d=ImageDraw.Draw(stamp)
            if j==0:
                caption(d,(256,120),code,216,WHITE,5,True)
            if j==1:
                caption(d,(256,94),'ABCD'[k]+'-'+code[-2:],160,BLACK,5,True)
                caption(d,(256,203),'D'+code+'    •    '+str(72416+k),36,BLACK,1)
            if j==2:
                # A broken vee, a panel number and a few inventory strokes.
                d.line([(138,190),(254,52),(372,190)],fill=BLACK,width=32,joint='curve')
                d.polygon([(242,42),(265,42),(254,64)],fill=BLACK)
                d.line([(154,190),(254,74),(355,190)],fill=AMBER,width=6)
                caption(d,(255,184),code[-2:],55,BLACK,2)
                for i in range(7):
                    x=40+i*8
                    d.line((x,176,x,212),fill=BLACK,width=2+i%4)
            if j==3:
                # These glyphs are read as height, wrapped around a rim.
                caption(d,(256,64),'RS   '+str(721+k)+'   '+code,60,WHITE,2)
                d.polygon([(29,181),(48,158),(66,181),(48,203)],fill=WHITE)
                caption(d,(289,176),'   '+str(4182+k*7)+'   P',69,WHITE,3)
                for i in range(5):
                    x=85+i*12
                    d.line((x,154,x,204),fill=WHITE,width=5-i%3)
            bank.paste(stamp,(k*512,j*256))
    rust=photo('rusty_metal_06','rough')[:1024]
    relief=photo('green_metal_rust','disp')[1024:]
    distress=rust*.65+relief*.35
    distress=(distress-np.mean(distress))/np.std(distress)
    amount=np.clip(1.27-.41*distress,0.,1.)
    amount[768:]=1.
    data=np.asarray(bank)*amount[:,:,None]
    Image.fromarray(np.rint(data).astype('uint8')).save(ART/'stencils.png')


if __name__=='__main__':
    marks()
