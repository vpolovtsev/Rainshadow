"""[FICTIONAL] Original stationery for the small alcove seen from the street.
Generate the surfaces from the bundled typefaces and deterministic noise.
Reference photographs are kept separate from this texture.
"""
from pathlib import Path
from math import sin,cos,pi
from random import Random
import numpy as np
from PIL import Image,ImageDraw,ImageFont

ROOT=Path(__file__).resolve().parents[2]
ART=ROOT/'.work/rooms43'
ART.mkdir(parents=True,exist_ok=True)
img=Image.new('RGB',(1024,1024),(188,176,147))
ink='#27383d'
blue='#31577b'
vermilion='#9b4028'
tones=['#6a8b9b','#9d642f','#824339','#68734e','#8e8348','#419694','#b6963c','#b46441']
rng=Random(4212)


def write(d,xy,txt,pt,color=ink,mono=False,anchor=None):
    font=ImageFont.truetype(str(ROOT/'ui'/('mono.ttf' if mono else 'sans.ttf')),pt)
    d.text(xy,txt,font=font,fill=color,anchor=anchor)


def ticket(i):
    card=Image.new('RGB',(256,326),rng.choice(['#e2d8b6','#e4dac7','#d1cebd','#c8c8b8','#d6cdb5']))
    d=ImageDraw.Draw(card)
    c=tones[(i*5+4)%8]
    titles=['WEEK  /  12','DELIVERY','NOTICE','INVENTORY','RECEIVED','WATER','SERVICES','LEDGER']
    d.rectangle((15,14,36,32),fill=c)
    write(d,(19,15),'R',12,'white')
    write(d,(42,15),titles[i],13)
    write(d,(237,14),str(789+i),11,ink,True,'rt')
    d.line((15,39,241,39),fill=c,width=3)
    if i%3==0:
        # Carbon duplicates on a ruled log sheet.
        for j in range(16):
            y=54+j*15
            if j%2: d.rectangle((15,y,240,y+15),fill='#cbc6b5')
            write(d,(18,y+1),'%02d'%j,9,ink,True)
            write(d,(46,y+1),rng.choice(['Stores','Lights','Plumbing','Washroom','Water','Timber','Masonry','Grounds']),9,ink,True)
            write(d,(133,y+1),str(rng.randrange(12,180)),10,ink,True)
            if j<7+i:
                points=[(172+k*4,y+rng.randrange(3,14)) for k in range(rng.randrange(5,14))]
                d.line(points,fill=blue,width=1)
            d.line((15,y,240,y),fill='#7e8a87',width=1)
        for x in (15,40,124,163,240): d.line((x,54,x,294),fill='#7d837c')
        d.line((15,294,240,294),fill='#7d837c')
    elif i%3==1:
        write(d,(16,53),['','Receiving bay','','','Equipment record','','','Materials'][i],16)
        for y in (83,141,202):
            write(d,(18,y),rng.choice(['Office','Goods','Registered','Sent','Remaining']),9,c,True)
            for j in range(4):
                x=18
                while x<189:
                    span=rng.randrange(5,26)
                    d.line((x,y+14+j*8,x+span,y+14+j*8),fill=rng.choice([ink,'#676857','#5a6064']),width=rng.choice([1,2]))
                    x+=span+6
        d.arc((140,226,228,304),0,358,fill=vermilion,width=3)
        d.arc((145,231,223,299),34,345,fill=vermilion,width=1)
        write(d,(184,267),'COPY',15,vermilion,True,'mm')
    else:
        write(d,(18,47),'Open hours' if i==2 else 'Service areas',17,blue)
        for row in range(5):
            x=16
            y=85+row*38
            d.line((x,y,x+222,y),fill='#978865')
            write(d,(x,y+4),['Monday','Tuesday','Wednesday','Thursday','Friday'][row],11,mono=True)
            write(d,(x,y+19),rng.choice(['Closed','North office','Morning','East yard','Workshop','All day']),10,blue,True)
            write(d,(x+213,y+7),rng.choice(['08','09','12','15','16'])+' h',13,c,True,'rt')
    write(d,(18,304),'RS  '+str(40+i)+'  •  '+str(i+1),8)
    img.paste(card,((i%4)*256,(i//4)*326))


for i in range(8): ticket(i)
# A speckled cork press, visibly larger chips under the notes.
draw=ImageDraw.Draw(img)
draw.rectangle((0,652,410,1023),fill='#ab764a')
for n in range(22500):
    r=rng.choice([2.,1.,.8,2.5,3.2])
    x=rng.randrange(6,404)
    y=rng.randrange(657,1018)
    a=rng.random()*pi
    s=rng.randrange(93,221)
    draw.polygon([(x+r*cos(a+j*1.25),y+r*.62*sin(a+j*1.25)) for j in range(5)],fill=(s,int(s*.746),int(s*.514)))
# Index stickers, each with a narrow colored tab.
for i in range(18):
    x=417+(i%6)*101
    y=657+(i//6)*71
    draw.rectangle((x,y,x+95,y+66),fill=rng.choice(['#d3cab6','#dadad2','#dfd2a7']))
    draw.rectangle((x,y,x+13,y+66),fill=tones[(i+2)%8])
    write(draw,(x+22,y+6),'%02d'%(i+1),20,ink,True)
    write(draw,(x+22,y+32),['R / 4','B 11','Q 06','S 12','LOG','W 23'][i%6],11,blue,True)
    draw.line((x+17,y+51,x+87,y+51),fill=ink)
    for j in range(4):
        pos=x+24+j*12
        draw.line((pos,y+56,pos+rng.randrange(5,12),y+rng.randrange(52,59)),fill=blue,width=2)
# Circular dial and a printed fold-out table in the remaining strip.
draw.rectangle((418,873,566,1021),fill='#e4dfca')
for j in range(60):
    a=j*2*pi/60
    u,v=sin(a),-cos(a)
    l=59 if j%5==0 else 64
    draw.line((492+67*u,947+67*v,492+l*u,947+l*v),fill=ink,width=2 if j%5==0 else 1)
    if j%5==0: write(draw,(492+49*u,947+49*v),str(j//5 or 12),13,ink,True,'mm')
write(draw,(492,926),'R S',8,blue,True,'mm')
for i in range(2):
    x=578+i*218
    draw.rectangle((x,879,x+212,1018),fill='#d9d3b8')
    write(draw,(x+11,886),'WORKSHOP  /  0'+str(i+1),12,blue,True)
    for j in range(10):
        t=906+10*j
        draw.line((x+12,t,x+199,t),fill='#96977c')
        write(draw,(x+18,t),str(rng.randrange(33,174)),7,ink,True)
        for n in range(5):
            l=x+52+29*n
            draw.line((l,t+5,l+rng.randrange(7,22),t+5),fill=rng.choice([c for c in tones[:4]]),width=2)
# Color variations across the paper fibres and a shallow border shadow.
noise=np.random.default_rng(8122)
y,x=np.mgrid[:1024,:1024]
edge=np.minimum(np.abs(x%256-126),126)/126
values=noise.normal(0,4.,(1024,1024))+.8*np.sin(y*1.19)+1.7*np.sin(x*.088+y*.056)-edge**4*4.7
values[652:,:410]+=noise.normal(0,12.,(372,410))
data=np.clip(np.asarray(img).astype(float)+values[:,:,None],0,255).astype(np.uint8)
Image.fromarray(data).save(ART/'stationery.png',compress_level=6)
