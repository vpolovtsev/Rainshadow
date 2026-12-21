"""[FICTIONAL] Flight-line lettering, national insignia and invented aircraft numbers.

Sign writing is authored in the local side elevation. The two sheets are
drawn separately, with upright numerals and asymmetric walkway marks.
"""
import cv2
import numpy as np
from rake import LONG, INSET

MILK=(209,205,181)
INK=(40,40,35)
BROWN=(96,63,43)
RED=(174,55,40)
YELLOW=(204,159,77)
OCHRE=(152,122,57)
GREEN=(38,96,60)
SKY=(127,145,144)

# Angular stencil lettering on a 6 x 10 grid. Separate pen strokes with /.
DIGITS={
 '0':"105061696a1a090110", '1':"12303a/1a5a", '2':"0110506164360a6a",
 '3':"005061645415/5466695a0a", '4':"5a50/500767",
 '5':"6000045465695a0a", '6':"6050401101091a5a69655404",
 '7':"0060622a", '8':"105061645414040110/145465695a1a090514",
 '9':"0a4a6961100104156554", '-':"0565",
 'A':"0a04103050646a/0666", 'B':"0a005061645404/5465695a0a",
 'C':"6261501001091a5a6968", 'D':"000a4a69614000",
 'E':"60000a6a/0454", 'F':"60000a/0454", 'G':"6261501001091a6a6535",
 'H':"000a/606a/0565", 'I':"0060/303a/0a6a", 'J':"60695a1a0907",
 'K':"000a/6006/246a", 'L':"000a6a", 'M':"0a0036606a", 'N':"0a006a60",
 'O':"105061695a1a090110", 'P':"0a005061655606",
 'Q':"105061695a1a090110/376a", 'R':"0a005061645505/256a",
 'S':"601001041555696a0a", 'T':"0060/303a", 'U':"00091a5a6960",
 'V':"00063a6660", 'W':"000a346a60", 'X':"006a/600a",
 'Y':"003560/353a", 'Z':"00600a6a", ' ': ""
}


