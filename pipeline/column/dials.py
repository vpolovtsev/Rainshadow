"""[FICTIONAL] Backlit dial faces. These scales decorate the cab.
Readings follow the display motion. IBM Plex Mono from the UI, OFL.
"""
from math import sin, cos
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

BASE = Path(__file__).resolve().parents[2]
SZ = 1536
INK, RED, AMBER = (253,0,0),(0,247,0),(0,0,223)


def face(which):
    canvas = Image.new("RGB",(SZ,SZ))
    draw = ImageDraw.Draw(canvas)
    def xy(x,y):
        return round((1+x)*SZ*.5),round((1-y)*SZ*.5)
    def text(x,y,size,s,ink=INK):
        f=ImageFont.truetype(str(BASE/"ui/mono.ttf"),round(size*SZ*.5))
        draw.text(xy(x,y),s,font=f,fill=ink,anchor="mm",stroke_width=max(1,round(size*SZ*.012)))
    def radial(t,lo,hi,width,ink):
        x,y=sin(t),cos(t)
        draw.line((xy(x*lo,y*lo),xy(x*hi,y*hi)),fill=ink,width=max(1,round(SZ*width*.5)))
    n=[8,7,4,4][which]
    labels=[range(0,161,20),range(8),["0","1/4","1/2","3/4","1"],["40","60","80","100","120"]][which]
    def colour(t):
        if which==2 and t<.12: return RED
        if which==1 and t>.837: return RED
        if which==3 and t>.836: return RED
        return INK
    for i in range(n*10+1):
        t=i/(n*10.)
        a=4.64*(t-.5)
        if i%10==0:
            radial(a,.571,.75,.019,colour(t))
            text(.454*sin(a),.454*cos(a),.091 if which<2 else .113,str(labels[i//10]),colour(t))
        elif i%5==0:
            radial(a,.623,.748,.013,colour(t))
        elif which<2 or i%2==0:
            radial(a,.683,.748,.009,colour(t))
    for j in range(684):
        t=j/683.
        if colour(t)==RED:
            radial((t-.5)*4.64,.743,.775,.011,RED)
    text(0.,-.191,.093,["km/h","x1000","FUEL","°C"][which])
    if which in (0,1):
        x,y=xy(-.227,-.429)
        draw.rectangle([x,y,*xy(.227,-.581)],outline=(43,0,0),width=7)
        text(0,-.513,.113,["004721","087.3"][which],AMBER)
    if which==1: text(0,.171,.071,"RPM")
    if which==2:
        draw.rectangle([*xy(-.061,.279),*xy(.053,.132)],outline=INK,width=10)
        draw.line([xy(.048,.249),xy(.101,.216),xy(.101,.148)],fill=INK,width=10)
    return canvas.resize((512,512),Image.Resampling.LANCZOS)


if __name__=="__main__":
    tile=Image.new("RGB",(1024,1024))
    for i in range(4):
        tile.paste(face(i),((i%2)*512,(i//2)*512))
    tile.save(BASE/"assets/units/column/dials.png",compress_level=9)