class Writer:
    def __init__(self,name,index,w,h):
        self.name=name
        self.im=np.zeros((h,w,4),'uint8')
        fore,aft=LONG[name]
        self.base=fore if index else aft
        self.dx=(w-2*INSET)/(aft-fore)*(1 if index else -1)
        self.dy=(h-2*INSET)/5.85
        self.right=1 if index else -1

    def pts(self,p):
        v=np.asarray(p)
        return np.round((v-[self.base,3.35])*[self.dx,-self.dy]+INSET).astype('i')

    def poly(self,coords,c):
        cv2.fillPoly(self.im,[self.pts(coords)],(*c,255),lineType=cv2.LINE_AA)

    def line(self,coords,c,thickness=1):
        cv2.polylines(self.im,[self.pts(coords)],False,(*c,255),thickness,cv2.LINE_AA)

    def rect(self,z,y,w,h,c):
        self.poly(np.array([[-w,-h],[w,-h],[w,h],[-w,h]])*.5+[z,y],c)

    def oval(self,z,y,r,c):
        cv2.ellipse(self.im,tuple(self.pts([z,y])),(round(abs(self.dx)*r),round(self.dy*r)),
                   0,0,360,(*c,255),-1,cv2.LINE_AA)

    def star(self,z,y,r,c):
        a=np.pi*(.5+np.arange(10)*.2)
        rr=np.where(np.arange(10)%2==0,r,r*.385)
        self.poly(np.stack([z+rr*np.cos(a),y+rr*np.sin(a)],axis=1),c)

    def text(self,z,y,label,h,c,aspect=.82,slope=0.,shear=0.):
        # Paint the numerals at high resolution before scaling to the
        # asymmetric pixel density of the side sheet.
        cell=80
        buf=np.zeros((122,len(label)*cell+16),'uint8')
        for i,ch in enumerate(label):
            for stroke in DIGITS[ch].split('/'):
                if not stroke:
                    continue
                coords=np.asarray([int(a,16) for a in stroke]).reshape(-1,2)
                cv2.polylines(buf,[np.asarray(coords*10+[12+cell*i,11],'i')],
                              False,255,14,cv2.LINE_AA)
        # Break the stencil sparingly, at the counters of large letters.
        if h>.12:
            for i,ch in enumerate(label):
                if ch in '069ABDOPQR8':
                    buf[:,i*cell+40:i*cell+44]=0
        dst=self.pts([z,y])
        f=h*self.dy/116.
        u=h*abs(self.dx)*aspect/116.
        matrix=np.array([[u,shear*f,0.],[-slope*f*self.right,f,0.]])
        matrix[:,2]=dst-matrix[:,:2]@np.array(buf.shape[::-1])*.5
        lo=np.floor(dst-[buf.shape[1]*u*.5+abs(shear)*h*self.dy+3,
                         h*self.dy*.58+buf.shape[1]*f*abs(slope)]).astype('i')
        hi=2*dst-lo+2
        lo=np.maximum(lo,0)
        hi=np.minimum(hi,self.im.shape[1::-1])
        if (hi<=lo).any():
            return
        matrix[:,2]-=lo
        target=self.im[lo[1]:hi[1],lo[0]:hi[0]]
        mask=cv2.warpAffine(buf,matrix,tuple(hi-lo),flags=cv2.INTER_LINEAR)
        target[mask>0,:3]=c
        target[mask>0,3]=mask[mask>0]

    def rescue(self,z,y,tone):
        self.poly([(z-.118,y),(z-.042,y+.052),(z-.042,y+.024),(z+.066,y+.024),
                   (z+.066,y-.024),(z-.042,y-.024),(z-.042,y-.052)],tone)
        self.text(z+.005,y,'LIFT',.022,INK,.8)

    def tab(self,z,y,size,c):
        self.rect(z,y,size,size*.586,c)
        self.rect(z,y+size*.094,size*.849,size*.277,(57,56,48))
        for j in range(3):
            self.rect(z+.028*size*j,y-(.066+j*.085)*size,size*(.73-.101*j),size*.027,INK)

    def notch(self,z,y,c):
        self.rect(z,y,.092,.009,c)
        self.line([(z-.012,y),(z-.012,y+.059),(z+.012,y+.059),(z+.012,y)],c)
        self.line([(z-.029,y+.01),(z,y-.019),(z+.029,y+.01)],c)

    def apache(self):
        self.text(3.861,-.042,"UNITED STATES ARMY",.196,(35,37,28),1.089,.031)
        self.text(7.853,1.899,"04718",.123,INK,1.136,.011,-.077*self.right)
        self.text(7.914,2.062,"ARMY",.076,INK,1.262)
        self.text(.298,.49,"3-6",.121,MILK)
        self.text(-3.332,-.491,"18",.111,(156,151,121))
        self.rescue(-3.416,-.091,OCHRE)
        self.rescue(-5.083,-.271,OCHRE)
        self.rect(5.707,.243,.067,.397,(125,121,97))
        for z,y in [(-1.877,.044),(-4.442,-.626),(-2.769,-.664),(.695,.732),(-5.619,-.246)]:
            self.tab(z,y,.118,(157,147,114))
        for z in (-3.756,-3.656,-3.556):
            self.rect(z,-.067,.044,.031,(191,164,97))
        for z in (-3.879,-2.572,1.06):
            self.notch(z,-.622,YELLOW)

    def storm(self):
        z,y=1.784,.077
        self.text(3.269,.069,"6327",.337,MILK,1.211,.014,-.189*self.right)
        for s in (-1,1):
            self.rect(z+s*.291,y,.438,.103,YELLOW)
            self.rect(z+s*.287,y,.424,.073,RED)
        self.star(z,y,.253,YELLOW)
        self.star(z,y,.211,RED)
        self.line([(z-.046,y+.034),(z-.051,y-.004),(z-.077,y-.04)],YELLOW,2)
        self.line([(z-.014,y+.044),(z+.002,y-.038)],YELLOW,2)
        self.line([(z+.015,y+.002),(z+.076,y+.002)],YELLOW,2)
        self.text(5.818,.076,"DANGER",.056,RED,1.071)
        self.rescue(-1.714,.212,YELLOW)
        for z,y in ((-4.49,-.369),(-3.195,-.645),(-2.546,-.677),(-1.278,.061),
                    (.74,-.699),(1.188,-.542),(2.724,-.59),(5.023,-.282)):
            self.notch(z,y,YELLOW)
        for z,y in ((-4.58,-.253),(-2.214,-.181),(-.858,.673),(.037,.75),
                    (1.108,-.369),(1.227,-.552),(3.945,-.17)):
            self.tab(z,y,.093,(177,179,159))
        self.oval(-1.477,.962,.071,MILK)
        self.oval(-1.477,.962,.049,INK)
        self.text(-1.489,.834,"041",.053,MILK)

    def hind(self):
        self.text(-3.617,-.432,"27",.438,MILK,1.31)
        self.text(-3.617,-.432,"27",.395,(153,38,29),1.36)
        for z,y,r in ((2.467,.058,.517),(8.976,1.549,.414)):
            self.star(z,y,r,RED)
            self.star(z,y,.957*r,MILK)
            self.star(z,y,.823*r,(177,47,37))
        self.text(4.456,.267,"RF-93487",.139,(206,207,186),1.167,.022)
        self.rect(8.18,.899,.478,.052,MILK)
        self.rect(8.18,.851,.478,.052,(55,80,121))
        self.rect(8.18,.804,.478,.052,RED)
        self.oval(-4.285,-.676,.071,YELLOW)
        self.oval(-4.285,-.676,.048,INK)
        for z,y in ((-.814,-.614),(-1.296,-.621),(-2.851,-.621),(-4.351,-.997)):
            self.line([(z-.042,y-.054),(z+.052,y-.054),(z+.052,y+.032)],RED,2)
        for z,y in ((-6.473,-1.103),(-5.126,-.815),(-3.727,-.834),(-2.43,-1.117),
                    (-1.772,-.121),(-.789,.236),(.045,.484),(1.464,.347)):
            self.tab(z,y,.132,(172,169,132))

    def cobra(self):
        self.text(-4.312,-.789,"489",.323,(51,38,25),1.319,-.035,-.048*self.right)
        self.text(2.591,-.641,"I R I A A",.177,INK,1.115)
        self.text(7.211,.103,"3-4489",.169,INK,1.057,.032,-.159*self.right)
        self.text(6.689,-.258,"IRIAA",.091,INK,.972)
        self.text(-1.162,-.216,"IRIAA",.071,MILK)
        for d,c in [(.08,GREEN),(0.,MILK),(-.08,RED)]:
            self.rect(7.433+d*.886,.399+d,.684,.076,c)
        for r,c in ((.236,INK),(.219,GREEN),(.159,MILK),(.079,RED)):
            self.oval(.147,-.842,r,c)
        self.line([(4.816,-.622),(5.266,-.623),(5.177,-.675)],RED,2)
        self.text(5.012,-.549,"DANGER",.051,RED,1.109)
        self.rescue(-3.235,-.407,BROWN)
        for z,y in ((-4.942,-.729),(-3.166,-.898),(-1.317,.516),(-.55,.484),
                    (.631,-.966),(1.82,-.896),(4.708,-.815)):
            self.tab(z,y,.098,(158,143,104))


def side(name,index,w,h):
    ink=Writer(name,index,w,h)
    getattr(ink,name)()
    return ink.im
